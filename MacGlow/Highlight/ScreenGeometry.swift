import AppKit

/// Przeliczanie współrzędnych: CoreGraphics (początek w lewym górnym rogu głównego ekranu, oś Y w dół)
/// ↔ Cocoa (lewy dolny róg, oś Y w górę) ↔ lokalne współrzędne widoku SwiftUI na danym ekranie.
enum ScreenGeometry {
    /// Ramka ekranu (Cocoa) wyrażona we współrzędnych CG.
    static func cgFrame(ofScreen screenFrame: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(
            x: screenFrame.minX,
            y: primaryHeight - screenFrame.maxY,
            width: screenFrame.width,
            height: screenFrame.height
        )
    }

    /// Prostokąt CG (np. okno z CGWindowList) w lokalnych współrzędnych widoku (lewy górny róg ekranu = 0,0).
    static func localRect(for cgRect: CGRect, screenFrame: CGRect, primaryHeight: CGFloat) -> CGRect {
        let screen = cgFrame(ofScreen: screenFrame, primaryHeight: primaryHeight)
        return CGRect(
            x: cgRect.minX - screen.minX,
            y: cgRect.minY - screen.minY,
            width: cgRect.width,
            height: cgRect.height
        )
    }

    /// Wysokość głównego ekranu (z paskiem menu) — punkt odniesienia współrzędnych CG.
    @MainActor
    static var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    /// Czy okno zajmuje cały ekran (tryb pełnoekranowy) — wtedy ramki nie rysujemy.
    static func isFullScreen(_ cgRect: CGRect, screens cgScreens: [CGRect], tolerance: CGFloat = 2) -> Bool {
        cgScreens.contains { screen in
            abs(screen.minX - cgRect.minX) <= tolerance && abs(screen.minY - cgRect.minY) <= tolerance
                && abs(screen.width - cgRect.width) <= tolerance && abs(screen.height - cgRect.height) <= tolerance
        }
    }
}
