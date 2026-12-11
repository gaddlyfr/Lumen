import Foundation

struct WallpaperProfile: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var style: WallpaperStyle
    var palette: GlowPalette
    var primary: UInt32
    var secondary: UInt32
    var speed: Double
    var density: Double

    init(name: String, settings: GlowSettings) {
        self.name = name
        style = settings.wallpaperStyle
        palette = settings.wallpaperPalette
        primary = settings.customPrimary
        secondary = settings.customSecondary
        speed = settings.speed
        density = settings.density
    }

    var isPortable: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            WallpaperStyle.builtIn.contains(style) &&
            (0.2...3).contains(speed) && (0...1).contains(density) &&
            primary <= 0xFFFFFF && secondary <= 0xFFFFFF
    }

    func apply(to settings: inout GlowSettings) {
        settings.wallpaperStyle = style
        settings.wallpaperPalette = palette
        settings.customPrimary = primary
        settings.customSecondary = secondary
        settings.speed = speed
        settings.density = density
    }
}

struct WallpaperAutomation: Codable, Equatable, Sendable {
    enum Mode: String, CaseIterable, Codable, Identifiable, Sendable {
        case off, schedule, rotation
        var id: Self { self }

        var title: String {
            switch self {
            case .off: String(localized: "Ręcznie")
            case .schedule: String(localized: "Harmonogram")
            case .rotation: String(localized: "Rotacja")
            }
        }
    }

    struct ScheduleEntry: Codable, Equatable, Identifiable, Sendable {
        var id = UUID()
        var minuteOfDay: Int
        var profileID: UUID
    }

    var profiles: [WallpaperProfile] = []
    var displays: [String: UUID] = [:]
    var mode: Mode = .off
    var schedule: [ScheduleEntry] = []
    var favorites: [UUID] = []
    var rotationMinutes = 30
    var rotationStart = Date.distantPast

    func profile(for display: String?, at date: Date, calendar: Calendar = .current) -> WallpaperProfile? {
        if let display, let profile = profiles.first(where: { $0.id == displays[display] }) {
            return profile
        }
        switch mode {
        case .off:
            return nil
        case .schedule:
            let minute = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
            let entries = schedule.filter { entry in
                (0..<1440).contains(entry.minuteOfDay) && profiles.contains { $0.id == entry.profileID }
            }.sorted { $0.minuteOfDay < $1.minuteOfDay }
            let entry = entries.last(where: { $0.minuteOfDay <= minute }) ?? entries.last
            return profiles.first { $0.id == entry?.profileID }
        case .rotation:
            let options = favorites.compactMap { id in profiles.first { $0.id == id } }
            guard !options.isEmpty else { return nil }
            let seconds = rotationStart == .distantPast ? 0 : max(date.timeIntervalSince(rotationStart), 0)
            let period = Double(max(1, rotationMinutes)) * 60
            let position = (seconds / period).rounded(.down).truncatingRemainder(dividingBy: Double(options.count))
            return options[Int(position)]
        }
    }

    mutating func remove(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        displays = displays.filter { $0.value != id }
        schedule.removeAll { $0.profileID == id }
        favorites.removeAll { $0 == id }
    }
}

enum DesktopWidgetKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case clock, date, battery
    var id: Self { self }

    var title: String {
        switch self {
        case .clock: String(localized: "Zegar na tapecie")
        case .date: String(localized: "Data na tapecie")
        case .battery: String(localized: "Poziom baterii na tapecie")
        }
    }
}

struct WidgetLocation: Codable, Equatable, Hashable, Sendable {
    let x: Double
    let y: Double

    init(x: Double, y: Double) {
        self.x = min(1, max(0, x))
        self.y = min(1, max(0, y))
    }

    static let center = WidgetLocation(x: 0.5, y: 0.5)
}

struct DesktopOptions: Codable, Equatable, Sendable {
    enum AudioSource: String, Codable, CaseIterable, Identifiable, Sendable {
        case off, microphone, system
        var id: Self { self }

        var title: String {
            switch self {
            case .off: String(localized: "Wyłączone")
            case .microphone: String(localized: "Mikrofon")
            case .system: String(localized: "Dźwięk systemu")
            }
        }
    }

    var pointerEffect = false
    var clickEffect = false
    var audioSource: AudioSource = .off
    var showClock = false
    var showDate = false
    var showBattery = false
    var widgetLocations: [DesktopWidgetKind: WidgetLocation]?
    var snapWidgets: Bool?

    func isEnabled(_ kind: DesktopWidgetKind) -> Bool {
        switch kind {
        case .clock: showClock
        case .date: showDate
        case .battery: showBattery
        }
    }

    func location(for kind: DesktopWidgetKind) -> WidgetLocation {
        widgetLocations?[kind] ?? .center
    }

    mutating func move(_ kind: DesktopWidgetKind, to location: WidgetLocation) {
        var locations = widgetLocations ?? [:]
        locations[kind] = location
        widgetLocations = locations
    }

    var staticOnBattery = false
    var pauseUntil: Date?
}
