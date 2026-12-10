// Świetliki — miękkie punkty światła krążące nad ciemną łąką.
fragment float4 lumenFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 uv = in.position.xy / max(u.size.y, 1.0);
    float aspect = u.size.x / max(u.size.y, 1.0);
    float3 col = mix(float3(0.0), u.secondary.rgb * 0.18, uv.y);
    int count = 20 + int(u.density * 40.0);
    for (int i = 0; i < 60; i++) {
        if (i >= count) { break; }
        float fi = float(i);
        float2 base = float2(hash21(float2(fi, 1.0)) * aspect, hash21(float2(fi, 2.0)));
        float2 drift = float2(sin(u.time * (0.2 + hash21(float2(fi, 3.0)) * 0.3) + fi),
                              cos(u.time * (0.15 + hash21(float2(fi, 4.0)) * 0.25) + fi * 1.7)) * 0.06;
        float d = length(uv - base - drift);
        float blink = 0.5 + 0.5 * sin(u.time * (1.0 + hash21(float2(fi, 5.0)) * 2.0) + fi * 3.0);
        col += mix(u.primary.rgb, float3(1.0, 1.0, 0.8), 0.3) * exp(-d * 140.0) * blink * 1.4;
        col += u.primary.rgb * exp(-d * 25.0) * blink * 0.06;
    }
    // Sylwetka trawy na dole.
    float grass = 0.06 + 0.03 * fbm(float2(uv.x * 30.0, 0.0));
    col = uv.y > 1.0 - grass ? float3(0.0) : col;
    return float4(col, 1.0);
}
