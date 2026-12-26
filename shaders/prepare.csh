#version 430 compatibility
// Is the camera in a room? 64 rays into the upper half of the surroundings look for solid roof and walls.
// Skylight cannot tell: it also drops under a tree.
#include "/lib/common.glsl"
#define NO_TINT
#include "/lib/trace.glsl"
#include "/lib/stare.glsl"
layout(local_size_x = 64) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(std430, binding = 0) buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
shared uint blocked;

void main() {
    if (gl_LocalInvocationIndex == 0u) blocked = 0u;
    memoryBarrierShared(); barrier();
    uint s = gl_LocalInvocationIndex;
    if (s < min(stareCount, MAX_STARES)) {
        Hit wall = trace(toVoxel(stares[s].place.xyz), stares[s].way.xyz, BEAM, ivec3(-1), true);
        stares[s].place.w = wall.hit ? distance(wall.pos, toVoxel(stares[s].place.xyz)) : BEAM;
    }
    float i = float(gl_LocalInvocationIndex) + 0.5, y = mix(0.35, 1.0, i / 64.0), a = i * 2.3999632;
    vec3 d = vec3(vec2(cos(a), sin(a)) * sqrt(1.0 - y * y), y), o = toVoxel(vec3(0.0));
    d = d.xzy;
    bool turn = frameCounter % 4 == 0; // rooms do not change that fast
    for (int k = 0; k < 8 && turn; k++) {
        Hit h = trace(o, d, 40.0, ivec3(-1), true);
        if (!h.hit) break;
        if (!isLeafBlock(h)) { atomicAdd(blocked, 1u); break; }
        o = h.pos - h.normal * 0.004 + d * 0.002; // on through the leaves
    }
    memoryBarrierShared(); barrier();
    if (gl_LocalInvocationIndex == 0u && turn) {
        float now = smoothstep(0.72, 0.92, float(blocked) / 64.0), old = closedIn >= 0.0 && closedIn <= 1.0 ? closedIn : now;
        old = mix(old, now, 1.0 - exp(-frameTime * 16.0));
        closedIn = abs(old - now) < 0.004 ? now : old;
    }
}
