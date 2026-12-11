import ImageIO
import Metal
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum WallpaperFrameExporter {
    static func export(settings: GlowSettings, shader: String?, date: Date, size: CGSize, to url: URL,
                       playback: WallpaperPlayback? = nil, staticMedia: Bool = false) async throws {
        let base: CGImage?
        let colors = WallpaperColors(settings.wallpaperPalette, custom: (settings.customPrimary, settings.customSecondary))
        if settings.wallpaperStyle == .video {
            guard let video = settings.availableVideoURL else { throw ExportError.renderFailed }
            let active = staticMedia ? nil : playback?.mediaTime?()
            let seconds = active?.url == video ? active?.seconds ?? 0 : 0
            base = try await StaticMediaView.image(in: video, maximumSize: size, seconds: seconds)
            guard base != nil else { throw ExportError.renderFailed }
        } else if let fragment = settings.wallpaperStyle.shaderFragment ?? (shader == nil ? nil : UserShader.entryPoint) {
            let renderer = NebulaRenderer(fragment: fragment, source: shader ?? NebulaShader.source)
            renderer?.colors = colors
            renderer?.density = settings.density
            let time = date.timeIntervalSince(WallpaperView.start) * settings.speed
            let displayedTime = playback?.shaderTime(for: settings.wallpaperStyle)
            base = renderer?.snapshot(size: size, time: displayedTime ?? Float(time.truncatingRemainder(dividingBy: 10_000)))
            guard base != nil else { throw ExportError.renderFailed }
        } else {
            base = nil
        }

        let view = ZStack(alignment: .bottomTrailing) {
            if let base {
                Image(decorative: base, scale: 1)
                    .resizable().scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            } else {
                WallpaperView(style: settings.wallpaperStyle, palette: settings.wallpaperPalette, speed: settings.speed,
                              density: settings.density, frameRate: settings.frameRate, isPaused: true,
                              colors: colors, snapshot: date)
            }
            DesktopWidgets(clock: settings.desktop.showClock, date: settings.desktop.showDate,
                           battery: settings.desktop.showBattery, snapshot: date)
                .scaleEffect(max(1, size.width / 1920), anchor: .bottomTrailing)
        }
        .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        guard let image = renderer.cgImage else { throw ExportError.renderFailed }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw ExportError.renderFailed
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw ExportError.renderFailed }
        try (data as Data).write(to: url, options: .atomic)
    }

    enum ExportError: LocalizedError {
        case renderFailed
        var errorDescription: String? { String(localized: "Nie udało się wyrenderować tapety.") }
    }
}

private extension NebulaRenderer {
    func snapshot(size: CGSize, time: Float) -> CGImage? {
        let width = Int(size.width)
        let height = Int(size.height)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width,
                                                                  height: height, mipmapped: false)
        descriptor.usage = .renderTarget
        descriptor.storageMode = device.hasUnifiedMemory ? .shared : .managed
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        guard let command = renderPass(pass, size: size, time: time, finish: { command in
            if !device.hasUnifiedMemory, let blit = command.makeBlitCommandEncoder() {
                blit.synchronize(resource: texture)
                blit.endEncoding()
            }
        }) else { return nil }
        command.waitUntilCompleted()
        guard command.status == .completed else { return nil }

        let rowBytes = width * 4
        var bytes = Data(count: rowBytes * height)
        bytes.withUnsafeMutableBytes { region in
            guard let pointer = region.baseAddress else { return }
            texture.getBytes(pointer, bytesPerRow: rowBytes, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        guard let provider = CGDataProvider(data: bytes as CFData),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: rowBytes,
                       space: colorSpace, bitmapInfo: [.byteOrder32Little, CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue)],
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
