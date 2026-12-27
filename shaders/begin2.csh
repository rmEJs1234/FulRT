#version 430 compatibility
// Works last frame's samples into the light memory, forgets faces that no ray has hit for a while, and wipes the brick marks
#include "/lib/common.glsl"
#include "/lib/memory.glsl"
layout(local_size_x = 256) in;
const ivec3 workGroups = ivec3(1024, 1, 1);
layout(r32ui) writeonly uniform uimage3D brickImg;

void main() {
    uint i = gl_GlobalInvocationID.x;
    if (i < 16384u) imageStore(brickImg, ivec3(i & 31u, (i >> 5) & 15u, i >> 9), uvec4(0u));
    if (memory[i].key == 0u) return;
    uint n = memory[i].n;
    if (n == 0u) {
        if (++memory[i].idle > 600u) memory[i].key = memory[i].count = 0u;
        return;
    }
    vec4 now = vec4(memory[i].r, memory[i].g, memory[i].b, memory[i].s) / MEMORY_UNIT;
    float before = float(min(memory[i].count, REMEMBERED));
    vec4 old = before > 0.0 ? vec4(unpackHalf2x16(memory[i].rg), unpackHalf2x16(memory[i].bs)) : vec4(0.0);
    float fresh = float(n) / (before + float(n));
    if (memory[i].count >= TRUSTED) fresh = min(fresh, 1.0 - exp(-frameTime * 3.0)); // however many rays came this frame
    vec4 mean = mix(old, now / float(n), fresh);
    memory[i].rg = packHalf2x16(mean.rg);
    memory[i].bs = packHalf2x16(mean.ba);
    memory[i].count = uint(before) + n;
    memory[i].idle = memory[i].r = memory[i].g = memory[i].b = memory[i].s = memory[i].n = 0u;
}
