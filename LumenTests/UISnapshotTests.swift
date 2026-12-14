import AppKit
import SwiftUI
import XCTest
@testable import Lumen

/// Zrzuty ekranów interfejsu do PNG — do przeglądania wyglądu bez klikania po aplikacji.
/// Uruchamiane tylko na żądanie: `TEST_RUNNER_UI_SNAPSHOT_DIR=/ścieżka xcodebuild test -only-testing:LumenTests/UISnapshotTests`.
@MainActor
final class UISnapshotTests: XCTestCase {
    func testSnapshots() async throws {
        guard let dir = ProcessInfo.processInfo.environment["UI_SNAPSHOT_DIR"] else {
            throw XCTSkip("Ustaw TEST_RUNNER_UI_SNAPSHOT_DIR, żeby zrobić zrzuty.")
        }
        let defaults = UserDefaults(suiteName: "lumen.snapshots.\(UUID().uuidString)")!
        let controller = AppController(store: SettingsStore(defaults: defaults))
        try Snapshot.render(SettingsView().environment(controller), width: 860, height: 660, to: dir, name: "lumen-settings")
        let sections: [(String, AnyView)] = [
            ("colors", AnyView(ColorsSection(store: controller.store))),
            ("automation", AnyView(AutomationSettingsView())),
            ("desktop", AnyView(DesktopSettingsView())),
            ("custom", AnyView(CustomContentSection())),
            ("export", AnyView(WallpaperExportView())),
        ]
        for (name, view) in sections {
            try Snapshot.render(view.environment(controller).toggleStyle(.switchRow).buttonStyle(.subtle)
                                    .padding(24).background(AuroraBackground()),
                                width: 630, to: dir, name: "lumen-\(name)")
        }
        try Snapshot.render(MenuBarView().environment(controller), width: 320, to: dir, name: "lumen-menu")
    }
}

/// Renderuje widok SwiftUI w ukrytym oknie (ciemny wygląd) i zapisuje PNG w skali 2×.
@MainActor
enum Snapshot {
    static func render<V: View>(_ view: V, width: CGFloat, height: CGFloat? = nil, to dir: String, name: String) throws {
        let language = ProcessInfo.processInfo.environment["UI_SNAPSHOT_LANGUAGE"]
        let root = view.environment(\.locale, language.map { Locale(identifier: $0) } ?? .current)
            .environment(\.colorScheme, .dark).preferredColorScheme(.dark)
        let host = NSHostingView(rootView: root)
        host.appearance = NSAppearance(named: .darkAqua)
        host.frame = CGRect(x: 0, y: 0, width: width, height: height ?? 100)
        if height == nil {
            host.layoutSubtreeIfNeeded()
            host.frame.size.height = max(100, host.fittingSize.height)
        }
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        let scale: CGFloat = 2
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * scale), pixelsHigh: Int(host.bounds.height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        window.orderOut(nil)
        let url = URL(fileURLWithPath: dir).appending(path: name + ".png")
        try rep.representation(using: .png, properties: [:])!.write(to: url)
    }
}
