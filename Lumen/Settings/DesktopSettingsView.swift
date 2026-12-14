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
            Hairline()
            Toggle("Zegar na tapecie", isOn: options.showClock)
            Toggle("Data na tapecie", isOn: options.showDate)
            Toggle("Poziom baterii na tapecie", isOn: options.showBattery)
            Button("Przesuń widżety…") { controller.widgetPlacementEditor.open(controller: controller) }
                .disabled(!DesktopWidgetKind.allCases.contains(where: {
                    store.settings.desktop.isEnabled($0) && ($0 != .battery || BatteryCharge.percent != nil)
                }))
            Hairline()
            Toggle("Statyczna tapeta podczas pracy na baterii", isOn: options.staticOnBattery)
            Text("Aby wstrzymywać animację w trybie skupienia, dodaj filtr Lumena w Ustawieniach systemowych.")
                .font(.caption).foregroundStyle(Theme.Colors.textSecondary)
        }
        .card()
    }
}
