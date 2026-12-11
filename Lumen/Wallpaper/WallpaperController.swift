import AppKit
import SwiftUI

@Observable
@MainActor
final class WallpaperModel {
    var settings = GlowSettings()
    var now = Date()
    var lastClick: DesktopClick?
    var focusPaused = false
    var isOnBattery = false

    func settings(for display: String?) -> GlowSettings {
        var result = settings
        settings.automation.profile(for: display, at: now)?.apply(to: &result)
        return result
    }
    /// Wstrzymanie globalne (bateria, uśpione ekrany).
    var globallyPaused = false
    /// Ekrany, których okno tapety jest całkowicie zasłonięte (np. aplikacja pełnoekranowa).
    var occludedScreens: Set<CGDirectDisplayID> = []
    /// Źródło wybranego własnego shadera (ustawiane przez AppController).
    var customShaderSource: String?

    func isPaused(on display: CGDirectDisplayID) -> Bool {
        globallyPaused || occludedScreens.contains(display)
    }
}

/// Okna tapety na poziomie pulpitu (pod ikonami), po jednym na ekran.
@MainActor
final class WallpaperController {
    let model = WallpaperModel()
    let power = PowerMonitor()
    let audio = AudioReaction()
    private var clickMonitor: Any?
    private var windows: [CGDirectDisplayID: WallpaperWindow] = [:]
    private(set) var playback: [CGDirectDisplayID: WallpaperPlayback] = [:]
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var occlusionObservers: [NSObjectProtocol] = []
    private var screensAsleep = false
    private var automationTimer: Timer?
    private(set) var isRunning = false

    static let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))

    init() {
        power.onChange = { [weak self] in self?.updatePause() }
    }

    func apply(_ settings: GlowSettings) {
        model.settings = settings
        model.now = Date()
        if settings.wallpaperEnabled { start() } else { stop() }
        updatePause()
        updateClickMonitor()
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        power.start()
        rebuildWindows()
        let timer = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.model.settings.automation.mode != .off || self.model.settings.desktop.pauseUntil != nil {
                    self.model.now = Date()
                }
                self.updatePause()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        automationTimer = timer

        let app = NotificationCenter.default
        let workspace = NSWorkspace.shared.notificationCenter
        observers = [
            (app, app.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.rebuildWindows() }
            }),
            (workspace, workspace.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.screensAsleep = true; self?.updatePause() }
            }),
            (workspace, workspace.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.screensAsleep = false; self?.updatePause() }
            }),
        ]
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        power.stop()
        audio.setSource(.off)
        updateClickMonitor()
        automationTimer?.invalidate()
        automationTimer = nil
        screensAsleep = false
        observers.forEach { $0.0.removeObserver($0.1) }
        observers = []
        removeWindows()
    }

    private func removeWindows() {
        occlusionObservers.forEach { NotificationCenter.default.removeObserver($0) }
        occlusionObservers = []
        windows.values.forEach { $0.orderOut(nil) }
        windows = [:]
        playback = [:]
        model.occludedScreens = []
    }

    func setFocusPaused(_ paused: Bool) {
        model.focusPaused = paused
        updatePause()
    }

    private func updateClickMonitor() {
        if isRunning && model.settings.desktop.clickEffect {
            guard clickMonitor == nil else { return }
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                MainActor.assumeIsolated {
                    guard let self, !self.model.globallyPaused, let point = event.cgEvent?.location,
                          DesktopClick.occurredOnDesktop(point) else { return }
                    self.model.lastClick = DesktopClick(point: NSEvent.mouseLocation)
                }
            }
        } else if let clickMonitor {
            NSEvent.removeMonitor(clickMonitor)
            self.clickMonitor = nil
        }
    }

    private func updatePause() {
        let settings = model.settings
        model.isOnBattery = power.isOnBattery
        let pausedUntil = settings.desktop.pauseUntil ?? .distantPast
        model.globallyPaused = screensAsleep || model.focusPaused || pausedUntil > Date()
            || power.isLowPowerMode
            || ((settings.pauseOnBattery || settings.desktop.staticOnBattery) && power.isOnBattery)
        audio.setSource(isRunning && !model.globallyPaused ? settings.desktop.audioSource : .off)
    }

    private func rebuildWindows() {
        removeWindows()
        for screen in NSScreen.screens {
            guard let display = screen.displayID else { continue }
            let window = WallpaperWindow(screen: screen, level: Self.desktopLevel)
            let state = WallpaperPlayback()
            playback[display] = state
            window.contentView = NSHostingView(rootView: WallpaperHost(model: model, display: display, screenKey: screen.profileKey,
                                                                     frame: screen.frame, audio: audio, playback: state))
            window.orderFrontRegardless()
            let token = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
            ) { [weak self, weak window] _ in
                MainActor.assumeIsolated {
                    guard let self, let window else { return }
                    if window.occlusionState.contains(.visible) {
                        self.model.occludedScreens.remove(display)
                    } else {
                        self.model.occludedScreens.insert(display)
                    }
                }
            }
            occlusionObservers.append(token)
            windows[display] = window
        }
    }
}

private struct WallpaperHost: View {
    let model: WallpaperModel
    let display: CGDirectDisplayID
    let screenKey: String
    let frame: CGRect
    let audio: AudioReaction
    let playback: WallpaperPlayback

    var body: some View {
        let settings = model.settings(for: screenKey)
        WallpaperView(
            style: settings.wallpaperStyle,
            palette: settings.wallpaperPalette,
            speed: settings.speed,
            density: settings.density,
            frameRate: settings.frameRate,
            isPaused: model.isPaused(on: display),
            videoURL: settings.availableVideoURL,
            freezeFirstFrame: settings.desktop.staticOnBattery && model.isOnBattery,
            customShaderSource: model.customShaderSource,
            colors: WallpaperColors(settings.wallpaperPalette, custom: (settings.customPrimary, settings.customSecondary)),
            playback: playback
        )
        .overlay {
            DesktopInteraction(frame: frame, options: settings.desktop, click: model.lastClick, audio: audio,
                               paused: model.isPaused(on: display),
                               color: WallpaperColors(settings.wallpaperPalette, custom: (settings.customPrimary, settings.customSecondary)).primary)
        }
        .overlay(alignment: .bottomTrailing) {
            DesktopWidgets(clock: settings.desktop.showClock, date: settings.desktop.showDate,
                           battery: settings.desktop.showBattery)
                .allowsHitTesting(false)
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.6), value: settings.wallpaperStyle)
    }
}

extension NSScreen {
    var profileKey: String {
        guard let displayID, let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else {
            return String(displayID ?? 0)
        }
        return CFUUIDCreateString(nil, uuid) as String
    }


    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
