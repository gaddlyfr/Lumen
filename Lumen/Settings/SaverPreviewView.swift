import SwiftUI

struct SaverPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var appearance = SaverAppearance.load()

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            appearance.preview(frameRate: 15)
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            SaverAppearanceFields(appearance: $appearance)
            HStack {
                Spacer()
                Button("Anuluj") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Zapisz") {
                    appearance.save()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 510)
    }
}
