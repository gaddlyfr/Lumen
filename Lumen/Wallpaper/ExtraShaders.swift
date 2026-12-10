import Foundation

/// Style dodane w 1.3.0: deszcz kodu, czarna dziura, lampa lawa, pikselowy ocean, galaktyka, synthwave.
/// Każdy korzysta z `Uniforms` i funkcji szumu z `NebulaShader.prelude`.
extension NebulaShader {
    static let extraStyles = """

    // MARK: Deszcz kodu — kolumny znaków spadających z różną prędkością.
    static float glyph(float2 cellUV, float seed) {
        // Znak 3×5 pikseli z losowych bitów.
        float2 g = floor(cellUV * float2(3.0, 5.0));
        if (cellUV.x < 0.08 || cellUV.x > 0.92 || cellUV.y < 0.06 || cellUV.y > 0.94) { return 0.0; }
        return step(0.45, hash21(g + seed * 13.1));
    }

    fragment float4 matrixFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float cell = 16.0;
        float2 cellIndex = floor(position / float2(cell * 0.75, cell));
        float2 cellUV = fract(position / float2(cell * 0.75, cell));
        float column = cellIndex.x;
        float rows = u.size.y / cell;

        float3 col = float3(0.0);
        // Dwie warstwy kropel w kolumnie (gęstość dodaje trzecią).
        int drops = 2 + int(u.density * 1.5);
        for (int k = 0; k < 4; k++) {
            if (k >= drops) { break; }
            float seed = hash21(float2(column, float(k) * 7.0));
            float speed = 4.0 + seed * 10.0;
            float trail = 8.0 + hash21(float2(column, 3.0 + float(k))) * 22.0;
            float head = fmod(u.time * speed + seed * 400.0, rows + trail * 2.0) - trail;
            float behind = head - cellIndex.y;
            if (behind >= 0.0 && behind < trail) {
                float fade = 1.0 - behind / trail;
                // Znak zmienia się co chwilę.
                float g = glyph(cellUV, hash21(cellIndex + floor(u.time * (2.0 + seed * 4.0))));
                float3 tint = behind < 1.0 ? mix(u.primary.rgb, float3(1.0), 0.6) : mix(u.secondary.rgb, u.primary.rgb, fade * 0.7);
                col = max(col, tint * g * pow(fade, 1.6));
            }
        }
        // Delikatna poświata i winieta.
        float2 centered = position / max(u.size, float2(1.0)) - 0.5;
        col *= clamp(1.15 - dot(centered, centered) * 1.2, 0.0, 1.0);
        col += u.secondary.rgb * 0.03;
        return float4(col, 1.0);
    }

    // MARK: Czarna dziura — dysk akrecyjny, pierścień fotonowy i soczewkowane gwiazdy.
    fragment float4 blackHoleFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 p = (position - u.size * float2(0.5, 0.5)) / max(u.size.y, 1.0);
        float rs = 0.085;
        float r = length(p);
        float t = u.time;

        // Soczewkowanie tła: gwiazdy przesunięte od środka.
        float2 lensed = p * (1.0 + rs * rs * 2.2 / max(r * r, 0.0005));
        float2 starPos = lensed * u.size.y;
        float cellSize = 7.0;
        float2 cell = floor(starPos / cellSize);
        float s = hash21(cell);
        float2 jitter = float2(hash21(cell + 11.0), hash21(cell + 29.0));
        float dist = length(starPos - (cell + 0.2 + 0.6 * jitter) * cellSize);
        float3 col = step(0.95 - u.density * 0.03, s) * smoothstep(1.1, 0.0, dist) * float3(0.9) * (0.6 + 0.4 * sin(t + s * 100.0));
        col += u.secondary.rgb * 0.04 * fbm(lensed * 3.0 + t * 0.01);

        // Dysk akrecyjny (spłaszczona elipsa) z wirującymi smugami.
        float2 d = float2(p.x, p.y / 0.22);
        float rd = length(d);
        float angle = atan2(d.y, d.x);
        float swirl = fbm(float2(angle * 3.0 - t * 0.9 + rd * 9.0, rd * 12.0));
        float diskMask = smoothstep(rs * 1.4, rs * 1.9, rd) * (1.0 - smoothstep(rs * 3.2, rs * 5.2, rd));
        float doppler = 0.65 + 0.55 * (d.x / max(rd, 0.001)); // jedna strona jaśniejsza
        float3 diskColor = mix(u.secondary.rgb, mix(u.primary.rgb, float3(1.0, 0.95, 0.9), 0.35), swirl);
        float front = p.y > 0.0 || r > rs * 1.05 ? 1.0 : 0.0; // przód dysku zasłania dziurę
        col += diskColor * diskMask * (0.4 + swirl * 1.3) * doppler * front * (0.8 + u.density * 0.5);

        // Tylna część dysku widoczna nad dziurą (łuk z soczewkowania).
        float arc = exp(-pow((r - rs * 1.55) / (rs * 0.18), 2.0)) * smoothstep(0.0, -0.02, p.y + rs * 0.2);
        col += mix(u.primary.rgb, float3(1.0), 0.3) * arc * (0.55 + 0.45 * swirl);

        // Pierścień fotonowy i horyzont zdarzeń.
        col += u.primary.rgb * exp(-pow((r - rs * 1.08) / (rs * 0.06), 2.0)) * 0.9;
        float hole = smoothstep(rs * 0.98, rs * 1.02, r);
        bool diskInFront = p.y > 0.0 && abs(d.y) < 0.03;
        col *= diskInFront ? 1.0 : hole;
        col += u.secondary.rgb * 0.15 * exp(-r * 6.0) * hole;
        return float4(col, 1.0);
    }

    // MARK: Lampa lawa — metakule unoszące się i opadające.
    fragment float4 lavaFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 uv = position / max(u.size.y, 1.0);
        float aspect = u.size.x / max(u.size.y, 1.0);
        float t = u.time * 0.18;
        float field = 0.0;
        float hue = 0.0;
        int count = 6 + int(u.density * 6.0);
        for (int i = 0; i < 12; i++) {
            if (i >= count) { break; }
            float fi = float(i);
            float seed = hash21(float2(fi, 4.2));
            float x = (0.1 + 0.8 * hash21(float2(fi, 1.3))) * aspect + 0.08 * sin(t * (0.7 + seed) + fi);
            float y = 0.5 + 0.48 * sin(t * (0.35 + seed * 0.5) + fi * 2.4);
            float radius = 0.06 + 0.09 * hash21(float2(fi, 9.1));
            float2 delta = uv - float2(x, y);
            float contribution = radius * radius / max(dot(delta, delta), 0.0001);
            field += contribution;
            hue += contribution * seed;
        }
        float mixValue = clamp(hue / max(field, 0.001), 0.0, 1.0);
        float3 blob = mix(u.secondary.rgb, u.primary.rgb, mixValue);
        float inside = smoothstep(0.95, 1.1, field);
        float rim = smoothstep(0.6, 1.0, field) * (1.0 - inside);
        float3 col = float3(0.0);
        col += blob * inside * (0.55 + 0.45 * smoothstep(1.0, 3.0, field));
        col += blob * rim * 0.35;
        // Ciepła poświata tła od dołu.
        col += u.secondary.rgb * 0.08 * (position.y / max(u.size.y, 1.0));
        return float4(col, 1.0);
    }

    // MARK: Pikselowy ocean — niebo, księżyc, fale w niskiej rozdzielczości i ograniczonej palecie.
    fragment float4 pixelOceanFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float pixel = 6.0;
        float2 position = floor(in.position.xy / pixel) * pixel;
        float2 uv = float2(position.x / max(u.size.x, 1.0), 1.0 - position.y / max(u.size.y, 1.0));
        float aspect = u.size.x / max(u.size.y, 1.0);
        float t = u.time;
        float horizon = 0.42;
        float3 light = u.primary.rgb, deep = u.secondary.rgb;
        float3 col;

        if (uv.y > horizon) {
            // Niebo w pasach.
            float h = (uv.y - horizon) / (1.0 - horizon);
            float band = floor(h * 6.0) / 6.0;
            col = mix(deep * 0.55, float3(0.02, 0.01, 0.06), band);
            // Księżyc.
            float2 moon = float2(0.72 * aspect, 0.74);
            float md = length(float2(uv.x * aspect, uv.y) - moon);
            col = md < 0.07 ? mix(light, float3(1.0), 0.5) : col;
            col += light * 0.15 * step(md, 0.11) * step(0.07, md);
            // Gwiazdy na siatce pikseli.
            float s = hash21(position / pixel);
            col += step(0.985 - u.density * 0.01, s) * float3(0.8) * (0.6 + 0.4 * sin(t * 2.0 + s * 50.0)) * step(0.15, h);
        } else {
            // Morze: kilka pasm fal przesuwających się w poziomie.
            float depth = (horizon - uv.y) / horizon;
            float wave = sin(uv.x * aspect * 18.0 + t * 0.8 + floor(depth * 10.0) * 1.7) * 0.5 + 0.5;
            float level = floor((depth * 4.0 + wave * 0.6)) / 4.0;
            col = mix(deep * 0.9, deep * 0.25, clamp(level, 0.0, 1.0));
            // Grzbiety fal.
            float crest = step(0.92, wave) * step(fract(depth * 10.0), 0.18);
            col = mix(col, light * 0.8, crest * (1.0 - depth));
            // Odbicie księżyca: migoczące piksele pod nim.
            float reflectionX = abs(uv.x * aspect - 0.72 * aspect);
            float shimmer = step(0.55, hash21(position / pixel + floor(t * 3.0)));
            col += mix(light, float3(1.0), 0.4) * shimmer * step(reflectionX, 0.05 + depth * 0.08) * (1.0 - depth * 0.7) * 0.8;
        }
        // Ograniczona paleta (posteryzacja).
        col = floor(col * 10.0 + 0.5) / 10.0;
        return float4(col, 1.0);
    }

    // MARK: Galaktyka — spiralne ramiona obracające się wokół jasnego jądra.
    fragment float4 galaxyFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 p = (position - u.size * 0.5) / max(u.size.y, 1.0);
        // Lekko pochylona tarcza.
        float tilt = 0.55;
        float c = cos(0.4), s0 = sin(0.4);
        float2 q = float2(c * p.x - s0 * p.y, s0 * p.x + c * p.y);
        q.y /= tilt;
        float r = length(q);
        float angle = atan2(q.y, q.x);
        float t = u.time * 0.05;

        float arms = 2.0;
        float spiral = cos(arms * (angle - log(max(r, 0.001)) * 2.6 + t));
        float armMask = pow(0.5 + 0.5 * spiral, 3.0);
        float dust = fbm(float2(angle * 2.0 + t, r * 9.0) + q * 4.0);
        float density = exp(-r * 3.2) * (0.25 + armMask * (0.6 + dust));
        float3 col = mix(u.secondary.rgb, u.primary.rgb, armMask * 0.7 + dust * 0.3) * density * (1.6 + u.density);
        // Ciemne pasma pyłu.
        col *= 0.7 + 0.3 * smoothstep(0.3, 0.6, dust);
        // Jądro.
        col += mix(u.primary.rgb, float3(1.0, 0.95, 0.85), 0.6) * exp(-r * 22.0) * 1.3;
        // Gwiazdy w ramionach i w tle.
        float cellSize = 6.0;
        float2 cell = floor(position / cellSize);
        float h = hash21(cell);
        float2 jitter = float2(hash21(cell + 5.0), hash21(cell + 19.0));
        float dist = length(position - (cell + 0.2 + 0.6 * jitter) * cellSize);
        float star = smoothstep(1.0, 0.0, dist) * (0.6 + 0.4 * sin(u.time * 1.3 + h * 90.0));
        col += star * step(0.985 - armMask * 0.05 * (1.0 + u.density), h) * float3(0.95);
        return float4(col, 1.0);
    }

    // MARK: Synthwave — słońce w paski, góry i siatka nad horyzontem.
    fragment float4 synthwaveFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 position = in.position.xy;
        float2 uv = float2(position.x / max(u.size.x, 1.0), 1.0 - position.y / max(u.size.y, 1.0));
        float aspect = u.size.x / max(u.size.y, 1.0);
        float horizon = 0.38;
        float t = u.time;
        float3 light = u.primary.rgb, deep = u.secondary.rgb;
        float3 col;

        if (uv.y > horizon) {
            float h = (uv.y - horizon) / (1.0 - horizon);
            col = mix(deep * 0.45, float3(0.01, 0.0, 0.03), pow(h, 0.6));
            // Słońce z wyciętymi paskami w dolnej połowie.
            float2 sp = float2((uv.x - 0.5) * aspect, uv.y - (horizon + 0.2));
            float sd = length(sp);
            float sunGrad = clamp((sp.y + 0.2) / 0.4, 0.0, 1.0);
            float3 sun = mix(deep * 1.2 + float3(0.15, 0.0, 0.1), mix(light, float3(1.0, 0.9, 0.6), 0.45), sunGrad);
            float stripes = sp.y < 0.02 ? step(0.35 + (0.02 - sp.y) * 2.5, fract(sp.y * 22.0 - t * 0.3)) : 1.0;
            col = mix(col, sun, (1.0 - smoothstep(0.195, 0.2, sd)) * stripes);
            col += light * 0.25 * exp(-max(sd - 0.2, 0.0) * 10.0) * smoothstep(0.195, 0.21, sd);
            // Góry (sylwetka).
            float m = 0.05 + 0.06 * fbm(float2(uv.x * 6.0, 1.0)) + 0.03 * abs(sin(uv.x * 9.0));
            if (uv.y - horizon < m) { col = mix(float3(0.02, 0.0, 0.05), deep * 0.3, (uv.y - horizon) / m); }
            // Gwiazdy.
            float s = hash21(floor(position / 3.0));
            col += step(0.996 - u.density * 0.002, s) * float3(0.8) * step(0.35, h) * step(0.21, sd);
        } else {
            // Podłoga z perspektywiczną siatką przesuwającą się do widza.
            float depth = (horizon - uv.y) + 0.0001;
            float z = 0.18 / depth;
            float x = (uv.x - 0.5) * aspect * z;
            float lineX = abs(fract(x * 1.5) - 0.5);
            float lineZ = abs(fract(z * 0.6 + t * 0.5) - 0.5);
            float width = 0.03 * z * 0.5 + 0.01;
            float grid = smoothstep(width, 0.0, lineX) + smoothstep(width * 1.2, 0.0, lineZ);
            float fade = smoothstep(0.0, 0.25, depth);
            float nearHorizon = smoothstep(0.0, 0.06, depth);
            col = float3(0.01, 0.0, 0.03) + deep * 0.08;
            col += mix(light, deep, 0.3) * clamp(grid, 0.0, 1.0) * (0.35 + 0.65 * fade) * nearHorizon * (0.8 + u.density * 0.4);
            // Poświata przy horyzoncie.
            col += light * 0.35 * exp(-depth * 18.0);
        }
        return float4(col, 1.0);
    }
    """
}
