#version 430 compatibility
// Sorts the lights into cells. The list arrives in a new order every frame, so which lights a crowded cell keeps must
// not depend on it, or they flicker: the strongest stay, among equals a number made from the position decides.
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(2, 1, 2);
layout(std430, binding = 0) readonly buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 1) writeonly buffer LightGrid { uint grid[]; };

layout(r32ui) uniform uimage3D brickImg;

const uint KEEP = uint(GRID_STRIDE - 1);

// Rank of a light seen from the cell starting at lo, 1 (weak) to 63 (strong), 0 = out of reach
int rankOf(uint l, vec3 lo, out float strength) {
    ivec3 c = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
    vec3 p = vec3(c) + 0.5, d = p - clamp(p, lo, lo + 16.0);
    float d2 = dot(d, d), reach = lightReach(l), level = float(l >> 23) / 15.0;
    strength = level * level / (d2 + 16.0);
    if (d2 >= reach * reach) return 0;
    ivec3 world = c + ivec3(floor(cameraPosition));
    float chance = float(hash(uint(world.x) + hash(uint(world.y) + hash(uint(world.z)))) >> 24) / 256.0;
    return clamp(int((log2(strength) + 12.0) * 5.0 + chance * 16.0), 1, 63);
}

void main() {
    ivec3 g = ivec3(gl_GlobalInvocationID);
    int base = (g.x + GRID.x * (g.y + GRID.y * g.z)) * GRID_STRIDE;
    vec3 lo = vec3(g * 16);
    for (int i = 0; i < 8; i++) { // a cell is two bricks wide
        ivec3 b = g * 2 + ivec3(i & 1, (i >> 1) & 1, i >> 2);
        if (imageLoad(brickImg, b).r != 0u) imageAtomicMax(brickImg, ivec3(0, 16, 0), uint(b.y + 1));
    }
    uint total = min(lightCount, MAX_LIGHTS), found = 0u, n = 0u;
    uint ranks[64];
    for (int i = 0; i < 64; i++) ranks[i] = 0u;
    float strength, all = 0.0, kept = 0.0;
    for (uint i = 0u; i < total; i++) {
        int r = rankOf(lights[i], lo, strength);
        if (r == 0) continue;
        ranks[r]++;
        all += strength;
        if (++found <= KEEP) grid[base + int(found)] = lights[i];
    }
    if (found <= KEEP) {
        grid[base] = found | (256u << 8);
        return;
    }
    // Too many: start over with the strongest
    uint sum = 0u;
    int least = 64;
    for (; least > 1 && sum + ranks[least - 1] <= KEEP; least--) sum += ranks[least - 1];
    for (uint i = 0u; i < total && n < KEEP; i++) {
        if (rankOf(lights[i], lo, strength) < least) continue;
        kept += strength;
        grid[base + int(++n)] = lights[i];
    }
    // The kept lights shine for the dropped ones as well
    grid[base] = n | (uint(clamp(all / max(kept, 1e-9), 1.0, 60000.0) * 256.0) << 8);
}
