import Foundation
import Observation

@Observable
@MainActor
final class SettingsStore {
    var settings: GlowSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            onChange?(settings)
        }
    }

    /// Wywoływane po każdej zmianie ustawień (kontroler stosuje je do nakładek).
    @ObservationIgnored var onChange: ((GlowSettings) -> Void)?

    private let defaults: UserDefaults
    private static let key = "MacGlow.settings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(GlowSettings.self, from: data) {
            settings = decoded
        } else {
            settings = GlowSettings()
        }
    }

    func reset() {
        settings = GlowSettings()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Self.key)
        }
    }
}
