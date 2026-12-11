import SwiftUI

struct DesktopSettingsView: View {
    @Environment(AppController.self) private var controller

    var body: some View {
        @Bindable var store = controller.store
        let options = $store.settings.desktop
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionTitle(title: "Interakcje i widżety", symbol: "cursorarrow.rays")
            Toggle("Światło za kursorem", isOn: options.pointerEffect)
            Toggle("Fala po kliknięciu w pulpit", isOn: options.clickEffect)
            Picker("Reakcja na dźwięk", selection: options.audioSource) {
                ForEach(DesktopOptions.AudioSource.allCases) { Text($0.title).tag($0) }
            }
            if let error = controller.wallpaper.audio.error {
                Text(error).font(.caption).foregroundStyle(Theme.Colors.textSecondary)
            }
            Divider()
            widget("Zegar na tapecie", enabled: options.showClock, position: options.clockPosition)
            widget("Data na tapecie", enabled: options.showDate, position: options.datePosition)
            widget("Poziom baterii na tapecie", enabled: options.showBattery, position: options.batteryPosition)
            Divider()
            Toggle("Statyczna tapeta podczas pracy na baterii", isOn: options.staticOnBattery)
            Text("Aby wstrzymywać animację w trybie skupienia, dodaj filtr Lumena w Ustawieniach systemowych.")
                .font(.caption).foregroundStyle(Theme.Colors.textSecondary)
        }
        .card()
    }

    private func widget(_ title: LocalizedStringKey, enabled: Binding<Bool>,
                        position: Binding<WidgetPosition?>) -> some View {
        HStack {
            Toggle(title, isOn: enabled)
            Spacer()
            if enabled.wrappedValue {
                Picker("Położenie", selection: Binding(
                    get: { position.wrappedValue ?? .bottomTrailing },
                    set: { position.wrappedValue = $0 == .bottomTrailing ? nil : $0 }
                )) {
                    ForEach(WidgetPosition.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .accessibilityLabel(Text(title))
            }
        }
    }

}
