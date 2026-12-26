uniform usampler3D voxelTex;
uniform usampler3D faceTex;
uniform usampler3D headTex;
uniform usampler3D uvSideTex;
uniform usampler3D uvTopTex;
uniform usampler3D brickTex;
uniform sampler2D atlasTex;
layout(std430, binding = 1) readonly buffer LightGrid { uint grid[]; };
layout(std430, binding = 2) readonly buffer Triangles { uint tris[]; };
layout(std430, binding = 3) readonly buffer Nodes { uint nodes[]; };

struct Hit { bool hit; vec3 pos; vec3 normal; uint data; ivec2 texel; };

// Atlas texel under a point on a full block face
ivec2 cubeTexel(ivec3 cell, vec3 p, int axis) {
    vec3 l = clamp(p - vec3(cell), 0.0, 0.9999);
    uint tile = axis == 1 ? texelFetch(uvTopTex, cell, 0).r : texelFetch(uvSideTex, cell, 0).r;
    vec2 st = axis == 0 ? vec2(l.z, 0.9999 - l.y) : axis == 1 ? l.xz : vec2(l.x, 0.9999 - l.y);
    int px = 1 << int((tile >> 26) & 15u);
    return ivec2(tile & 8191u, (tile >> 13) & 8191u) * 2 - px / 2 + ivec2(st * float(px));
}

// Closest triangle of one voxel's list
bool hitTriangles(ivec3 cell, vec3 o, vec3 d, float tMax, bool skipEntities, inout Hit h) {
    bool found = false;
    uint node = texelFetch(headTex, cell, 0).r;
    for (int i = 0; i < 1024 && node != 0u; i++) {
        int t = int(nodes[(node - 1u) * 2u]) * 10;
        node = nodes[(node - 1u) * 2u + 1u];
        uint word = tris[t + 9];
        bool entity = (word >> 31) != 0u;
        if (entity && skipEntities) continue;
        vec2 h0 = unpackHalf2x16(tris[t + 3]), h1 = unpackHalf2x16(tris[t + 4]), h2 = unpackHalf2x16(tris[t + 5]);
        vec3 e1 = vec3(h0, h1.x), e2 = vec3(h1.y, h2);
        vec3 pv = cross(d, e2);
        float det = dot(e1, pv);
        if (abs(det) < 1e-9) continue;
        vec3 tv = o - vec3(uintBitsToFloat(tris[t]), uintBitsToFloat(tris[t + 1]), uintBitsToFloat(tris[t + 2]));
        float b1 = dot(tv, pv) / det;
        if (b1 < -1e-4 || b1 > 1.0001) continue;
        vec3 qv = cross(tv, e1);
        float b2 = dot(d, qv) / det;
        if (b2 < -1e-4 || b1 + b2 > 1.0001) continue;
        float dist = dot(e2, qv) / det;
        if (dist < 1e-4 || dist > tMax) continue;
        ivec2 texel = ivec2(-1);
        if (!entity) {
            vec2 uv = unpackUnorm2x16(tris[t + 6]) * (1.0 - b1 - b2) + unpackUnorm2x16(tris[t + 7]) * b1 + unpackUnorm2x16(tris[t + 8]) * b2;
            texel = ivec2(uv * vec2(textureSize(atlasTex, 0)));
            if (texelFetch(atlasTex, texel, 0).a < 0.1) continue;
        }
        tMax = dist;
        found = true;
        vec3 n = normalize(cross(e1, e2));
        if (dot(n, d) > 0.0) n = -n;
        h = Hit(true, o + d * dist + n * 0.002, n, word, texel);
    }
    return found;
}

