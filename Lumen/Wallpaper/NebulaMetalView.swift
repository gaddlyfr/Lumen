import MetalKit
import SwiftUI

/// Tapeta renderowana shaderem Metal (mgławica, zorza, fale). Shader kompilowany w trakcie działania (bez Metal Toolchain w Xcode).
struct NebulaMetalView: NSViewRepresentable {
    var fragment = "nebulaFragment"
    var source = NebulaShader.source
    let palette: GlowPalette
    let speed: Double
    let density: Double
    let frameRate: Int
    let isPaused: Bool
    var colors: WallpaperColors?
    var onFrame: ((Float) -> Void)?

    func makeCoordinator() -> NebulaRenderer? {
        NebulaRenderer(fragment: fragment, source: source)
    }

    func makeNSView(context: Context) -> NSView {
        guard let renderer = context.coordinator else {
            // Brak Metal — spokojny gradient zamiast animacji.
            let fallback = NSHostingView(rootView: LinearGradient(
                colors: [(colors ?? WallpaperColors(palette)).secondary.opacity(0.5), .black], startPoint: .top, endPoint: .bottom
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
        let resolvedColors = colors ?? WallpaperColors(palette)
        let colorsChanged = renderer.colors != resolvedColors
        renderer.colors = resolvedColors
        renderer.onFrame = onFrame
        renderer.speed = speed
        renderer.density = density
        view.preferredFramesPerSecond = max(frameRate, 1)
        if view.isPaused != isPaused || renderer.needsInitialFrame || (isPaused && colorsChanged) {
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
    var colors: WallpaperColors?
    var speed: Double = 1
    var density: Double = 0.5
    var needsInitialFrame = true
    var onFrame: ((Float) -> Void)?

    /// - Parameter fragment: nazwa funkcji fragmentu w `NebulaShader.source` (mgławica, zorza, fale).
    init?(fragment fragmentName: String = "nebulaFragment", source: String = NebulaShader.source,
          device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device, let queue = device.makeCommandQueue(),
              let library = NebulaRenderer.cachedLibrary(source: source, device: device),
              let vertex = library.makeFunction(name: "nebulaVertex"),
              let fragment = library.makeFunction(name: fragmentName) else { return nil }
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

    /// Biblioteki Metal kompilujemy raz na źródło (kompilacja wbudowanych stylów trwa chwilę).
    nonisolated(unsafe) private static var libraries: [Int: MTLLibrary] = [:]
    private static let lock = NSLock()

    static func cachedLibrary(source: String, device: MTLDevice) -> MTLLibrary? {
        lock.lock(); defer { lock.unlock() }
        let key = source.hashValue
        if let library = libraries[key] { return library }
        guard let library = try? device.makeLibrary(source: source, options: nil) else { return nil }
        if libraries.count > 16 { libraries.removeAll() }
        libraries[key] = library
        return library
    }

    /// Kompiluje źródło i zwraca błąd kompilatora (dla edytora shaderów); nil = OK.
    static func compileError(source: String, fragment: String, device: MTLDevice? = MTLCreateSystemDefaultDevice()) -> String? {
        guard let device else { return String(localized: "Brak karty graficznej z obsługą Metal.") }
        do {
            let library = try device.makeLibrary(source: source, options: nil)
            guard library.makeFunction(name: fragment) != nil else {
                return String(localized: "Brak funkcji „\(fragment)”. Shader musi ją zawierać.")
            }
            return nil
        } catch {
            return error.localizedDescription
        }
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
        let frame = Float(time.truncatingRemainder(dividingBy: 10_000))
        if renderPass(pass, size: view.drawableSize, time: frame, finish: { $0.present(drawable) }) != nil {
            onFrame?(frame)
        }
    }

    /// Wspólne rysowanie: do drawable w MTKView lub do tekstury w testach.
    @discardableResult
    func renderPass(_ pass: MTLRenderPassDescriptor, size: CGSize, time: Float, finish: (MTLCommandBuffer) -> Void) -> MTLCommandBuffer? {
        guard let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        let resolvedColors = colors ?? WallpaperColors(palette)
        var uniforms = Uniforms(
            size: SIMD2(Float(size.width), Float(size.height)),
            time: time,
            density: Float(density),
            primary: GlowPalette.simd(resolvedColors.primaryHex),
            secondary: GlowPalette.simd(resolvedColors.secondaryHex)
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
    /// Pełne źródło wbudowanych stylów.
    static let source = prelude + builtInStyles + extraStyles

    /// Źródło dla własnego shadera: wspólny początek + kod użytkownika.
    static func customSource(_ userCode: String) -> String { prelude + "\n" + userCode }

    /// Wspólny początek: nagłówek, `Uniforms`, wierzchołki i funkcje szumu (hash21, valueNoise, fbm).
    static let prelude = """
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

    """

    static let builtInStyles = """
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

    // Zorza: trzy falujące wstęgi; ostra dolna krawędź, ku górze pionowe „promienie” zanikające z wysokością.
    static float auroraBand(float2 uv, float t, float seed) {
        float x = uv.x;
        float curve = 0.42 + 0.07 * sin(x * 2.6 + t * 0.25 + seed)
                    + 0.04 * sin(x * 6.3 - t * 0.4 + seed * 1.7)
                    + 0.08 * (fbm(float2(x * 1.8 + seed, t * 0.08)) - 0.5);
        float d = uv.y - curve;
        float rays = 0.55 + 0.45 * valueNoise(float2(x * 55.0 + seed * 10.0, t * 0.6));
        float above = exp(-max(d, 0.0) * 5.0) * rays;
        float edge = exp(-d * d * 900.0);
        return (d > 0.0 ? above : exp(d * 60.0)) + edge * 0.6;
    }

    fragment float4 auroraFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 uv = float2(position.x / max(u.size.x, 1.0), 1.0 - position.y / max(u.size.y, 1.0));
        uv.x *= u.size.x / max(u.size.y, 1.0);
        float t = u.time;
        float3 light = u.primary.rgb;
        float3 deep = u.secondary.rgb;

        float3 col = mix(float3(0.0), deep * 0.12, uv.y); // ciemne niebo, lekko jaśniejsze u góry
        float strength = 0.55 + u.density * 0.7;
        col += auroraBand(uv, t, 0.0) * mix(light, deep, 0.25) * 0.55 * strength;
        col += auroraBand(uv + float2(0.3, 0.12), t * 0.8, 3.1) * mix(deep, light, 0.35) * 0.4 * strength;
        col += auroraBand(uv + float2(-0.5, 0.22), t * 1.2, 6.7) * deep * 0.3 * strength;

        // Gwiazdy jak w mgławicy.
        float cellSize = 9.0;
        float2 cell = floor(position / cellSize);
        float s = hash21(cell + 7.0);
        float2 jitter = float2(hash21(cell + 23.0), hash21(cell + 57.0));
        float dist = length(position - (cell + 0.15 + 0.7 * jitter) * cellSize);
        float star = step(0.94 - u.density * 0.04, s) * smoothstep(1.2, 0.0, dist) * (0.5 + 0.5 * sin(t * 1.5 + s * 200.0));
        col += star * 0.8 * (1.0 - smoothstep(0.3, 0.9, col.g + col.b));

        // Poświata przy horyzoncie.
        col += deep * 0.10 * exp(-uv.y * 6.0);
        return float4(col, 1.0);
    }

    // Fale: kilka świecących linii fal nad przyciemnionymi wypełnieniami, przesuwających się w różnym tempie.
    fragment float4 wavesFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 uv = float2(position.x / max(u.size.x, 1.0), 1.0 - position.y / max(u.size.y, 1.0));
        float aspect = u.size.x / max(u.size.y, 1.0);
        float t = u.time;
        float3 light = u.primary.rgb;
        float3 deep = u.secondary.rgb;
        float3 col = deep * 0.06 * (1.0 - uv.y);

        int layers = int(4.0 + u.density * 3.0);
        for (int i = 0; i < 7; i++) {
            if (i >= layers) { break; }
            float fi = float(i);
            float base = 0.18 + fi * 0.075;
            float freq = (1.6 + fi * 0.45) * aspect;
            float wave = base
                + 0.035 * sin(uv.x * freq * 3.14159 + t * (0.35 + fi * 0.07) + fi * 1.3)
                + 0.018 * sin(uv.x * freq * 7.1 - t * (0.5 + fi * 0.05) + fi * 2.1)
                + 0.02 * (fbm(float2(uv.x * 3.0 + fi, t * 0.05)) - 0.5);
            float3 tint = mix(deep, light, fi / 6.0);
            float d = uv.y - wave;
            col = mix(col, tint * (0.10 + 0.04 * fi), step(d, 0.0) * 0.55);  // wypełnienie pod falą
            col += tint * exp(-abs(d) * 220.0) * 0.9;                          // świecąca linia
            col += tint * exp(-abs(d) * 28.0) * 0.08;                          // miękka poświata
        }
        // Delikatna mgiełka i winieta.
        float2 centered = uv - 0.5;
        col *= clamp(1.2 - dot(centered, centered) * 1.2, 0.0, 1.0);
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
