import Foundation

/// Dane bieżącego kadru przekazywane z aktywnego widoku do eksportu.
final class WallpaperPlayback {
    private let lock = NSLock()
    private var frame: (style: WallpaperStyle, time: Float)?
    var mediaTime: (() -> (url: URL, seconds: Double)?)?

    func record(style: WallpaperStyle, time: Float) {
        lock.withLock { frame = (style, time) }
    }

    func shaderTime(for style: WallpaperStyle) -> Float? {
        lock.withLock { frame?.style == style ? frame?.time : nil }
    }
}
