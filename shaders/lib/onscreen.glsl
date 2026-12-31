// Light and mirrors without ray tracing: from the lamps close by, the light levels of the game and what the picture shows.
// Needs depthtex0, depthtex1 and colortex0 to 2
// How far p lies behind what is drawn there, q = that pixel. -1e9: outside of the picture, or only sky there
float behind(sampler2D depths, vec3 p, out ivec2 q) {
    vec4 view = gbufferModelView * vec4(p, 1.0), clip = gbufferProjection * view;
    vec2 at = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
    q = ivec2(at * vec2(viewWidth, viewHeight));
    if (clip.w <= 0.0 || any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, vec2(1.0)))) return -1e9;
    float depth = texelFetch(depths, q, 0).r;
    return depth >= 1.0 || depth < 0.56 ? -1e9 : length(view.xyz) - length(viewFromDepth(uvOf(q), depth));
}
// All lamps around at once. Which of them are behind walls the game's light level tells: less arrives than their distance allows.
// fill = what comes back from the surroundings
vec3 lampsAround(vec3 pos, vec3 n, float level, bool shadows, out vec3 fill) {
    vec3 p = toVoxel(pos) + n * 0.02, sum = vec3(0.0), tone = vec3(1e-4);
    fill = vec3(0.0);
    int base = gridBase(p);
    vec3 a = abs(pos) / vec3(VOL / 2);
    float edge = base < 0 ? 1.0 : smoothstep(0.85, 0.97, max(a.x, max(a.y, a.z))), total = 0.0, all_ = 1e-4, front = 0.0; // the list of lamps ends there, see lib/light.glsl
    vec3 past = vec3(1.0, 0.65, 0.35) * pow(level, 4.0) * 1.5;
    if (edge >= 1.0) return past;
    uint count = grid[base] & 255u, tries = min(count, 64u), picked = 0u; // of more lamps some by chance, always the first ones would jump: their order changes every frame
    ivec3 chosen = ivec3(-1);
    for (uint i = 0u; i < tries; i++) {
        uint k = count == tries ? i : min(uint((float(i) + rand()) * float(count) / float(tries)), count - 1u);
        ivec3 cell;
        uint l = grid[base + 1 + int(k)], word;
        float w = lightWeight(l, p, n, cell), open = 1.0;
        word = lampWord(cell);
        vec3 off = lightPlace(cell, word) - p;
        if (word < BURNING) open = smoothstep(-4.5, -1.5, level * 15.0 - lightLevel(l) + abs(off.x) + abs(off.y) + abs(off.z));
        vec3 c = lampColor(word) * open;
        float much = word >= BURNING && (word & AFLAME) == 0u ? 0.0 : lightLevel(l) * open / (dot(off, off) + 4.0);
        tone += lampColor(word) * much;
        all_ += much;
        if (dot(off, n) > -0.5) front += much;
        sum += c * w;
        w *= open;
        total += w;
        if (w > 0.0 && rand() * total <= w) { chosen = cell; picked = l; }
    }
    float share = float(grid[base] >> 8) / 256.0;
    sum *= float(count) / float(max(tries, 1u));
    total *= float(count) / float(max(tries, 1u));
    fill = tone / max(tone.r, max(tone.g, tone.b)) * pow(level, 2.5) * 0.20 * (0.04 + 0.96 * front / all_) * share * LIGHT_STRENGTH * (1.0 - edge);
    if (shadows && chosen.x >= 0) { // one of them, by chance and mostly the strongest, looks whether something in the picture stands before it
        uint word = lampWord(chosen);
        vec3 d = towardsLamp(chosen, picked, word, p, n);
        float len = length(d), reach = min(len - 0.7, 8.0);
        for (int i = 0; i < 16 && reach > 0.1; i++) {
            ivec2 q;
            float t = reach * (float(i) + rand()) / 16.0, gap = behind(depthtex0, pos + n * 0.03 + d / len * t, q);
            if (gap > 0.03 + 0.01 * length(pos) && gap < 1.1) { sum = max(sum - lampColor(word) * total, vec3(0.0)); break; }
        }
    }
    return mix(capped(sum * share, 12.0), past, edge);
}
// The seas of the Nether light up everything that looks down on them: is there lava that way, and nothing in the few places before it that one frame looks at
vec3 lavaSea(vec3 pos, vec3 dir) {
    float t = (31.5 - pos.y - cameraPosition.y) / min(dir.y, -1e-3);
    vec3 o = toVoxel(pos), p = o + dir * t;
    if (hasSkylight || t < 0.5 || any(lessThan(p, vec3(0.0))) || any(greaterThanEqual(p, vec3(VOL)))) return vec3(0.0);
    uint word = lampWord(ivec3(floor(p)));
    if (!isLava(word)) return vec3(0.0);
    for (int i = 0; i < 4; i++) if (lampWord(ivec3(floor(o + dir * mix(min(1.0, t * 0.3), t - 1.0, (float(i) + rand()) / 4.0)))) != 0u) return vec3(0.0);
    return emittedLight(word) * 0.4;
}
// Light from all around: one look a frame in a chance direction, over the blocks of the picture beside it. What stands there throws its own
// colour back, everything else is open sky as far as skylight reaches
vec3 around(vec3 pos, vec3 n, float sky, bool hand, out bool near) {
    vec3 dir = cosineDir(n), sun = lightRadiance(), l = lightDir(), on = pos + cameraPosition + n * 0.02;
    near = false;
    bool roof = on.y + 0.1 < float(landHeight(landAt(ivec2(floor(on.xz)))));
    if (!roof) sky = 1.0; // only water is above it, that takes its share later
    vec3 open = !hasSkylight ? skyRadiance(vec3(0.0, 1.0, 0.0)) + lavaSea(pos + n * 0.02, dir)
        : (skyFill(dir) * (dir.y < 0.0 ? 0.45 : 1.3) + sun * max(l.y, 0.0) * mix(vec3(0.10, 0.11, 0.04) * (1.0 - 0.5 * n.y), vec3(0.50, 0.34, 0.19), roof ? closedIn : 0.0)) * pow(sky, roof ? 2.0 - 0.8 * closedIn : 2.0); // the patches of sun in a room light up all of it
    float t = 0.06 * (0.7 + 0.6 * rand()) * (1.0 + 0.05 * length(pos));
    for (int i = 0; i < 14 && !hand; i++, t *= 1.5) {
        ivec2 q;
        float gap = behind(depthtex0, pos + n * 0.02 + dir * t, q);
        if (gap < 0.02 + 0.004 * length(pos) || gap > 0.25 + t * 0.7) continue;
        near = t < 1.5;
        vec3 m = decodeNormal(texelFetch(colortex1, q, 0).xy), there = (gbufferModelViewInverse * vec4(viewFromDepth(uvOf(q), texelFetch(depthtex0, q, 0).r), 1.0)).xyz;
        vec3 light = open * 0.55;
        if (hasSkylight && dot(m, l) > 0.0) light += sun * dot(m, l) * sunRay(there, m, texelFetch(colortex1, q, 0).w, false, false) * BOUNCE_LIGHT;
        return light * texelFetch(colortex0, q, 0).rgb;
    }
    return open;
}
