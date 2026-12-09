import XCTest
@testable import MacGlow

final class GeometryTests: XCTestCase {
    // Główny ekran 1440×900; drugi ekran 1920×1080 po prawej, wyrównany do góry.
    let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let secondary = CGRect(x: 1440, y: -180, width: 1920, height: 1080) // Cocoa: górna krawędź na y = 900

    func testCGFrameOfScreens() {
        XCTAssertEqual(ScreenGeometry.cgFrame(ofScreen: primary, primaryHeight: 900), CGRect(x: 0, y: 0, width: 1440, height: 900))
        XCTAssertEqual(ScreenGeometry.cgFrame(ofScreen: secondary, primaryHeight: 900), CGRect(x: 1440, y: 0, width: 1920, height: 1080))
    }

    func testLocalRectOnPrimary() {
        let window = CGRect(x: 100, y: 50, width: 800, height: 600) // CG: 50 pt od góry
        XCTAssertEqual(ScreenGeometry.localRect(for: window, screenFrame: primary, primaryHeight: 900), window)
    }

    func testLocalRectOnSecondaryScreen() {
        let window = CGRect(x: 1540, y: 200, width: 500, height: 400)
        let local = ScreenGeometry.localRect(for: window, screenFrame: secondary, primaryHeight: 900)
        XCTAssertEqual(local, CGRect(x: 100, y: 200, width: 500, height: 400))
    }

    func testScreenBelowPrimary() {
        let below = CGRect(x: 0, y: -768, width: 1366, height: 768) // pod głównym ekranem
        XCTAssertEqual(ScreenGeometry.cgFrame(ofScreen: below, primaryHeight: 900).minY, 900)
        let window = CGRect(x: 10, y: 950, width: 300, height: 300)
        XCTAssertEqual(ScreenGeometry.localRect(for: window, screenFrame: below, primaryHeight: 900).minY, 50)
    }

    func testFullScreenDetection() {
        let screens = [CGRect(x: 0, y: 0, width: 1440, height: 900)]
        XCTAssertTrue(ScreenGeometry.isFullScreen(CGRect(x: 0, y: 0, width: 1440, height: 900), screens: screens))
        XCTAssertTrue(ScreenGeometry.isFullScreen(CGRect(x: 1, y: 0, width: 1439, height: 901), screens: screens))
        XCTAssertFalse(ScreenGeometry.isFullScreen(CGRect(x: 0, y: 25, width: 1440, height: 875), screens: screens))
    }
}

final class WindowSelectorTests: XCTestCase {
    private func info(pid: Int32, layer: Int, frame: CGRect, alpha: Double = 1, id: UInt32 = 1) -> [String: Any] {
        [
            kCGWindowOwnerPID as String: NSNumber(value: pid),
            kCGWindowLayer as String: NSNumber(value: layer),
            kCGWindowBounds as String: frame.dictionaryRepresentation,
            kCGWindowAlpha as String: NSNumber(value: alpha),
            kCGWindowNumber as String: NSNumber(value: id),
        ]
    }

