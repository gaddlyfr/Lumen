// Plazma — klasyczny efekt demosceny w kolorach palety.
fragment float4 lumenFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 uv = in.position.xy / max(u.size.y, 1.0);
    float t = u.time * 0.35;
    float v = sin(uv.x * 6.0 + t);
    v += sin((uv.y * 5.0 + t) * 0.8);
    v += sin((uv.x * 4.0 + uv.y * 6.0 + t) * 0.7);
    float2 c = uv + float2(0.5 * sin(t * 0.33), 0.5 * cos(t * 0.5));
    v += sin(length(c) * 9.0 + t);
    float k = 0.5 + 0.5 * sin(v * 1.6);
    float3 col = mix(u.secondary.rgb * 0.25, u.primary.rgb, k * k);
    return float4(col * (0.55 + u.density * 0.6), 1.0);
}
