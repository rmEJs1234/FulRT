#version 430 compatibility
// Is the camera in a room? 64 rays into the upper half of the surroundings look for solid roof and walls.
// Skylight cannot tell: it also drops under a tree.
#include "/lib/common.glsl"
#define NO_TINT
#define KEEP_RAYS // these few only measure how closed in the camera is, no pixel is drawn with them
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
    // Lamps close enough that the air around them shows. If there are too many, only closer ones count, that settles slowly
    if (s == 0u) {
        if (!(glowReach >= 6.0 && glowReach <= 28.0)) glowReach = 28.0;
        glowReach = glowCount > MAX_GLOWS ? max(glowReach * 0.95, 6.0) : glowCount < MAX_GLOWS * 2u / 3u ? min(glowReach + frameTime * 4.0, 28.0) : glowReach;
        glowCount = 0u;
        waterTop -= cameraPosition.y - previousCameraPosition.y;
        if (isEyeInWater == 1) {
            ivec3 c = ivec3(floor(toVoxel(vec3(0.0))));
            if (!(waterTop > 0.0 && waterTop < 128.0)) waterTop = max(62.9 - cameraPosition.y, 4.0);
            for (; c.y < VOL.y; c.y++) if ((texelFetch(faceTex, c, 0).r & WATER_TOP) != 0u) { waterTop = fromVoxel(vec3(c)).y + 0.888; break; }
        }
    }
    memoryBarrierBuffer(); barrier();
    for (uint k = s; k < min(lightCount, MAX_LIGHTS); k += 64u) {
        uint l = lights[k];
        if (isLavaLight(l) || lightLevel(l) <= ORE_LEVEL) continue; // eyes have their own, see lib/stare.glsl
        ivec3 cell = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
        uint word = lampWord(cell);
        if ((l & MOVES) != 0u && word >= BURNING) continue;
        vec3 place = fromVoxel(vec3(cell) + vec3(0.5, isLantern(l) ? 0.25 : 0.5, 0.5)) + (isStove(l, word) ? stovePlace(word) : vec3(0.0));
        float strong = smoothstep(glowReach, glowReach * 0.6, length(place)), level = lightLevel(l) / 15.0;
        if (strong <= 0.0) continue;
        uint slot = atomicAdd(glowCount, 1u);
        if (slot < MAX_GLOWS) glows[slot] = Glow(place, 0.0, lampColor(word) * level * level * flicker(l) * strong * (isStove(l, word) ? 0.35 : 1.0), l);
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
    if (gl_LocalInvocationIndex == 0u) {
        if (turn) roomSeen = smoothstep(0.72, 0.92, float(blocked) / 64.0);
        vec3 moved = cameraPosition - previousCameraPosition;
        bool known = closedIn >= 0.0 && closedIn <= 1.0 && roomSoft >= 0.0 && roomSoft <= 1.0 && dot(moved, moved) < 25.0; // not after a teleport
        float share = 1.0 - exp(-frameTime * 2.5); // one after the other, so that it sets in as gently as it ends, in about two seconds
        roomSoft = known ? mix(roomSoft, roomSeen, share) : roomSeen;
        closedIn = known ? mix(closedIn, roomSoft, share) : roomSeen;
        if (max(abs(closedIn - roomSeen), abs(roomSoft - roomSeen)) < 0.004) closedIn = roomSoft = roomSeen;
    }
}
