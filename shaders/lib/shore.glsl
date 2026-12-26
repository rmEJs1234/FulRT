// Small waves rolling onto the shore. Needs common.glsl, sky.glsl and faceTex.
const float SURF = 1.9; // how far out they start
// xy the way to the nearest full block beside the water, z how far, w 0 in ditches and small ponds. pos relative to the camera
vec4 shoreNear(vec3 pos) {
    vec3 v = toVoxel(pos);
    ivec3 c = ivec3(floor(v - vec3(0.0, 0.15, 0.0)));
    if (any(lessThan(c, ivec3(2))) || any(greaterThan(c, VOL - 3))) return vec4(0.0, 0.0, 9.0, 0.0);
    float best = 9.0, land = 0.0;
    vec2 to = vec2(0.0);
    for (int i = 0; i < 25; i++) {
        ivec2 o = ivec2(i % 5, i / 5) - 2;
        if ((texelFetch(faceTex, c + ivec3(o.x, 0, o.y), 0).r & 63u) == 0u) continue;
        vec2 b = vec2(c.xz + o), d = clamp(v.xz, b, b + 1.0) - v.xz;
        float l = length(d);
        if (l < best) { best = l; to = d / max(l, 1e-3); }
        land += 1.0;
    }
    return vec4(to, best, smoothstep(20.0, 14.0, land) * smoothstep(96.0, 50.0, length(pos)));
}
// How far the current wave is through its life. Not the same all along the coast
float surfTime(vec2 w) { return fract(frameTimeCounter * 0.15 + noise2(w * 0.055) * 3.0); }
float surfFront(float time) { return SURF * (1.0 - time * 1.35); }
// What the swell adds to the slope of the surface
vec2 surfSlope(vec2 w, vec4 shore) {
    float time = surfTime(w), x = (shore.z - surfFront(time)) / 0.40;
    return shore.xy * x * exp(-x * x) * 0.38 * smoothstep(0.0, 0.3, time) * shore.w;
}
// Bubbles of many sizes: 1 on the walls between them, falling to 0 inside
float bubbles(vec2 p) {
    ivec2 i = ivec2(floor(p));
    float a = 9.0, b = 9.0;
    for (int k = 0; k < 9; k++) {
        ivec2 c = i + ivec2(k % 3, k / 3) - 1;
        float h = hashCell(ivec3(c, 3)), l = length(vec2(c) + vec2(h, fract(h * 97.0)) - p) - 0.25 * fract(h * 7.0);
        if (l < a) { b = a; a = l; }
        else b = min(b, l);
    }
    return 1.0 - min((b - a) * 2.0, 1.0);
}
// 0-1, w in world blocks
float foam(vec2 w, vec4 shore) {
    if (shore.w <= 0.0 || shore.z > SURF + 1.0) return 0.0;
    float time = surfTime(w), front = surfFront(time), d = shore.z + (noise2(w * 1.4) - 0.5) * 0.5, grown = smoothstep(0.0, 0.35, time), t = frameTimeCounter;
    float crest = smoothstep(0.30, 0.0, abs(d - front)) * grown;
    float trail = smoothstep(front, front + 0.15, d) * smoothstep(front + 1.3, front, d) * grown;
    float edge = smoothstep(0.45 + 0.35 * smoothstep(0.55, 0.80, time) * smoothstep(1.0, 0.80, time), 0.0, d);
    float much = max(max(crest * 0.95, trail * 0.55), edge * 0.8);
    if (much < 0.02) return 0.0;
    // thick foam is closed, thinner foam has round holes in it, the last of it is only flecks
    vec2 q = w + (vec2(noise2(w * 2.1 + t * 0.09), noise2(w * 2.1 + 40.0 - t * 0.08)) - 0.5) * 0.5;
    float cover = 0.45 * bubbles(q * 5.0) + 0.25 * bubbles(q * 11.0 + 11.0) + 0.30 * noise2(q * 4.0) + 0.25 * (noise2(w * 1.3 - t * 0.05) - 0.5);
    return smoothstep(1.0 - much, 1.35 - much, cover + 0.12) * min(much * 1.6, 1.0) * shore.w;
}