// Voxel DDA: full faces are tested on entry, triangle lists inside each voxel.
// `stopCell` ends the ray early without a hit (used for shadow rays towards a light).
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) {
    Hit h = Hit(false, o, vec3(0.0), 0u, ivec2(-1));
    ivec3 cell = ivec3(floor(o));
    if (cell == stopCell || any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) return h;
    ivec3 stepDir = ivec3(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1, d.z < 0.0 ? -1 : 1);
    vec3 inv = vec3(stepDir) / max(abs(d), vec3(1e-6));
    ivec3 ahead = max(stepDir, ivec3(0));
    uint faces = texelFetch(faceTex, cell, 0).r;
    int top = d.y > 0.0 ? int(texelFetch(brickTex, ivec3(0, 16, 0), 0).r) : 99;
    ivec3 brick = ivec3(-1);
    bool air = false;
    for (int i = 0; i < 384; i++) {
        if (brick != cell >> 3) {
            brick = cell >> 3;
            if (brick.y >= top) return h;
            air = texelFetch(brickTex, brick, 0).r == 0u;
        }
        vec3 side = (vec3(air ? (brick + ahead) * 8 : cell + ahead) - o) * inv;
        float t = min(side.x, min(side.y, side.z));
        if ((faces & HAS_TRIS) != 0u && hitTriangles(cell, o, d, min(t + 0.001, tMax), skipEntities, h)) return h;
        if (t > tMax) return h;
        int axis = side.x < side.y && side.x < side.z ? 0 : side.y < side.z ? 1 : 2;
        if (air) {
            ivec3 next = clamp(ivec3(floor(o + d * t)), brick * 8, brick * 8 + 7);
            next[axis] = stepDir[axis] > 0 ? brick[axis] * 8 + 7 : brick[axis] * 8;
            // The light's own voxel is never in an air brick, so the jump cannot miss stopCell
            cell = next;
        }
        cell[axis] += stepDir[axis];
        if (cell == stopCell || cell[axis] < 0 || cell[axis] >= VOL[axis]) return h;
        faces = texelFetch(faceTex, cell, 0).r;
        int face = axis * 2 + (stepDir[axis] < 0 ? 1 : 0);
        if ((faces & (257u << face)) != 0u) {
            ivec2 texel = cubeTexel(cell, o + d * t, axis);
            if ((faces & (1u << face)) != 0u || texelFetch(atlasTex, texel, 0).a >= 0.1) {
                vec3 n = vec3(0.0);
                n[axis] = -float(stepDir[axis]);
                return Hit(true, o + d * t + n * 0.002, n, texelFetch(voxelTex, cell, 0).r, texel);
            }
        }
    }
    return h;
}

bool isLeafBlock(Hit h) { return h.texel.x >= 0 && (h.data >> 31) != 0u; }
vec3 hitAlbedo(Hit h) {
    if (h.texel.x < 0) return voxelColor(h.data);
    vec3 c = toLinear(texelFetch(atlasTex, h.texel, 0).rgb);
    return ((h.data >> 24) & 15u) != 0u ? c : c * voxelColor(h.data);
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
    float reach = lightReach(l), window = max(1.0 - d2 / (reach * reach), 0.0);
    return max(dot(n, d) / sqrt(d2 + 1e-4), 0.0) * level * level * window * window * LIGHT_STRENGTH / (d2 + 0.6);
}

int gridBase(vec3 p) {
    ivec3 g = ivec3(floor(p)) >> 4;
    if (any(lessThan(g, ivec3(0))) || any(greaterThanEqual(g, GRID))) return -1;
    return (g.x + GRID.x * (g.y + GRID.y * g.z)) * GRID_STRIDE;
}

// Resampled importance sampling over nearby light blocks, then one shadow ray to the winner
vec3 sampleLights(vec3 p, vec3 n, uint most) {
    int base = gridBase(p);
    if (base < 0) return vec3(0.0);
    uint count = grid[base] & 255u;
    if (count == 0u) return vec3(0.0);
    uint tries = min(count, most);
    float sum = 0.0;
    ivec3 chosen = ivec3(-1);
    for (uint i = 0u; i < tries; i++) {
        uint k = count <= most ? i : min(uint((float(i) + rand()) * float(count) / float(tries)), count - 1u);
        ivec3 cell;
        float w = lightWeight(grid[base + 1 + int(k)], p, n, cell);
        sum += w;
        if (w > 0.0 && rand() * sum <= w) chosen = cell;
    }
    if (chosen.x < 0) return vec3(0.0);
    vec3 d = vec3(chosen) + 0.5 + (vec3(rand(), rand(), rand()) - 0.5) * 0.2 - p; // the size of a flame: a bigger light has softer shadows
    float len = length(d);
    if (trace(p, d / len, len, chosen, false).hit) return vec3(0.0);
    return lampColor(texelFetch(voxelTex, chosen, 0).r) * sum * float(count) / float(tries) * float(grid[base] >> 8) / 256.0;
}

vec3 emittedLight(uint v) {
    float level = float((v >> 24) & 15u) / 15.0;
    return lampColor(v) * level * level * LIGHT_STRENGTH;
}
bool isLava(uint v) { return ((v >> 29) & 1u) != 0u; }

vec3 sampleSun(vec3 p, vec3 n) {
    vec3 radiance = lightRadiance();
    vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS);
    float ndl = dot(n, l);
    if (ndl <= 0.0 || radiance.x <= 0.0) return vec3(0.0);
    return trace(p, l, 1e9, ivec3(-1), false).hit ? vec3(0.0) : radiance * ndl;
}
