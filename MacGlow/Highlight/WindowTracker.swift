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
    /// Okno mniejsze niż ten ułamek okna, które je w całości zawiera, traktujemy jako jego część
    /// (lista podpowiedzi paska adresu, pasek wyszukiwania, dymki).
    static let childAreaRatio: CGFloat = 0.5

    /// Okno do podświetlenia dla aktywnej aplikacji albo nil, gdy ramki nie należy rysować.
    /// - Parameter screens: ramki ekranów we współrzędnych CG (do wykrywania trybu pełnoekranowego).
    static func frontmostWindow(
        in list: [[String: Any]],
        activePID: pid_t,
        excludedPID: pid_t,
        screens: [CGRect] = []
    ) -> TrackedWindow? {
        guard activePID != excludedPID || activePID == 0 else { return nil }
        // Zwykłe okna aktywnej aplikacji, od najwyższego.
        let windows = list.compactMap { info -> TrackedWindow? in
            guard let pid = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pid == activePID,
                  (info[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width >= minimumSize, bounds.height >= minimumSize else { return nil }
            let alpha = (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            guard alpha > 0.05 else { return nil }
            let id = (info[kCGWindowNumber as String] as? NSNumber)?.uint32Value ?? 0
            return TrackedWindow(windowID: id, ownerPID: pid, frame: bounds)
        }
        guard let top = windows.first else { return nil }

        // Aplikacja na pełnym ekranie: jej paski narzędzi to osobne okna nad głównym — nie rysujemy nic.
        let fullScreenWindows = windows.filter { ScreenGeometry.isFullScreen($0.frame, screens: screens) }
        if fullScreenWindows.contains(where: { contains($0.frame, top.frame) }) {
            return nil
        }

        // Okno pomocnicze w obrębie większego okna tej samej aplikacji → podświetlamy okno główne.
        let topArea = top.frame.width * top.frame.height
        if let parent = windows.dropFirst().first(where: { candidate in
            contains(candidate.frame, top.frame)
                && topArea < candidate.frame.width * candidate.frame.height * childAreaRatio
        }) {
            return parent
        }
        return top
    }

    /// Czy `outer` w całości zawiera `inner` (z tolerancją 2 pt).
    static func contains(_ outer: CGRect, _ inner: CGRect) -> Bool {
        outer.insetBy(dx: -2, dy: -2).contains(inner)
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
        let primaryHeight = ScreenGeometry.primaryScreenHeight
        let screens = NSScreen.screens.map { ScreenGeometry.cgFrame(ofScreen: $0.frame, primaryHeight: primaryHeight) }
        let window = WindowSelector.frontmostWindow(
            in: provider.onScreenWindows(),
            activePID: activePID,
            excludedPID: -1,
            screens: screens
        )
        guard window != current else { return }
        let switched = window?.windowID != current?.windowID
        current = window
        onChange?(window, switched)
    }
}
