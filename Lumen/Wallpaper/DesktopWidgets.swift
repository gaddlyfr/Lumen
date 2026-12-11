import SwiftUI

struct DesktopWidget: View {
    let kind: DesktopWidgetKind
    var snapshot: Date?
    var scale: CGFloat = 1

    var body: some View {
        if let snapshot {
            label(snapshot)
        } else {
            TimelineView(.everyMinute) { context in label(context.date) }
        }
    }

    private func label(_ now: Date) -> some View {
        Group {
            switch kind {
            case .clock: Text(now, format: .dateTime.hour().minute()).monospacedDigit()
            case .date: Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
            case .battery:
                if let charge = BatteryCharge.percent {
                    Label("\(charge)%", systemImage: "battery.50percent")
                }
            }
        }
        .font(.system(size: 22 * scale, weight: .semibold, design: .rounded))
        .padding(.horizontal, 18 * scale)
        .padding(.vertical, 10 * scale)
        .foregroundStyle(.white)
        .background(.black.opacity(0.58), in: Capsule())
        .fixedSize()
    }
}

struct PositionedDesktopWidgets: View {
    static let coordinateSpace = "LumenWidgetSurface"

    let options: DesktopOptions
    var snapshot: Date?
    var scale: CGFloat = 1
    var onMove: ((DesktopWidgetKind, WidgetLocation) -> Void)?

    var body: some View {
        GeometryReader { surface in
            DesktopWidgetLayout(spacing: 8 * scale, inset: 12 * scale) {
                ForEach(DesktopWidgetKind.allCases) { kind in
                    if options.isEnabled(kind), kind != .battery || BatteryCharge.percent != nil {
                        tile(kind, in: surface.size)
                            .layoutValue(key: WidgetLocationKey.self, value: options.location(for: kind))
                    }
                }
            }
        }
        .coordinateSpace(name: Self.coordinateSpace)
        .allowsHitTesting(onMove != nil)
    }

    @ViewBuilder
    private func tile(_ kind: DesktopWidgetKind, in size: CGSize) -> some View {
        let widget = DesktopWidget(kind: kind, snapshot: snapshot, scale: scale)
        if let onMove {
            DraggableDesktopWidget(widget: widget, size: size, onMove: onMove)
        } else {
            widget
        }
    }
}

private struct WidgetLocationKey: LayoutValueKey {
    static let defaultValue = WidgetLocation.center
}

private struct DesktopWidgetLayout: Layout {
    let spacing: CGFloat
    let inset: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let groups = Dictionary(grouping: subviews) { $0[WidgetLocationKey.self] }
        for (location, group) in groups {
            let sizes = group.map { $0.sizeThatFits(.unspecified) }
            let width = sizes.reduce(0) { $0 + $1.width } + spacing * CGFloat(group.count - 1)
            let height = sizes.map(\.height).max() ?? 0
            let x = clampedCenter(location.x, length: bounds.width, item: width) + bounds.minX
            let y = clampedCenter(location.y, length: bounds.height, item: height) + bounds.minY
            var left = x - width / 2
            for (widget, size) in zip(group, sizes) {
                widget.place(at: CGPoint(x: left + size.width / 2, y: y), anchor: .center,
                             proposal: ProposedViewSize(size))
                left += size.width + spacing
            }
        }
    }

    private func clampedCenter(_ fraction: Double, length: CGFloat, item: CGFloat) -> CGFloat {
        let edge = min(length / 2, inset + item / 2)
        return min(length - edge, max(edge, fraction * length))
    }
}

private struct DraggableDesktopWidget: View {
    let widget: DesktopWidget
    let size: CGSize
    let onMove: (DesktopWidgetKind, WidgetLocation) -> Void
    @GestureState private var translation = CGSize.zero

    var body: some View {
        widget
            .overlay {
                Capsule().strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .offset(translation)
            .overlay {
                GeometryReader { tile in
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(drag(tile))
                }
            }
            .accessibilityLabel(widget.kind.title)
    }

    private func drag(_ tile: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(PositionedDesktopWidgets.coordinateSpace))
            .updating($translation) { value, state, _ in state = value.translation }
            .onEnded { value in
                guard size.width > 0, size.height > 0 else { return }
                let rect = tile.frame(in: .named(PositionedDesktopWidgets.coordinateSpace))
                let x = (rect.midX + value.translation.width) / size.width
                let y = (rect.midY + value.translation.height) / size.height
                onMove(widget.kind, WidgetLocation(x: x, y: y))
            }
    }
}
