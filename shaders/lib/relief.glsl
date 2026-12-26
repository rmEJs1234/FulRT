// Real depth in block textures: every texel is a small column, the darker than its tile the lower. The view ray walks from
// column to column until it meets one, so near blocks have ledges and grooves that hide each other and throw shadows.
const float RELIEF_DEPTH = 0.055; // of a block
struct Relief { ivec2 texel; vec3 wall; float low; float lit; }; // wall = side of a column that was hit, 0 for its top. low = how deep, 0-1

float sunk(ivec2 cell, ivec2 lo, ivec2 size, float mean) {
    ivec2 c = lo + ivec2(mod(vec2(cell - lo), vec2(size))); // past its edge a tile goes on with itself
    return clamp((mean * 0.95 - lum(toLinear(texelFetch(gtexture, c, 0).rgb))) / max(mean, 0.02) * 1.5, 0.0, 1.0);
}
// pu, pv: how the position moves with the texture coordinates. fade: 1 near, 0 where the relief is too small to see
Relief relief(vec2 uv, vec2 mid, vec2 halfTile, vec3 pu, vec3 pv, vec3 n, vec3 v, vec3 l, float fade) {
    vec2 atlas = vec2(textureSize(gtexture, 0));
    ivec2 lo = ivec2(round((mid - halfTile) * atlas)), size = max(ivec2(round(halfTile * 2.0 * atlas)), ivec2(1));
    vec2 p = uv * atlas;
    ivec2 cell = ivec2(floor(p));
    Relief r = Relief(cell, vec3(0.0), 0.0, 1.0);
    float mean = lum(toLinear(textureLod(gtexture, mid, 4.0).rgb)), deep = RELIEF_DEPTH * fade, down = -dot(v, n), z = 0.0;
    vec3 gu = pu / dot(pu, pu) * atlas.x, gv = pv / dot(pv, pv) * atlas.y; // texels per block along each axis
    vec2 d = vec2(dot(v, gu), dot(v, gv)) / max(down, 0.12) * deep, inv = 1.0 / max(abs(d), vec2(1e-6)); // per 1 of depth
    ivec2 stepDir = ivec2(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1);
    vec2 next = (vec2(cell + max(stepDir, 0)) - p) * vec2(stepDir) * inv;
    int axis = -1;
    for (int i = 0; i < 12; i++) {
        float low = sunk(cell, lo, size, mean), leave = min(next.x, next.y);
        if (z >= low && axis >= 0) { r.wall = -float(stepDir[axis]) * normalize(axis == 0 ? pu : pv); break; }
        if (leave >= low) { z = low; break; }
        z = leave;
        axis = next.x < next.y ? 0 : 1;
        cell[axis] += stepDir[axis];
        next[axis] += inv[axis];
    }
    r.low = z;
    r.texel = lo + ivec2(mod(vec2(cell - lo), vec2(size)));
    float up = dot(l, n);
    if (z > 0.02 && up > 0.05) { // out again towards the sun
        p += d * z;
        if (axis >= 0 && r.wall != vec3(0.0)) p[axis] -= float(stepDir[axis]) * 0.02;
        cell = ivec2(floor(p));
        d = vec2(dot(l, gu), dot(l, gv)) / max(up, 0.12) * deep;
        inv = 1.0 / max(abs(d), vec2(1e-6));
        stepDir = ivec2(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1);
        next = (vec2(cell + max(stepDir, 0)) - p) * vec2(stepDir) * inv;
        for (int i = 0; i < 6; i++) {
            float leave = min(next.x, next.y);
            if (leave >= z) break;
            axis = next.x < next.y ? 0 : 1;
            cell[axis] += stepDir[axis];
            next[axis] += inv[axis];
            if (z - leave > sunk(cell, lo, size, mean) + 0.02) { r.lit = 0.0; break; }
        }
    }
    return r;
}
