import SwiftUI

@main
struct LumenApp: App {
    static let shaderEditorID = "shader-editor"
    static let galleryID = "gallery"

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var controller = AppController()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environment(controller)
                .preferredColorScheme(.dark)
        } label: {
            Image(systemName: "sparkles")
                .accessibilityLabel(Text("Lumen"))
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(controller)
                .preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)

        Window("Edytor shaderów", id: Self.shaderEditorID) {
            ShaderEditorView()
                .environment(controller)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1100, height: 680)

        Window("Galeria stylów", id: Self.galleryID) {
            GalleryView()
                .environment(controller)
                .preferredColorScheme(.dark)
        }
        .defaultSize(width: 900, height: 640)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if !AppController.isRunningTests { MoveToApplications.offerIfNeeded() }
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        AppController.active?.refreshFocus()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard !AppController.isRunningTests else { return }
        for url in urls {
            do {
                try WallpaperCommand(url: url)?.perform()
            } catch {
                AppController.active?.errorMessage = error.localizedDescription
            }
        }
    }

}
