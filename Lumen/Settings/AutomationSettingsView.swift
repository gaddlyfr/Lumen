import SwiftUI
import UniformTypeIdentifiers

struct AutomationSettingsView: View {
    @Environment(AppController.self) private var controller
    @State private var profileName = ""
    @State private var transferError: String?

    var body: some View {
        @Bindable var store = controller.store
        let config = $store.settings.automation
        let profiles = store.settings.automation.profiles

        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Monitory i automatyzacja", symbol: "display.2")
            HStack {
                TextField("Nazwa profilu", text: $profileName)
                Button("Zapisz bieżący styl") {
                    let profile = WallpaperProfile(name: profileName.trimmingCharacters(in: .whitespacesAndNewlines),
                                                   settings: store.settings)
                    guard profile.isPortable else { return }
                    store.settings.automation.profiles.append(profile)
                    profileName = ""
                }
                .disabled(profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          !WallpaperStyle.builtIn.contains(store.settings.wallpaperStyle))
            }
            Text("Profile zapisują wbudowany styl, kolory, prędkość i gęstość.")
                .font(.caption).foregroundStyle(Theme.Colors.textSecondary)
            profileRows(profiles, store: store)
            Button("Importuj profil…") { importProfile() }
            if let transferError { Text(transferError).font(.caption) }
            Hairline()
            ForEach(NSScreen.screens, id: \.profileKey) { screen in
                Picker(screen.localizedName, selection: config.displays[screen.profileKey]) {
                    Text("Ustawienie wspólne").tag(nil as UUID?)
                    ForEach(profiles) { Text($0.name).tag(Optional($0.id)) }
                }
            }

            Picker("Zmiana tapety", selection: Binding(
                get: { store.settings.automation.mode },
                set: { mode in
                    var automation = store.settings.automation
                    automation.mode = mode
                    if mode == .rotation { automation.rotationStart = Date() }
                    store.settings.automation = automation
                }
            )) {
                ForEach(WallpaperAutomation.Mode.allCases) { Text($0.title).tag($0) }
            }
            if store.settings.automation.mode == .schedule {
                schedule(config: config, profiles: profiles)
            }
            if store.settings.automation.mode == .rotation {
                Picker("Zmieniaj co", selection: config.rotationMinutes) {
                    ForEach([5, 15, 30, 60, 120], id: \.self) { Text("\($0) min").tag($0) }
                }
                ForEach(profiles) { profile in
                    Toggle(profile.name, isOn: Binding(
                        get: { store.settings.automation.favorites.contains(profile.id) },
                        set: { enabled in
                            var automation = store.settings.automation
                            automation.favorites.removeAll { $0 == profile.id }
                            if enabled { automation.favorites.append(profile.id) }
                            automation.rotationStart = Date()
                            store.settings.automation = automation
                        }
                    ))
                }
            }
        }
        .card()
    }

    private func profileRows(_ profiles: [WallpaperProfile], store: SettingsStore) -> some View {
        ForEach(profiles) { profile in
            HStack {
                Label(profile.name, systemImage: profile.style.symbol)
                Spacer()
                Button("Ustaw") {
                    var settings = store.settings
                    profile.apply(to: &settings)
                    settings.automation.mode = .off
                    settings.wallpaperEnabled = true
                    store.settings = settings
                }
                Button { exportProfile(profile) } label: {
                    Image(systemName: "square.and.arrow.up").accessibilityLabel("Eksportuj profil")
                }
                Button(role: .destructive) { store.settings.automation.remove(profile.id) } label: {
                    Image(systemName: "minus.circle")
                        .accessibilityLabel("Usuń profil")
                }
            }
        }
    }

    private func importProfile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        transferError = nil
        do {
            controller.store.settings.automation.profiles.append(try WallpaperLibrary.readProfile(url))
        } catch {
            transferError = error.localizedDescription
        }
    }

    private func exportProfile(_ profile: WallpaperProfile) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Lumen-profile.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        transferError = nil
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(profile).write(to: url, options: .atomic)
        } catch {
            transferError = error.localizedDescription
        }
    }

    private func schedule(config: Binding<WallpaperAutomation>, profiles: [WallpaperProfile]) -> some View {
        VStack(alignment: .leading) {
            ForEach(config.schedule) { entry in
                HStack {
                    DatePicker("Godzina", selection: Binding(
                        get: {
                            Calendar.current.date(bySettingHour: entry.minuteOfDay.wrappedValue / 60,
                                                  minute: entry.minuteOfDay.wrappedValue % 60,
                                                  second: 0, of: Date()) ?? Date()
                        },
                        set: { date in
                            let calendar = Calendar.current
                            entry.minuteOfDay.wrappedValue = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
                        }
                    ), displayedComponents: .hourAndMinute)
                    Picker("Profil", selection: entry.profileID) {
                        ForEach(profiles) { Text($0.name).tag($0.id) }
                    }
                    Button(role: .destructive) {
                        config.schedule.wrappedValue.removeAll { $0.id == entry.id.wrappedValue }
                    } label: {
                        Image(systemName: "minus.circle").accessibilityLabel("Usuń godzinę")
                    }
                }
            }
            Button("Dodaj godzinę") {
                guard let profile = profiles.first else { return }
                config.schedule.wrappedValue.append(.init(minuteOfDay: 18 * 60, profileID: profile.id))
            }
            .disabled(profiles.isEmpty)
        }
    }
}
