import MetalKit
import SwiftUI

/// Mgławica renderowana przez Metal. Shader kompilowany w trakcie działania (bez Metal Toolchain w Xcode).
struct NebulaMetalView: NSViewRepresentable {
    let palette: GlowPalette
    let speed: Double
    let density: Double
    let frameRate: Int
    let isPaused: Bool

    func makeCoordinator() -> NebulaRenderer? {
        NebulaRenderer()
    }

    func makeNSView(context: Context) -> NSView {
        guard let renderer = context.coordinator else {
            // Brak Metal — spokojny gradient zamiast animacji.
            let fallback = NSHostingView(rootView: LinearGradient(
                colors: [palette.secondary.opacity(0.5), .black], startPoint: .top, endPoint: .bottom
            ))
            return fallback
        }
        let view = ReducedResolutionMTKView(frame: .zero, device: renderer.device)
        view.delegate = renderer
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.autoResizeDrawable = false
        view.enableSetNeedsDisplay = false
        view.layer?.isOpaque = true
        update(view, renderer: renderer)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let view = nsView as? MTKView, let renderer = context.coordinator else { return }
        update(view, renderer: renderer)
    }

    private func update(_ view: MTKView, renderer: NebulaRenderer) {
        renderer.palette = palette
        renderer.speed = speed
        renderer.density = density
        view.preferredFramesPerSecond = max(frameRate, 1)
        if view.isPaused != isPaused || renderer.needsInitialFrame {
            view.isPaused = isPaused
            renderer.resetClock()
            // Wstrzymany MTKView nic nie rysuje — dajemy mu jedną klatkę, żeby tapeta nie była czarna.
            if isPaused {
                renderer.needsInitialFrame = true
                DispatchQueue.main.async { [weak view] in
                    guard let view, view.bounds.width > 0 else { return }
                    view.draw()
                    renderer.needsInitialFrame = false
                }
            } else {
                renderer.needsInitialFrame = false
            }
        }
    }
}

/// MTKView rysujący w rozdzielczości 1× (na Retinie połowa pikseli) — mgławica jest miękka, różnicy nie widać.
final class ReducedResolutionMTKView: MTKView {
    var resolutionScale: CGFloat = 1

    override func layout() {
        super.layout()
        updateDrawableSize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateDrawableSize()
    }

    private func updateDrawableSize() {
        let scale = resolutionScale
        let size = CGSize(width: max(1, bounds.width * scale), height: max(1, bounds.height * scale))
        if drawableSize != size { drawableSize = size }
    }
}

final class NebulaRenderer: NSObject, MTKViewDelegate {
    struct Uniforms {
        var size: SIMD2<Float>
        var time: Float
        var density: Float
        var primary: SIMD4<Float>
        var secondary: SIMD4<Float>
    }

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private var time: Double = 0
    private var lastFrame: CFTimeInterval?

    var palette: GlowPalette = .violet
    var speed: Double = 1
    var density: Double = 0.5
    var needsInitialFrame = true

    init?(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device, let queue = device.makeCommandQueue(),
              let library = try? device.makeLibrary(source: NebulaShader.source, options: nil),
              let vertex = library.makeFunction(name: "nebulaVertex"),
              let fragment = library.makeFunction(name: "nebulaFragment") else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        // Losowy punkt startowy — każde uruchomienie wygląda trochę inaczej.
        time = Double.random(in: 0...500)
    }

    func resetClock() {
        lastFrame = nil
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        if let lastFrame {
            // Krok czasu ograniczony — po wybudzeniu animacja nie „przeskakuje”.
            time += min(now - lastFrame, 0.1) * speed
        }
        lastFrame = now

        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
        renderPass(pass, size: view.drawableSize, time: Float(time.truncatingRemainder(dividingBy: 10_000))) { buffer in
            buffer.present(drawable)
        }
    }

    /// Wspólne rysowanie: do drawable w MTKView lub do tekstury w testach.
    @discardableResult
    func renderPass(_ pass: MTLRenderPassDescriptor, size: CGSize, time: Float, finish: (MTLCommandBuffer) -> Void) -> MTLCommandBuffer? {
        guard let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        var uniforms = Uniforms(
            size: SIMD2(Float(size.width), Float(size.height)),
            time: time,
            density: Float(density),
            primary: palette.simdPrimary,
            secondary: palette.simdSecondary
        )
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        finish(buffer)
        buffer.commit()
        return buffer
    }
}

