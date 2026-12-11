import AppKit
import SwiftUI

@MainActor
final class WidgetPlacementEditor: NSObject, NSWindowDelegate {
    private var panel: NSPanel?
    private weak var previousWindow: NSWindow?
    private weak var controller: AppController?

    func open(controller: AppController) {
        guard panel == nil, let screen = NSApp.keyWindow?.screen ?? NSScreen.main else { return }
        previousWindow = NSApp.keyWindow
        self.controller = controller
        let panel = PlacementPanel(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: WidgetPlacementView(store: controller.store) { [weak panel] in
            panel?.close()
        })
        panel.setFrame(screen.frame, display: true)
        self.panel = panel
        controller.wallpaper.model.isPlacingWidgets = true
        previousWindow?.orderOut(nil)
        panel.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        controller?.wallpaper.model.isPlacingWidgets = false
        panel = nil
        previousWindow?.makeKeyAndOrderFront(nil)
        previousWindow = nil
    }
}

private final class PlacementPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private struct WidgetPlacementView: View {
    let store: SettingsStore
    let finish: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.22)
            PositionedDesktopWidgets(options: store.settings.desktop) { locations in
                var options = store.settings.desktop
                for (kind, location) in locations { options.move(kind, to: location) }
                store.settings.desktop = options
            }
            HStack(spacing: 16) {
                Text("Przytrzymaj widżet i przeciągnij go w wybrane miejsce.")
                Toggle("Wyrównuj podczas przeciągania", isOn: Binding(
                    get: { store.settings.desktop.snapWidgets ?? true },
                    set: { store.settings.desktop.snapWidgets = $0 }
                ))
                Button("Wyśrodkuj") { store.settings.desktop.widgetLocations = nil }
                Button("Gotowe", action: finish)
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.borderedProminent)
            }
            .padding(12)
            .background(.regularMaterial, in: Capsule())
            .padding(.top, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
    }
}
