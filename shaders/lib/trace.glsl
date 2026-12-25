uniform usampler3D voxelTex;
layout(std430, binding = 1) readonly buffer LightGrid { uint grid[]; };

struct Hit { bool hit; vec3 pos; vec3 normal; ivec3 cell; uint data; };

// Voxel DDA. The starting cell is skipped so slabs, plants and snow don't shadow themselves.
// `stopCell` ends the ray early without a hit (used for shadow rays towards a light).
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell) {
    Hit h = Hit(false, o, vec3(0.0), ivec3(-1), 0u);
    ivec3 cell = ivec3(floor(o));
    ivec3 stepDir = ivec3(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1, d.z < 0.0 ? -1 : 1);
    vec3 inv = 1.0 / max(abs(d), vec3(1e-6));
    vec3 side = mix(o - vec3(cell), vec3(cell) + 1.0 - o, greaterThan(stepDir, ivec3(0))) * inv;
    if (cell == stopCell) return h;
    for (int i = 0; i < 384; i++) {
        float t;
        vec3 n = vec3(0.0);
        if (side.x < side.y && side.x < side.z) {
            t = side.x; side.x += inv.x; cell.x += stepDir.x; n.x = -float(stepDir.x);
        } else if (side.y < side.z) {
            t = side.y; side.y += inv.y; cell.y += stepDir.y; n.y = -float(stepDir.y);
        } else {
            t = side.z; side.z += inv.z; cell.z += stepDir.z; n.z = -float(stepDir.z);
        }
        if (t > tMax || cell == stopCell) return h;
        if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) return h;
        uint v = texelFetch(voxelTex, cell, 0).r;
        if ((v >> 31) != 0u) return Hit(true, o + d * t + n * 0.002, n, cell, v);
    }
    return h;
}

vec3 randomSphere() {
    float z = rand() * 2.0 - 1.0;
    float a = rand() * 6.2831853;
    return vec3(sqrt(max(1.0 - z * z, 0.0)) * vec2(cos(a), sin(a)), z);
}
vec3 cosineDir(vec3 n) { return normalize(n * 1.001 + randomSphere()); }

float lightWeight(uint l, vec3 p, vec3 n, out ivec3 cell) {
    cell = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
    float level = float(l >> 23) / 15.0;
    vec3 d = vec3(cell) + 0.5 - p;
    float d2 = dot(d, d);
    float window = max(1.0 - d2 / (LIGHT_RANGE * LIGHT_RANGE), 0.0);
    return max(dot(n, d) / sqrt(d2 + 1e-4), 0.0) * level * level * window * window * LIGHT_STRENGTH / (d2 + 0.6);
}

int gridBase(vec3 p) {
    ivec3 g = ivec3(floor(p)) >> 4;
    if (any(lessThan(g, ivec3(0))) || any(greaterThanEqual(g, GRID))) return -1;
    return (g.x + GRID.x * (g.y + GRID.y * g.z)) * 64;
}

// Resampled importance sampling over nearby light blocks, then one shadow ray to the winner
vec3 sampleLights(vec3 p, vec3 n) {
    int base = gridBase(p);
    if (base < 0) return vec3(0.0);
    uint count = min(grid[base], 63u);
    if (count == 0u) return vec3(0.0);
    uint tries = min(count, 16u);
    float sum = 0.0;
    ivec3 chosen = ivec3(-1);
    for (uint i = 0u; i < tries; i++) {
        uint k = count <= 16u ? i : min(uint(rand() * float(count)), count - 1u);
        ivec3 cell;
        float w = lightWeight(grid[base + 1 + int(k)], p, n, cell);
        sum += w;
        if (w > 0.0 && rand() * sum <= w) chosen = cell;
    }
    if (chosen.x < 0) return vec3(0.0);
    vec3 d = vec3(chosen) + 0.5 + (vec3(rand(), rand(), rand()) - 0.5) * 0.5 - p;
    float len = length(d);
    if (trace(p, d / len, len, chosen).hit) return vec3(0.0);
    return voxelColor(texelFetch(voxelTex, chosen, 0).r) * sum * float(count) / float(tries);
}

vec3 emittedLight(uint v) {
    float level = float((v >> 24) & 15u) / 15.0;
    return voxelColor(v) * level * level * LIGHT_STRENGTH;
}
bool isLava(uint v) { return ((v >> 29) & 1u) != 0u; }

vec3 sampleSun(vec3 p, vec3 n) {
    vec3 radiance = lightRadiance();
    vec3 l = normalize(lightDir() + randomSphere() * 0.02);
    float ndl = dot(n, l);
    if (ndl <= 0.0 || radiance.x <= 0.0) return vec3(0.0);
    return trace(p, l, 1e9, ivec3(-1)).hit ? vec3(0.0) : radiance * ndl;
}