    func testPicksTopmostNormalWindowOfActiveApp() {
        let list = [
            info(pid: 50, layer: 25, frame: CGRect(x: 0, y: 0, width: 1440, height: 25), id: 1),   // pasek menu
            info(pid: 99, layer: 0, frame: CGRect(x: 10, y: 10, width: 400, height: 300), id: 2),  // inna aplikacja
            info(pid: 42, layer: 0, frame: CGRect(x: 5, y: 5, width: 30, height: 30), id: 3),      // za małe
            info(pid: 42, layer: 0, frame: CGRect(x: 0, y: 0, width: 500, height: 400), alpha: 0, id: 4), // niewidoczne
            info(pid: 42, layer: 0, frame: CGRect(x: 100, y: 80, width: 800, height: 600), id: 5),
            info(pid: 42, layer: 0, frame: CGRect(x: 200, y: 200, width: 800, height: 600), id: 6),
        ]
        let window = WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: -1)
        XCTAssertEqual(window, TrackedWindow(windowID: 5, ownerPID: 42, frame: CGRect(x: 100, y: 80, width: 800, height: 600)))
    }

    func testChromeFullScreenToolbarOverlayIsNotHighlighted() {
        // Chrome na pełnym ekranie: pasek kart/adresu to osobne okno (warstwa 0) nad głównym oknem.
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let list = [
            info(pid: 42, layer: 0, frame: CGRect(x: 0, y: 0, width: 1512, height: 105), id: 10),
            info(pid: 42, layer: 0, frame: screen, id: 11),
        ]
        XCTAssertNil(WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: -1, screens: [screen]))
    }

    func testFullScreenAppWindowOnOtherScreenIsStillHighlighted() {
        let main = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let external = CGRect(x: 1512, y: 0, width: 1920, height: 1080)
        let list = [
            info(pid: 42, layer: 0, frame: CGRect(x: 1600, y: 100, width: 900, height: 700), id: 20),
            info(pid: 42, layer: 0, frame: main, id: 21),
        ]
        XCTAssertEqual(WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: -1, screens: [main, external])?.windowID, 20)
    }

    func testChildPopupInsideWindowHighlightsMainWindow() {
        // Lista podpowiedzi paska adresu: małe okno w obrębie okna przeglądarki.
        let list = [
            info(pid: 42, layer: 0, frame: CGRect(x: 300, y: 140, width: 700, height: 320), id: 30),
            info(pid: 42, layer: 0, frame: CGRect(x: 100, y: 60, width: 1300, height: 850), id: 31),
        ]
        XCTAssertEqual(WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: -1)?.windowID, 31)
    }

    func testOverlappingSeparateWindowsPickTopmost() {
        // Dwa zwykłe okna, które tylko na siebie nachodzą — wygrywa najwyższe.
        let list = [
            info(pid: 42, layer: 0, frame: CGRect(x: 600, y: 300, width: 800, height: 600), id: 40),
            info(pid: 42, layer: 0, frame: CGRect(x: 100, y: 60, width: 900, height: 700), id: 41),
        ]
        XCTAssertEqual(WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: -1)?.windowID, 40)
    }

    func testNoWindowForAppWithoutWindows() {
        let list = [info(pid: 99, layer: 0, frame: CGRect(x: 0, y: 0, width: 400, height: 300))]
        XCTAssertNil(WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: -1))
    }

    func testExcludedAppIsIgnored() {
        let list = [info(pid: 42, layer: 0, frame: CGRect(x: 0, y: 0, width: 400, height: 300))]
        XCTAssertNil(WindowSelector.frontmostWindow(in: list, activePID: 42, excludedPID: 42))
    }

    @MainActor
    func testTrackerReportsChangesAndSwitches() {
        final class FakeList: WindowListProviding {
            var windows: [[String: Any]] = []
            func onScreenWindows() -> [[String: Any]] { windows }
        }
        let fake = FakeList()
        let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0
        let tracker = WindowTracker(provider: fake)
        var events: [(TrackedWindow?, Bool)] = []
        tracker.onChange = { events.append(($0, $1)) }

        fake.windows = [info(pid: pid, layer: 0, frame: CGRect(x: 0, y: 0, width: 400, height: 300), id: 7)]
        tracker.refresh()
        fake.windows = [info(pid: pid, layer: 0, frame: CGRect(x: 50, y: 0, width: 400, height: 300), id: 7)]
        tracker.refresh()
        tracker.refresh() // bez zmian — brak zdarzenia
        fake.windows = [info(pid: pid, layer: 0, frame: CGRect(x: 50, y: 0, width: 400, height: 300), id: 8)]
        tracker.refresh()

        XCTAssertEqual(events.count, 3)
        XCTAssertEqual(events.map(\.1), [true, false, true], "Przesunięcie tego samego okna nie jest przełączeniem")
    }
}
