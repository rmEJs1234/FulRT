// Ice and snow, drawn in the pixels of the game's textures but in the world, so that no block repeats another. Needs common.glsl and sky.glsl.
bool isIce(int id) { return id == 4 || id == 6 || id == 38 || id == 39; }

// How far it is to the next crack, in blocks: the borders between random cells
float crackAway(vec2 p, float size) {
    p /= size;
    vec2 cell = floor(p), f = p - cell, best = vec2(0.0), a = vec2(9.0);
    float least = 9.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        vec2 o = vec2(x, y), d = o + vec2(hashCell(ivec3(cell + o, 301)), hashCell(ivec3(cell + o, 302))) - f;
        if (dot(d, d) < least) { least = dot(d, d); a = d; best = o; }
    }
    float away = 9.0;
    for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
        vec2 o = best + vec2(x, y), d = o + vec2(hashCell(ivec3(cell + o, 301)), hashCell(ivec3(cell + o, 302))) - f;
        if (dot(d - a, d - a) > 1e-4) away = min(away, dot(0.5 * (a + d), normalize(d - a)));
    }
    return away * size;
}

struct Frozen { vec3 albedo; float cover, rough; }; // cover: how much it hides of what is behind it
// grain: the pixel in the world, bump: how bright it is in the texture compared to all of it
Frozen frozen(int id, vec3 grain, vec3 n, float bump, float dist) {
    vec2 q = abs(n.y) > 0.5 ? grain.xz : vec2(grain.x + grain.z, grain.y);
    q += 1.0 / 32.0;
    float speck = hashCell(ivec3(floor(q * 16.0 + 0.01), 310)), near = smoothstep(56.0, 24.0, dist);
    float cloud = noise2(q * 0.45 + 3.0) * 0.55 + noise2(q * 1.3 + 17.0) * 0.30 + noise2(q * 3.7 + 5.0) * 0.15;
    vec2 bent = q + (vec2(noise2(q * 1.1 + 9.0), noise2(q * 1.1 + 71.0)) - 0.5) * 0.6 + (vec2(noise2(q * 3.1 + 13.0), noise2(q * 3.1 + 47.0)) - 0.5) * 0.18; // no crack is straight
    near *= mix(0.25, 1.0, smoothstep(0.32, 0.50, noise2(q * 0.37 + 23.0))); // some run on, some end
    if (id == 4 || id == 6) { // a frozen lake: clear and dark where it froze slowly, white where frost sits on it
        bool thin = id == 6; // what frost walkers leave is young and breaks into shards
        float broken = near * (1.0 - smoothstep(0.022, 0.060, crackAway(bent, thin ? 0.55 : 2.3)));
        float hair = near * (1.0 - smoothstep(0.018, 0.040, crackAway(bent + 31.0, thin ? 0.30 : 0.80))) * smoothstep(0.46, 0.62, noise2(q * 0.8 + 50.0)); // finer ones, here and there
        float bubbles = near * step(0.93, speck) * smoothstep(0.52, 0.70, noise2(q * 1.7 + 90.0));
        float frost = smoothstep(0.44, 0.72, cloud + (speck - 0.5) * 0.10) * (thin ? 1.0 : 0.85), white = max(max(broken * 0.85, hair * 0.45), bubbles * 0.7);
        vec3 c = mix(vec3(0.085, 0.215, 0.275), vec3(0.50, 0.64, 0.72), frost);
        return Frozen(mix(c, vec3(0.74, 0.84, 0.89), white) * bump, max(mix(thin ? 0.42 : 0.50, 0.80, frost), white * 0.92), mix(0.04, 0.42, max(frost, white)));
    }
    float band = noise2(vec2(q.x * 0.10, q.y * 1.9) + 40.0) * 0.6 + noise2(vec2(q.x * 0.25, q.y * 5.5) + 60.0) * 0.4; // years of snow, one upon the other
    if (abs(n.y) > 0.5) band = cloud;
    if (id == 38) { // old snow pressed into ice: milky, full of air
        float broken = near * (1.0 - smoothstep(0.020, 0.055, crackAway(bent, 1.5))), air = near * step(0.86, speck);
        vec3 c = mix(vec3(0.27, 0.47, 0.58), vec3(0.62, 0.74, 0.81), smoothstep(0.28, 0.72, band * 0.6 + cloud * 0.4 + (speck - 0.5) * 0.12));
        c = mix(c, vec3(0.22, 0.46, 0.60), broken * 0.55); // light gets lost in there
        return Frozen(mix(c, vec3(0.86, 0.91, 0.93), air * 0.5) * bump, 1.0, mix(0.34, 0.50, cloud));
    }
    // The oldest: all the air is gone, only the deep blue is left, and it is polished like glass
    float broken = near * (1.0 - smoothstep(0.018, 0.050, crackAway(bent, 2.8))), deep = smoothstep(0.30, 0.70, cloud + (speck - 0.5) * 0.06);
    vec3 c = mix(vec3(0.012, 0.085, 0.155), vec3(0.060, 0.270, 0.360), deep);
    return Frozen(mix(c, vec3(0.42, 0.66, 0.76), broken * 0.7) * bump, 1.0, mix(0.07, 0.18, deep));
}

// Snow marks itself with a smoothness that nothing else without a shine has
const float SNOW_MARK = 0.8;
bool isSnow(vec4 material) { return material.g == 0.0 && material.b == 0.0 && abs(material.a - SNOW_MARK) < 0.003; }
// A few of its crystals throw the sun right into the eye. They only change when the eye moves
float snowGlint(vec3 pos, vec3 n) {
    float dist = length(pos);
    if (dist > 18.0) return 0.0;
    ivec3 c = ivec3(floor((pos + cameraPosition - n * 0.01) * 32.0));
    if (hashCell(c + 7) > 0.055) return 0.0;
    vec3 face = normalize(n + 1.5 * (vec3(hashCell(c), hashCell(c + 1000), hashCell(c + 2000)) - 0.5));
    return smoothstep(0.970, 0.995, dot(face, normalize(lightDir() - pos / dist))) * smoothstep(18.0, 7.0, dist);
}
