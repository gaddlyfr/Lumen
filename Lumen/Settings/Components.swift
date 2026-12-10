import SwiftUI

/// Kółka z gradientami palet do wyboru.
struct PalettePicker: View {
    @Binding var selection: GlowPalette

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            ForEach(GlowPalette.presets + [.custom]) { palette in
                Button {
                    withAnimation(Theme.spring) { selection = palette }
                } label: {
                    Circle()
                        .fill(palette.gradient)
                        .frame(width: 22, height: 22)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(selection == palette ? 0.95 : 0), lineWidth: 2)
                                .padding(-4)
                        )
                        .shadow(color: palette.primary.opacity(selection == palette ? 0.8 : 0), radius: 6)
                        .padding(4)
                }
                .buttonStyle(.plain)
                .help(Text(palette.title))
                .accessibilityLabel(Text(palette.title))
                .accessibilityAddTraits(selection == palette ? .isSelected : [])
            }
        }
    }
}

/// Wybór stylu tapety (lista z ikonami). Własne wideo i shader pojawiają się, gdy są ustawione.
struct StylePicker: View {
    @Binding var selection: WallpaperStyle
    var hasVideo = false
    var hasShader = false

    private var styles: [WallpaperStyle] {
        WallpaperStyle.builtIn + (hasVideo ? [.video] : []) + (hasShader ? [.customShader] : [])
    }

    var body: some View {
        Picker("Styl", selection: $selection) {
            ForEach(styles) { style in
                Label(style.title, systemImage: style.symbol).tag(style)
            }
        }
        .pickerStyle(.menu)
    }
}

/// Suwak z etykietą i wartością.
struct LabeledSlider: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    var format: (Double) -> String = { String(format: "%.0f", $0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Text(format(value))
                    .monospacedDigit()
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            Slider(value: $value, in: range)
                .tint(Theme.Colors.accent)
                .accessibilityLabel(Text(title))
        }
    }
}

struct SectionTitle: View {
    let title: LocalizedStringKey
    let symbol: String

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.accentGradient)
        }
        .font(.headline)
        .foregroundStyle(Theme.Colors.textPrimary)
    }
}
