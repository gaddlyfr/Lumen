import AppKit
import SwiftUI

@Observable
@MainActor
final class WallpaperModel {
    var settings = GlowSettings()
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
    private var windows: [CGDirectDisplayID: WallpaperWindow] = [:]
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var occlusionObservers: [NSObjectProtocol] = []
    private var screensAsleep = false
    private(set) var isRunning = false

    static let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))

    init() {
        power.onChange = { [weak self] in self?.updatePause() }
    }

    func apply(_ settings: GlowSettings) {
        model.settings = settings
        if settings.wallpaperEnabled { start() } else { stop() }
        updatePause()
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        power.start()
        rebuildWindows()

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
        model.occludedScreens = []
    }

    private func updatePause() {
        let settings = model.settings
        model.globallyPaused = screensAsleep
            || power.isLowPowerMode
            || (settings.pauseOnBattery && power.isOnBattery)
    }

    private func rebuildWindows() {
        removeWindows()
        for screen in NSScreen.screens {
            guard let display = screen.displayID else { continue }
            let window = WallpaperWindow(screen: screen, level: Self.desktopLevel)
            window.contentView = NSHostingView(rootView: WallpaperHost(model: model, display: display))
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

    var body: some View {
        let settings = model.settings
        WallpaperView(
            style: settings.wallpaperStyle,
            palette: settings.wallpaperPalette,
            speed: settings.speed,
            density: settings.density,
            frameRate: settings.frameRate,
            isPaused: model.isPaused(on: display),
            videoURL: settings.availableVideoURL,
            customShaderSource: model.customShaderSource
        )
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.6), value: settings.wallpaperStyle)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