extension GlowPalette {
    var simdPrimary: SIMD4<Float> { Self.simd(hexColors.primary) }
    var simdSecondary: SIMD4<Float> { Self.simd(hexColors.secondary) }

    static func simd(_ hex: UInt32) -> SIMD4<Float> {
        SIMD4(Float((hex >> 16) & 0xFF) / 255, Float((hex >> 8) & 0xFF) / 255, Float(hex & 0xFF) / 255, 1)
    }
}

/// Źródło shadera: zawirowany szum fraktalny (fBm) w kolorach palety + migoczące gwiazdy i winieta.
enum NebulaShader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float2 size;
        float time;
        float density;
        float4 primary;
        float4 secondary;
    };

    struct VertexOut {
        float4 position [[position]];
    };

    vertex VertexOut nebulaVertex(uint vid [[vertex_id]]) {
        float2 positions[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        VertexOut out;
        out.position = float4(positions[vid], 0.0, 1.0);
        return out;
    }

    static float hash21(float2 p) {
        float3 p3 = fract(float3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.x + p3.y) * p3.z);
    }

    static float valueNoise(float2 p) {
        float2 i = floor(p);
        float2 f = fract(p);
        float a = hash21(i);
        float b = hash21(i + float2(1.0, 0.0));
        float c = hash21(i + float2(0.0, 1.0));
        float d = hash21(i + float2(1.0, 1.0));
        float2 u = f * f * (3.0 - 2.0 * f);
        return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
    }

    static float fbm(float2 p) {
        float value = 0.0;
        float amplitude = 0.5;
        for (int i = 0; i < 4; i++) {
            value += amplitude * valueNoise(p);
            p = p * 2.03 + float2(1.7, 9.2);
            amplitude *= 0.5;
        }
        return value;
    }

    fragment float4 nebulaFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 uv = position / max(u.size.y, 1.0);
        float t = u.time * 0.04;

        float2 q = float2(fbm(uv * 1.4 + float2(0.0, t)), fbm(uv * 1.4 + float2(5.2, -t)));
        float2 r = float2(fbm(uv * 1.2 + 2.0 * q + float2(1.7 + t * 0.6, 9.2)),
                          fbm(uv * 1.2 + 2.0 * q + float2(8.3, 2.8 - t * 0.4)));
        float n = fbm(uv * 1.1 + 2.2 * r);

        float glow = pow(smoothstep(0.25, 0.9, n), 1.8);
        float3 deep = u.secondary.rgb;
        float3 light = u.primary.rgb;
        float3 col = mix(deep * 0.5, light, clamp(r.x * r.x * 1.8, 0.0, 1.0));
        col *= glow * (0.55 + u.density * 0.7);
        // Delikatna mgiełka w tle, żeby czerń nie była martwa.
        col += deep * 0.05 * smoothstep(0.2, 0.8, q.y);

        float2 centered = position / max(u.size, float2(1.0)) - 0.5;
        col *= clamp(1.2 - dot(centered, centered) * 1.5, 0.0, 1.0);

        // Gwiazdy: losowy punkt w każdej komórce siatki (bez widocznych rzędów).
        float cellSize = 9.0;
        float2 cell = floor(position / cellSize);
        float s = hash21(cell);
        float2 jitter = float2(hash21(cell + 17.0), hash21(cell + 41.0));
        float2 starCenter = (cell + 0.15 + 0.7 * jitter) * cellSize;
        float dist = length(position - starCenter);
        float threshold = 0.93 - u.density * 0.05;
        float twinkle = 0.5 + 0.5 * sin(u.time * (1.0 + s * 2.0) + s * 300.0);
        float star = step(threshold, s) * smoothstep(1.2, 0.0, dist) * twinkle;
        col += star * mix(float3(1.0), light, 0.35);

        return float4(col, 1.0);
    }
    """
}

#if DEBUG
extension NebulaRenderer {
    /// Render jednej klatki do tekstury (podgląd w testach).
    func renderOffscreen(to texture: MTLTexture, time: Float) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let buffer = renderPass(pass, size: CGSize(width: texture.width, height: texture.height), time: time) { buffer in
            if let blit = buffer.makeBlitCommandEncoder() {
                blit.synchronize(resource: texture)
                blit.endEncoding()
            }
        }
        buffer?.waitUntilCompleted()
    }
}
#endif
