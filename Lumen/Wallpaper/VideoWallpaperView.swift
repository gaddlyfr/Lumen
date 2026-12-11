import AVFoundation
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Tapeta z własnego pliku: wideo (MP4, MOV…) w pętli bez dźwięku albo animowany GIF.
/// Wypełnia ekran (przycinając brzegi) i zatrzymuje się razem z resztą tapety.
struct VideoWallpaperView: NSViewRepresentable {
    let url: URL
    let isPaused: Bool
    var playback: WallpaperPlayback?

    static func isGIF(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .gif) ?? false
    }

    static func canPlay(_ url: URL) async throws -> Bool {
        guard url.isFileURL, FileManager.default.isReadableFile(atPath: url.path) else { return false }
        if isGIF(url) {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return false }
            return CGImageSourceGetCount(source) > 0 && CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
        }
        let asset = AVURLAsset(url: url)
        guard try await asset.load(.isPlayable) else { return false }
        let tracks = try await asset.loadTracks(withMediaType: .video)
        return !tracks.isEmpty
    }

    func makeNSView(context: Context) -> MediaLayerView {
        let view = MediaLayerView()
        view.load(url)
        playback?.mediaTime = { [weak view] in
            guard let view, let url = view.url else { return nil }
            return (url, view.currentTime)
        }
        view.setPaused(isPaused)
        return view
    }

    func updateNSView(_ view: MediaLayerView, context: Context) {
        if view.url != url { view.load(url) }
        view.setPaused(isPaused)
    }

    static func dismantleNSView(_ view: MediaLayerView, coordinator: ()) {
        view.unload()
    }
}

final class MediaLayerView: NSView {
    private(set) var url: URL?
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var playerLayer: AVPlayerLayer?
    private var gifLayer: CALayer?
    private var paused = false
    private var gifStart = 0.0

    var currentTime: Double {
        if let player { return player.currentTime().seconds }
        if let gifLayer { return max(0, gifLayer.convertTime(CACurrentMediaTime(), from: nil) - gifStart) }
        return 0
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer?.frame = bounds
        gifLayer?.frame = bounds
        CATransaction.commit()
    }

    func load(_ url: URL) {
        unload()
        self.url = url
        if VideoWallpaperView.isGIF(url) {
            loadGIF(url)
        } else {
            let item = AVPlayerItem(url: url)
            let player = AVQueuePlayer()
            player.isMuted = true
            player.preventsDisplaySleepDuringVideoPlayback = false
            looper = AVPlayerLooper(player: player, templateItem: item)
            let layer = AVPlayerLayer(player: player)
            layer.videoGravity = .resizeAspectFill
            layer.frame = bounds
            self.layer?.addSublayer(layer)
            self.player = player
            playerLayer = layer
            if !paused { player.play() }
        }
    }

    private func loadGIF(_ url: URL) {
        guard let animation = GIFFrames.animation(url: url) else { return }
        let layer = CALayer()
        layer.contentsGravity = .resizeAspectFill
        layer.frame = bounds
        layer.contents = animation.firstFrame
        self.layer?.addSublayer(layer)
        gifStart = layer.convertTime(CACurrentMediaTime(), from: nil)
        animation.animation.beginTime = gifStart
        layer.add(animation.animation, forKey: "gif")
        gifLayer = layer
        if paused { pauseLayer(layer) }
    }

    func setPaused(_ paused: Bool) {
        guard paused != self.paused else { return }
        self.paused = paused
        if let player { paused ? player.pause() : player.play() }
        if let gifLayer { paused ? pauseLayer(gifLayer) : resumeLayer(gifLayer) }
    }

    func unload() {
        player?.pause()
        looper = nil
        player = nil
        playerLayer?.removeFromSuperlayer()
        playerLayer = nil
        gifLayer?.removeFromSuperlayer()
        gifLayer = nil
        url = nil
    }

    private func pauseLayer(_ layer: CALayer) {
        let paused = layer.convertTime(CACurrentMediaTime(), from: nil)
        layer.speed = 0
        layer.timeOffset = paused
    }

    private func resumeLayer(_ layer: CALayer) {
        let pausedTime = layer.timeOffset
        layer.speed = 1
        layer.timeOffset = 0
        layer.beginTime = 0
        layer.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - pausedTime
    }
}

/// Klatki GIF-a jako animacja Core Animation (płynna, bez timera na głównym wątku).
enum GIFFrames {
    struct Result {
        let firstFrame: CGImage
        let animation: CAKeyframeAnimation
        let frameCount: Int
        let duration: Double
    }

    static let maxFrames = 400

    static func animation(url: URL) -> Result? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let count = min(CGImageSourceGetCount(source), maxFrames)
        guard count > 0 else { return nil }
        var frames: [CGImage] = []
        var delays: [Double] = []
        for index in 0..<count {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            frames.append(image)
            delays.append(delay(source: source, index: index))
        }
        guard let first = frames.first else { return nil }
        let total = delays.reduce(0, +)
        let animation = CAKeyframeAnimation(keyPath: "contents")
        animation.values = frames
        animation.calculationMode = .discrete
        var elapsed = 0.0
        animation.keyTimes = delays.map { delay in
            defer { elapsed += delay }
            return NSNumber(value: elapsed / max(total, 0.001))
        }
        animation.duration = max(total, 0.1)
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        return Result(firstFrame: first, animation: animation, frameCount: frames.count, duration: total)
    }

    /// Czas wyświetlania klatki; przeglądarki traktują < 20 ms jako 100 ms — robimy tak samo.
    static func delay(source: CGImageSource, index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let value = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double) ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
        return value < 0.02 ? 0.1 : value
    }
}

struct StaticMediaView: View {
    let url: URL
    @State private var frame: CGImage?

    var body: some View {
        GeometryReader { geometry in
            if let frame {
                Image(decorative: frame, scale: 1)
                    .resizable().scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            }
        }
        .task(id: url) {
            frame = nil
            let image = try? await Self.image(in: url, maximumSize: CGSize(width: 1920, height: 1080))
            if !Task.isCancelled { frame = image }
        }
    }

    static func image(in url: URL, maximumSize: CGSize, seconds: Double = 0) async throws -> CGImage? {
        if VideoWallpaperView.isGIF(url) {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: max(maximumSize.width, maximumSize.height)
            ]
            let count = min(CGImageSourceGetCount(source), GIFFrames.maxFrames)
            let delays = (0..<count).map { GIFFrames.delay(source: source, index: $0) }
            let duration = delays.reduce(0, +)
            var remaining = duration > 0 && seconds.isFinite ? max(0, seconds).truncatingRemainder(dividingBy: duration) : 0
            let index = delays.firstIndex { delay in
                defer { remaining -= delay }
                return remaining < delay
            } ?? 0
            return CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
        }
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = maximumSize
        generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 30)
        generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 30)
        let time = CMTime(seconds: seconds.isFinite ? max(0, seconds) : 0, preferredTimescale: 600)
        return try await generator.image(at: time).image
    }
}
