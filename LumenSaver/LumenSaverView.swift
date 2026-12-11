import AppKit
import ScreenSaver
import SwiftUI

/// Wygaszacz ekranu Lumen — te same style co tapeta (Metal i Canvas).
final class LumenSaverView: ScreenSaverView {
    static let moduleName = "com.local.lumen.saver"

    private var hostingView: NSHostingView<AnyView>?
    private var configureWindow: NSWindow?
    private var stopObserver: NSObjectProtocol?

    private var defaults: ScreenSaverDefaults? { ScreenSaverDefaults(forModuleWithName: Self.moduleName) }

    var style: WallpaperStyle {
        defaults?.string(forKey: "style").flatMap(WallpaperStyle.init(rawValue:)) ?? .aurora
    }

    var palette: GlowPalette {
        defaults?.string(forKey: "palette").flatMap(GlowPalette.init(rawValue:)) ?? .violet
    }

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        animationTimeInterval = 1.0 / 30
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        rebuildContent()
        // macOS 14+: proces wygaszacza bywa zostawiany w tle — zatrzymujemy animację, gdy wygaszacz się kończy.
        stopObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screensaver.willstop"), object: nil, queue: .main
        ) { [weak self] _ in
            self?.removeContent()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    deinit {
        if let stopObserver { DistributedNotificationCenter.default().removeObserver(stopObserver) }
    }

    private func removeContent() {
        hostingView?.removeFromSuperview()
        hostingView = nil
    }

    private func rebuildContent() {
        removeContent()
        let view = WallpaperView(style: style, palette: palette, speed: 1, density: 0.6, frameRate: isPreview ? 15 : 30, isPaused: false)
        let hosting = NSHostingView(rootView: AnyView(view))
        hosting.frame = bounds
        hosting.autoresizingMask = [.width, .height]
        addSubview(hosting)
        hostingView = hosting
    }

    override func startAnimation() {
        super.startAnimation()
        if hostingView == nil { rebuildContent() }
    }

    override func stopAnimation() {
        super.stopAnimation()
        removeContent()
    }

    override func animateOneFrame() {
        // Animację prowadzą MTKView i TimelineView — tu nic nie trzeba robić.
    }

    // MARK: Opcje wygaszacza (Ustawienia systemowe → Wygaszacz ekranu → Opcje…)

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 260), styleMask: [.titled], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .darkAqua)
        let options = SaverOptionsView(
            style: style,
            palette: palette,
            onSave: { [weak self, weak window] style, palette in
                self?.defaults?.set(style.rawValue, forKey: "style")
                self?.defaults?.set(palette.rawValue, forKey: "palette")
                self?.defaults?.synchronize()
                self?.rebuildContent()
                if let window { window.sheetParent?.endSheet(window) }
            },
            onCancel: { [weak window] in
                if let window { window.sheetParent?.endSheet(window) }
            }
        )
        window.contentView = NSHostingView(rootView: options)
        configureWindow = window
        return window
    }
}

/// Okno opcji: styl i paleta.
struct SaverOptionsView: View {
    @State var style: WallpaperStyle
    @State var palette: GlowPalette
    let onSave: (WallpaperStyle, GlowPalette) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Lumen — wygaszacz ekranu").font(.headline)
            Picker("Styl", selection: $style) {
                ForEach(WallpaperStyle.builtIn) { Text($0.title).tag($0) }
            }
            Picker("Kolory", selection: $palette) {
                ForEach(GlowPalette.presets) { Text($0.title).tag($0) }
            }
            Spacer()
            HStack {
                Spacer()
                Button("Anuluj", action: onCancel).keyboardShortcut(.cancelAction)
                Button("Zapisz") { onSave(style, palette) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 380, height: 260)
    }
}
