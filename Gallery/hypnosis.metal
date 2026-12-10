// Hipnoza — powoli obracająca się spirala z miękką poświatą.
fragment float4 lumenFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 p = (in.position.xy - u.size * 0.5) / max(u.size.y, 1.0);
    float r = length(p);
    float a = atan2(p.y, p.x);
    float spiral = sin(a * 3.0 + log(max(r, 0.001)) * 9.0 - u.time * 0.8);
    float band = smoothstep(-0.2, 0.9, spiral);
    float3 col = mix(u.secondary.rgb * 0.2, u.primary.rgb, band) * exp(-r * 1.6);
    col += u.primary.rgb * 0.25 * exp(-r * 9.0);
    col *= 0.6 + 0.4 * fbm(p * 4.0 + u.time * 0.05);
    return float4(col * (0.7 + u.density * 0.5), 1.0);
}
