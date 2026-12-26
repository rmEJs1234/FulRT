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
// How wet waves keep the ground at sea level. grain = the pixel of the texture, in the world
// shortcut: water is not in the block volume, any open hole at sea level counts as the sea
float shoreWet(vec3 grain, vec3 n) {
    float up = grain.y - 62.9;
    if (up < -0.05 || up > 0.9) return 0.0;
    vec3 pos = vec3(grain.x, 62.5, grain.z) + 0.03 - cameraPosition, v = toVoxel(pos + n * 0.1);
    ivec3 c = ivec3(floor(v));
    if (any(lessThan(c, ivec3(2))) || any(greaterThan(c, VOL - 3))) return 0.0;
    float best = 9.0;
    for (int i = 0; i < 25; i++) {
        ivec2 o = ivec2(i % 5, i / 5) - 2;
        if ((texelFetch(faceTex, c + ivec3(o.x, 0, o.y), 0).r & 63u) != 0u) continue;
        vec2 b = vec2(c.xz + o);
        best = min(best, length(clamp(v.xz, b, b + 1.0) - v.xz));
    }
    best += max(up, 0.0) * 1.8; // running uphill is harder
    if (best > 2.0) return 0.0;
    float since = fract(surfTime(grain.xz) + 0.26); // a wave arrives at 0
    float reach = 0.25 + 0.55 * noise2(grain.xz * 0.9) + 0.70 * smoothstep(0.0, 0.14, since) * smoothstep(1.0, 0.20, since);
    return smoothstep(reach + 0.15, reach - 0.25, best) * smoothstep(96.0, 50.0, length(pos));
}
