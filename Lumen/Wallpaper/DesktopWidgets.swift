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
    var onMove: (([DesktopWidgetKind: WidgetLocation]) -> Void)?
    @State private var frames: [DesktopWidgetKind: CGRect] = [:]
    @State private var guide: WidgetSnap?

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
            .overlay {
                if let guide {
                    Canvas { context, size in
                        var lines = Path()
                        if let x = guide.verticalGuide {
                            lines.move(to: CGPoint(x: x, y: 0))
                            lines.addLine(to: CGPoint(x: x, y: size.height))
                        }
                        if let y = guide.horizontalGuide {
                            lines.move(to: CGPoint(x: 0, y: y))
                            lines.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        context.stroke(lines, with: .color(.cyan.opacity(0.9)),
                                       style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
        }
        .coordinateSpace(name: Self.coordinateSpace)
        .onPreferenceChange(WidgetFramesKey.self) { frames = $0 }
        .onPreferenceChange(WidgetGuideKey.self) { guide = $0 }
        .allowsHitTesting(onMove != nil)
    }

    @ViewBuilder
    private func tile(_ kind: DesktopWidgetKind, in size: CGSize) -> some View {
        let widget = DesktopWidget(kind: kind, snapshot: snapshot, scale: scale)
        if let onMove {
            let neighbors = (options.snapWidgets ?? true) ? DesktopWidgetKind.allCases.compactMap { other in
                other == kind ? nil : frames[other]
            } : []
            DraggableDesktopWidget(widget: widget, size: size, neighbors: neighbors) { moved, location in
                var locations = [moved: location]
                // Pozostałe widżety w grupie zachowują widoczne położenie po wyciągnięciu jednego z nich.
                for (other, frame) in frames where other != moved && options.location(for: other) == options.location(for: moved) {
                    locations[other] = WidgetLocation(x: frame.midX / size.width, y: frame.midY / size.height)
                }
                onMove(locations)
            }
        } else {
            widget
        }
    }
}

private struct WidgetFramesKey: PreferenceKey {
    static let defaultValue: [DesktopWidgetKind: CGRect] = [:]

    static func reduce(value: inout [DesktopWidgetKind: CGRect], nextValue: () -> [DesktopWidgetKind: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

private struct WidgetGuideKey: PreferenceKey {
    static let defaultValue: WidgetSnap? = nil

    static func reduce(value: inout WidgetSnap?, nextValue: () -> WidgetSnap?) {
        value = nextValue() ?? value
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
    let neighbors: [CGRect]
    let onMove: (DesktopWidgetKind, WidgetLocation) -> Void
    @GestureState private var dragPreview: WidgetSnap?

    private var translation: CGSize {
        guard let dragPreview else { return .zero }
        return CGSize(width: dragPreview.center.x, height: dragPreview.center.y)
    }

    var body: some View {
        widget
            .overlay {
                Capsule().strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .offset(translation)
            .overlay {
                GeometryReader { tile in
                    let frame = tile.frame(in: .named(PositionedDesktopWidgets.coordinateSpace))
                    Color.clear
                        .contentShape(Rectangle())
                        .preference(key: WidgetFramesKey.self, value: [widget.kind: frame])
                        .preference(key: WidgetGuideKey.self, value: dragPreview)
                        .gesture(drag(from: frame))
                }
            }
            .accessibilityLabel(widget.kind.title)
    }

    private func drag(from frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(PositionedDesktopWidgets.coordinateSpace))
            .updating($dragPreview) { value, state, _ in
                var preview = snapped(from: frame, translation: value.translation)
                preview.center.x -= frame.midX
                preview.center.y -= frame.midY
                state = preview
            }
            .onEnded { value in
                guard size.width > 0, size.height > 0 else { return }
                let point = snapped(from: frame, translation: value.translation).center
                onMove(widget.kind, WidgetLocation(x: point.x / size.width, y: point.y / size.height))
            }
    }

    private func snapped(from frame: CGRect, translation: CGSize) -> WidgetSnap {
        let moving = frame.offsetBy(dx: translation.width, dy: translation.height)
        return WidgetSnap.resolve(moving, near: neighbors)
    }
}
