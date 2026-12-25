// Shadows of players and mobs come from an ordinary shadow map that holds nothing else, not from rays.
// Needs common.glsl.
uniform sampler2D shadowtex0;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

// 1 = lit. pos: from the camera
float mobShadow(vec3 pos, vec3 n) {
    vec4 c = shadowProjection * (shadowModelView * vec4(pos + n * 0.06, 1.0));
    c.xy = shadowWarp(c.xy);
    if (any(greaterThan(abs(c.xyz), vec3(0.99)))) return 1.0;
    vec2 p = (c.xy * 0.5 + 0.5) * float(shadowMapResolution) - 0.5;
    ivec2 base = ivec2(floor(p));
    vec2 f = p - vec2(base);
    float z = c.z * 0.5 + 0.4998, sum = 0.0, total = 0.0;
    for (int y = -2; y <= 3; y++) {
        for (int x = -2; x <= 3; x++) {
            vec2 w = clamp(3.0 - abs(vec2(x, y) - f), 0.0, 1.0);
            sum += texelFetch(shadowtex0, base + ivec2(x, y), 0).r < z ? 0.0 : w.x * w.y;
            total += w.x * w.y;
        }
    }
    return sum / total;
}
