// Light that arrives at block faces, remembered in the world. Most rays that hit a face take what earlier rays found out
// there instead of asking the sun, the lamps and a second bounce again. Needs common.glsl and sky.glsl.
struct Memory { uint key, rg, bs, count, idle, r, g, b, s, n; }; // average (rgb light, share of the sun), then the sums of this frame
const uint MEMORIES = 1u << 18;
layout(std430, binding = 5) buffer LightMemory { Memory memory[]; };
const float MEMORY_UNIT = 1024.0;
const uint TRUSTED = 32u, REMEMBERED = 128u; // samples before a face counts as known, and how many its average reaches back

uint aside = 0u; // 32 = the other light that is remembered for the same face, see bouncedAt()
// Place of a face in the table, -1 = full. p and n on the surface in voxel space
int recall(vec3 p, vec3 n, bool sky) {
    ivec3 c = ivec3(floor(p - n * 0.01)) + ivec3(floor(cameraPosition));
    vec3 a = abs(n);
    int axis = a.x > a.y && a.x > a.z ? 0 : a.y > a.z ? 1 : 2;
    uint side = uint(axis * 2 + (n[axis] > 0.0 ? 1 : 0)) + (sky ? 8u : 0u) + (hasSkylight ? 16u : 0u) + aside;
    uint h = hash(uint(c.x) + hash(uint(c.y) + hash(uint(c.z) + hash(side)))), key = hash(uint(c.x) * 73856093u ^ uint(c.y) * 19349663u ^ uint(c.z) * 83492791u ^ side * 2654435761u) | 1u;
    int empty = -1;
    for (uint i = 0u; i < 4u; i++) {
        int slot = int((h + i) & (MEMORIES - 1u));
        uint k = memory[slot].key;
        if (k == key) return slot;
        if (k == 0u && empty < 0) empty = slot;
    }
    if (empty < 0) return -1;
    uint k = atomicCompSwap(memory[empty].key, 0u, key);
    return k == 0u || k == key ? empty : -1;
}
void remember(int slot, vec4 light) {
    if (memory[slot].n > 4096u) return; // plenty, and the sums would overflow
    uvec4 v = uvec4(clamp(light, vec4(0.0), vec4(64.0)) * MEMORY_UNIT + 0.5);
    atomicAdd(memory[slot].r, v.r);
    atomicAdd(memory[slot].g, v.g);
    atomicAdd(memory[slot].b, v.b);
    atomicAdd(memory[slot].s, v.a);
    atomicAdd(memory[slot].n, 1u);
}
