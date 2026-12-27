#version 430 compatibility
// The RT cores do not see the block volume. What it says about lamps goes into a small table, found by the lamp's block
#include "/lib/common.glsl"
layout(local_size_x = 64) in;
const ivec3 workGroups = ivec3(64, 1, 1);
uniform usampler3D voxelTex;
uniform usampler3D uvSideTex;
uniform usampler3D uvTopTex;
layout(std430, binding = 0) readonly buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 9) buffer Sides { uint lamps[65536]; uint sides[]; }; // lamps: 16384 x block, surface word, aim, pixels of the eyes

void main() {
#ifdef VOXELRT_RT
    uint i = gl_GlobalInvocationID.x;
    if (i >= min(lightCount, MAX_LIGHTS)) return;
    uint key = (lights[i] & 0x7fffffu) | (1u << 31), at = hash(key);
    ivec3 cell = ivec3(key & 255u, (key >> 8) & 127u, (key >> 15) & 255u);
    for (uint k = 0u; k < 64u; k++) {
        int slot = int((at + k) & 16383u) * 4;
        uint was = atomicCompSwap(lamps[slot], 0u, key);
        if (was != 0u && was != key) continue;
        lamps[slot + 1] = texelFetch(voxelTex, cell, 0).r;
        lamps[slot + 2] = texelFetch(uvSideTex, cell, 0).r;
        lamps[slot + 3] = texelFetch(uvTopTex, cell, 0).r;
        return;
    }
#endif
}
