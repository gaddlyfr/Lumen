import AppIntents
import Foundation

enum WallpaperCommand: Equatable {
    case pause(Int)
    case resume
    case profile(String)
    case style(WallpaperStyle)
    case enabled(Bool)

    init?(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "lumen", components.user == nil, components.password == nil,
              components.port == nil, components.fragment == nil, components.path.isEmpty else { return nil }
        let query = components.queryItems ?? []
        switch components.host {
        case "pause":
            if query.isEmpty {
                self = .pause(30)
            } else {
                guard query.count == 1, query[0].name == "minutes",
                      let value = query[0].value.flatMap(Int.init), (1...720).contains(value) else { return nil }
                self = .pause(value)
            }
        case "resume":
            guard query.isEmpty else { return nil }
            self = .resume
        case "profile":
            guard query.count == 1, query[0].name == "name",
                  let name = query[0].value, !name.isEmpty else { return nil }
            self = .profile(name)
        case "style":
            guard query.count == 1, query[0].name == "name",
                  let style = query[0].value.flatMap(WallpaperStyle.init(rawValue:)),
                  WallpaperStyle.builtIn.contains(style) else { return nil }
            self = .style(style)
        case "enable", "disable":
            guard query.isEmpty else { return nil }
            self = .enabled(components.host == "enable")
        default:
            return nil
        }
    }

    @MainActor
    func perform() throws {
        let store = AppController.active?.store ?? SettingsStore()
        var settings = store.settings
        switch self {
        case let .pause(minutes):
            guard (1...720).contains(minutes) else { throw CommandError.invalidDuration }
            settings.desktop.pauseUntil = Date().addingTimeInterval(Double(minutes) * 60)
        case .resume:
            settings.desktop.pauseUntil = nil
        case let .profile(name):
            guard let profile = settings.automation.profiles.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
            else { throw CommandError.missingProfile }
            profile.apply(to: &settings)
            settings.wallpaperEnabled = true
            settings.automation.mode = .off
        case let .style(style):
            settings.wallpaperStyle = style
            settings.wallpaperEnabled = true
            settings.automation.mode = .off
        case let .enabled(enabled):
            settings.wallpaperEnabled = enabled
        }
        store.settings = settings
    }

    private enum CommandError: LocalizedError {
        case invalidDuration, missingProfile

        var errorDescription: String? {
            switch self {
            case .invalidDuration: String(localized: "Wpisz czas od 1 do 720 minut.")
            case .missingProfile: String(localized: "Lumen nie znalazł profilu o tej nazwie.")
            }
        }
    }
}

struct PauseWallpaperIntent: AppIntent {
    static let title: LocalizedStringResource = "Wstrzymaj tapetę Lumena"
    @Parameter(title: "Czas w minutach", default: 30)
    var minutes: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        try WallpaperCommand.pause(minutes).perform()
        return .result()
    }
}

struct ResumeWallpaperIntent: AppIntent {
    static let title: LocalizedStringResource = "Wznów tapetę Lumena"

    @MainActor
    func perform() async throws -> some IntentResult {
        try WallpaperCommand.resume.perform()
        return .result()
    }
}

struct ApplyWallpaperProfileIntent: AppIntent {
    static let title: LocalizedStringResource = "Ustaw profil Lumena"
    @Parameter(title: "Nazwa profilu")
    var name: String

    @MainActor
    func perform() async throws -> some IntentResult {
        try WallpaperCommand.profile(name).perform()
        return .result()
    }
}

struct LumenShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PauseWallpaperIntent(), phrases: ["Pause \(.applicationName) wallpaper"],
                    shortTitle: "Wstrzymaj tapetę", systemImageName: "pause.circle")
        AppShortcut(intent: ResumeWallpaperIntent(), phrases: ["Resume \(.applicationName) wallpaper"],
                    shortTitle: "Wznów tapetę", systemImageName: "play.circle")
    }
}

struct LumenFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Animacja tapety Lumena"

    @Parameter(title: "Wstrzymaj tapetę", default: false)
    var paused: Bool

    var displayRepresentation: DisplayRepresentation {
        if paused { return DisplayRepresentation(title: "Wstrzymaj tapetę") }
        return DisplayRepresentation(title: "Pozostaw animację")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppController.active?.wallpaper.setFocusPaused(paused)
        return .result()
    }
}
