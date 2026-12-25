#version 430 compatibility
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(2, 1, 2);
layout(std430, binding = 0) readonly buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 1) writeonly buffer LightGrid { uint grid[]; };

void main() {
    ivec3 g = ivec3(gl_GlobalInvocationID);
    int base = (g.x + GRID.x * (g.y + GRID.y * g.z)) * 64;
    vec3 lo = vec3(g * 16);
    uint n = 0u;
    uint total = min(lightCount, MAX_LIGHTS);
    // shortcut: 63 lights per 16^3 cell, raise the stride if dense light builds flicker
    for (uint i = 0u; i < total && n < 63u; i++) {
        uint l = lights[i];
        vec3 p = vec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u) + 0.5;
        vec3 d = p - clamp(p, lo, lo + 16.0);
        if (dot(d, d) < LIGHT_RANGE * LIGHT_RANGE) {
            n++;
            grid[base + int(n)] = l;
        }
    }
    grid[base] = n;
}
