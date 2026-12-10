// Tunel — lot przez świecący tunel z pierścieni.
fragment float4 lumenFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 p = (in.position.xy - u.size * 0.5) / max(u.size.y, 1.0);
    float r = max(length(p), 0.001);
    float a = atan2(p.y, p.x);
    float z = 0.35 / r + u.time * 0.6;
    float rings = smoothstep(0.85, 1.0, 0.5 + 0.5 * sin(z * 6.2832));
    float stripes = 0.5 + 0.5 * sin(a * 8.0 + z * 0.7);
    float3 col = mix(u.secondary.rgb, u.primary.rgb, stripes) * (0.15 + rings * 0.9);
    col *= smoothstep(0.0, 0.35, r);                   // ciemny środek w oddali
    col += u.primary.rgb * exp(-r * 18.0) * 0.6;       // światło na końcu tunelu
    return float4(col * (0.7 + u.density * 0.5), 1.0);
}
