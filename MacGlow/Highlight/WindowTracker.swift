import AppKit
import CoreGraphics

/// Okno wskazane do podświetlenia (współrzędne CG).
struct TrackedWindow: Equatable, Sendable {
    let windowID: CGWindowID
    let ownerPID: pid_t
    let frame: CGRect
}

protocol WindowListProviding {
    /// Okna widoczne na ekranie, od najwyższego do najniższego.
    func onScreenWindows() -> [[String: Any]]
}

struct SystemWindowList: WindowListProviding {
    func onScreenWindows() -> [[String: Any]] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        return CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    }
}

/// Wybór okna do podświetlenia z listy CGWindowList — czysta logika, testowalna.
enum WindowSelector {
    static let minimumSize: CGFloat = 60

    /// Najwyższe „zwykłe” okno (warstwa 0) należące do aktywnej aplikacji.
    static func frontmostWindow(in list: [[String: Any]], activePID: pid_t, excludedPID: pid_t) -> TrackedWindow? {
        guard activePID != excludedPID || activePID == 0 else { return nil }
        for info in list {
            guard let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pid == activePID,
                  (info[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width >= minimumSize, bounds.height >= minimumSize else { continue }
            let alpha = (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            guard alpha > 0.05 else { continue }
            let id = (info[kCGWindowNumber as String] as? NSNumber)?.uint32Value ?? 0
            return TrackedWindow(windowID: id, ownerPID: pid, frame: bounds)
        }
        return nil
    }
}

/// Śledzi aktywne okno bez żadnych uprawnień: szybko (60 Hz) tylko gdy wciśnięty jest przycisk myszy
/// (przeciąganie, zmiana rozmiaru), w spoczynku rzadko (5 Hz), a natychmiast po zmianie aplikacji.
@MainActor
final class WindowTracker {
    /// (okno lub nil, czy zmieniło się okno / aplikacja — wtedy ramka może się animować)
    var onChange: ((TrackedWindow?, Bool) -> Void)?

    private let provider: WindowListProviding
    private var timer: Timer?
    private var lastPoll = Date.distantPast
    private var current: TrackedWindow?
    private var observers: [NSObjectProtocol] = []

    static let fastInterval: TimeInterval = 1.0 / 60
    static let idleInterval: TimeInterval = 0.2

    init(provider: WindowListProviding = SystemWindowList()) {
        self.provider = provider
    }

    func start() {
        guard timer == nil else { return }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.refresh()
                    // Okno nowej aplikacji pojawia się z opóźnieniem — dociągamy po chwili.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self?.refresh() }
                }
            })
        }
        let timer = Timer(timeInterval: Self.fastInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        observers = []
        current = nil
    }

    private func tick() {
        let mouseDown = NSEvent.pressedMouseButtons != 0
        guard mouseDown || Date().timeIntervalSince(lastPoll) >= Self.idleInterval else { return }
        refresh()
    }

    func refresh() {
        lastPoll = Date()
        let activePID = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        let window = WindowSelector.frontmostWindow(
            in: provider.onScreenWindows(),
            activePID: activePID,
            excludedPID: -1
        )
        guard window != current else { return }
        let switched = window?.windowID != current?.windowID
        current = window
        onChange?(window, switched)
    }
}
