import AppKit
import SwiftUI

/// Stan współdzielony przez nakładki na wszystkich ekranach.
@Observable
@MainActor
final class HighlightModel {
    /// Ramka aktywnego okna we współrzędnych CG (nil = nic nie rysujemy).
    var windowFrame: CGRect?
    /// Czy ostatnia zmiana ma być animowana (zmiana okna) czy natychmiastowa (przeciąganie).
    var animateNextChange = false
    var settings = GlowSettings()
}

/// Przezroczyste, „przeklikiwalne” okno na całym ekranie, nad zwykłymi oknami, pod paskiem menu i Dockiem.
final class OverlayWindow: NSWindow {
    init(screen: NSScreen, level: NSWindow.Level) {
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Zarządza nakładkami podświetlenia (po jednej na ekran).
@MainActor
final class HighlightController {
    let model = HighlightModel()
    private var windows: [OverlayWindow] = []
    private let tracker: WindowTracker
    private var screenObserver: NSObjectProtocol?
    private(set) var isRunning = false

    init(tracker: WindowTracker? = nil) {
        let tracker = tracker ?? WindowTracker()
        self.tracker = tracker
        tracker.onChange = { [weak self] window, switched in
            self?.update(window: window, switched: switched)
        }
    }

    func apply(_ settings: GlowSettings) {
        model.settings = settings
        if settings.highlightEnabled { start() } else { stop() }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        rebuildWindows()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuildWindows() }
        }
        tracker.start()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        tracker.stop()
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
        windows.forEach { $0.orderOut(nil) }
        windows = []
        model.windowFrame = nil
    }

    private func update(window: TrackedWindow?, switched: Bool) {
        let primaryHeight = ScreenGeometry.primaryScreenHeight
        let screens = NSScreen.screens.map { ScreenGeometry.cgFrame(ofScreen: $0.frame, primaryHeight: primaryHeight) }
        var frame = window?.frame
        if let current = frame, ScreenGeometry.isFullScreen(current, screens: screens) {
            frame = nil
        }
        model.animateNextChange = switched && model.settings.animateFocusChange
        model.windowFrame = frame
    }

    private func rebuildWindows() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { screen in
            let window = OverlayWindow(screen: screen, level: .floating)
            let view = HighlightView(model: model, screenFrame: screen.frame, primaryHeight: ScreenGeometry.primaryScreenHeight)
            window.contentView = NSHostingView(rootView: view)
            window.orderFrontRegardless()
            return window
        }
        tracker.refresh()
    }
}

/// Rysuje ramkę (i opcjonalne przyciemnienie) dla jednego ekranu.
struct HighlightView: View {
    let model: HighlightModel
    let screenFrame: CGRect
    /// Wysokość głównego ekranu — punkt odniesienia współrzędnych CG.
    let primaryHeight: CGFloat

    var body: some View {
        let settings = model.settings
        let local = model.windowFrame.map {
            ScreenGeometry.localRect(for: $0, screenFrame: screenFrame, primaryHeight: primaryHeight)
        }
        ZStack(alignment: .topLeading) {
            if settings.dimOthers {
                DimShape(hole: local, cornerRadius: settings.cornerRadius)
                    .fill(Color.black.opacity(local == nil ? 0 : settings.dimOpacity), style: FillStyle(eoFill: true))
            }
            if let local {
                let ring = local.insetBy(dx: -settings.borderWidth / 2, dy: -settings.borderWidth / 2)
                RoundedRectangle(cornerRadius: settings.cornerRadius + settings.borderWidth / 2, style: .continuous)
                    .strokeBorder(settings.highlightPalette.gradient, lineWidth: settings.borderWidth)
                    .shadow(color: settings.highlightPalette.primary.opacity(0.9), radius: settings.glowRadius * 0.5)
                    .shadow(color: settings.highlightPalette.secondary.opacity(0.7), radius: settings.glowRadius)
                    .frame(width: ring.width, height: ring.height)
                    .offset(x: ring.minX, y: ring.minY)
                    .transition(.opacity)
            }
        }
        .frame(width: screenFrame.width, height: screenFrame.height, alignment: .topLeading)
        .animation(model.animateNextChange ? Theme.spring : nil, value: local)
        .animation(.easeInOut(duration: 0.2), value: settings)
        .allowsHitTesting(false)
    }
}

/// Prostokąt całego ekranu z „dziurą” w miejscu aktywnego okna (wypełnienie even-odd).
struct DimShape: Shape {
    var hole: CGRect?
    var cornerRadius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get {
            let rect = hole ?? .zero
            return AnimatablePair(AnimatablePair(rect.minX, rect.minY), AnimatablePair(rect.width, rect.height))
        }
        set {
            guard hole != nil else { return }
            hole = CGRect(x: newValue.first.first, y: newValue.first.second, width: newValue.second.first, height: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if let hole {
            path.addRoundedRect(in: hole, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: .continuous)
        }
        return path
    }
}
