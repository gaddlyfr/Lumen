import SwiftUI

struct DesktopClick {
    let point: CGPoint
    let time = Date()

    static func occurredOnDesktop(_ point: CGPoint) -> Bool {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        // Na poziomie pulpitu okno Lumena nigdy nie odbiera zdarzenia. Pomijamy klik, jeśli zasłania je okno aplikacji.
        return !windows.contains { window in
            guard let layer = window[kCGWindowLayer as String] as? Int, layer >= 0,
                  (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return false }
            return frame.contains(point)
        }
    }
}

struct DesktopInteraction: View {
    let frame: CGRect
    let options: DesktopOptions
    let click: DesktopClick?
    let audio: AudioReaction
    let paused: Bool
    let color: Color

    var body: some View {
        if !paused && (options.pointerEffect || options.clickEffect || options.audioSource != .off) {
            TimelineView(.animation(minimumInterval: 1.0 / 24)) { timeline in
                Canvas { context, size in
                    if options.pointerEffect {
                        let pointer = NSEvent.mouseLocation
                        if frame.contains(pointer) {
                            let center = CGPoint(x: pointer.x - frame.minX, y: frame.maxY - pointer.y)
                            let radius: CGFloat = 110
                            let area = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                            context.fill(Path(ellipseIn: area), with: .radialGradient(
                                Gradient(colors: [color.opacity(0.24), .clear]), center: center,
                                startRadius: 0, endRadius: radius))
                        }
                    }
                    if options.clickEffect, let click, frame.contains(click.point) {
                        let age = timeline.date.timeIntervalSince(click.time)
                        if (0..<0.8).contains(age) {
                            let radius = 8 + age * 160
                            let center = CGPoint(x: click.point.x - frame.minX, y: frame.maxY - click.point.y)
                            let circle = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                            context.stroke(Path(ellipseIn: circle), with: .color(color.opacity((1 - age / 0.8) * 0.8)), lineWidth: 2)
                        }
                    }
                    if options.audioSource != .off {
                        let level = audio.level(at: timeline.date)
                        let center = CGPoint(x: size.width / 2, y: size.height)
                        let radius = min(size.width, size.height) * (0.32 + level * 0.45)
                        context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                            Gradient(colors: [color.opacity(level * 0.55), .clear]), center: center,
                            startRadius: 0, endRadius: radius))
                    }
                }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
    }
}
