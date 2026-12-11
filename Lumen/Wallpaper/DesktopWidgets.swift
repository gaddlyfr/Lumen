import SwiftUI

struct DesktopWidgets: View {
    var clock = false
    var date = false
    var battery = false
    var snapshot: Date?

    var body: some View {
        if clock || date || (battery && BatteryCharge.percent != nil) {
            if let snapshot {
                content(snapshot)
            } else {
                TimelineView(.everyMinute) { context in content(context.date) }
            }
        }
    }

    private func content(_ now: Date) -> some View {
        HStack {
            if clock { Text(now, format: .dateTime.hour().minute()).monospacedDigit() }
            if date { Text(now, format: .dateTime.weekday(.wide).day().month(.wide)) }
            if battery, let charge = BatteryCharge.percent {
                Label("\(charge)%", systemImage: "battery.50percent")
            }
        }
        .font(.system(.title2, design: .rounded, weight: .semibold))
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .foregroundStyle(.white)
        .background(.black.opacity(0.58), in: Capsule())
        .padding(28)
    }
}


struct PositionedDesktopWidgets: View {
    let options: DesktopOptions
    var snapshot: Date?
    var scale: CGFloat = 1

    var body: some View {
        ZStack {
            ForEach(WidgetPosition.allCases) { position in
                let widgets = options.widgets(at: position)
                if widgets.clock || widgets.date || widgets.battery {
                    DesktopWidgets(clock: widgets.clock, date: widgets.date, battery: widgets.battery, snapshot: snapshot)
                        .scaleEffect(scale, anchor: position.anchor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: position.alignment)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private extension WidgetPosition {
    var alignment: Alignment {
        switch self {
        case .topLeading: .topLeading
        case .topTrailing: .topTrailing
        case .bottomLeading: .bottomLeading
        case .bottomTrailing: .bottomTrailing
        }
    }

    var anchor: UnitPoint {
        switch self {
        case .topLeading: .topLeading
        case .topTrailing: .topTrailing
        case .bottomLeading: .bottomLeading
        case .bottomTrailing: .bottomTrailing
        }
    }
}
