#version 430 compatibility
// Sorts the lights into cells. The list arrives in a new order every frame, so which lights a crowded cell keeps must
// not depend on it, or they flicker: the strongest stay, among equals a number made from the position decides.
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(2, 1, 2);
layout(std430, binding = 0) readonly buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 1) writeonly buffer LightGrid { uint grid[]; };

layout(r32ui) uniform uimage3D brickImg;
layout(r32ui) uniform writeonly uimage3D uvSideImg;
uniform usampler3D voxelTex;
layout(std430, binding = 3) buffer Nodes { uint nodes[]; };
#include "/lib/land.glsl"

// Land that was not drawn for a while is gone
void forget(int i) {
    bool chunk = i >= 1024 * 1024;
    int k = i - 1024 * 1024;
    ivec2 block = chunk ? ivec2(k & 63, k >> 6) * 16 : ivec2(i & 1023, i >> 10);
    uint word = nodes[LAND + i];
    int age = int(landAge(block)) - int(word >> 12);
    if (word != 0u && (age < 0 || age > 4)) nodes[LAND + i] = 0u;
}

const uint KEEP = uint(GRID_STRIDE - 1);

// Rank of a light seen from the cell starting at lo, 1 (weak) to 63 (strong), 0 = out of reach
int rankOf(uint l, vec3 lo, out float strength) {
    ivec3 c = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
    vec3 p = vec3(c) + 0.5, d = p - clamp(p, lo, lo + 16.0);
    float d2 = dot(d, d), reach = lightReach(l), level = lightLevel(l) / 15.0;
    strength = level * level / (d2 + 16.0) * (isLavaLight(l) ? 0.3 : 1.0);
    if (d2 >= reach * reach) return 0;
    ivec3 world = c + ivec3(floor(cameraPosition));
    float chance = float(hash(uint(world.x) + hash(uint(world.y) + hash(uint(world.z)))) >> 24) / 256.0;
    return clamp(int((log2(strength) + 12.0) * 5.0 + chance * 16.0), 1, 63);
}

// A pool of lava shines from its middle, or every block of it casts its own shadow and nothing is left of any. In a lake that is only so for the shore
// The lava keeps how far that is where a full block has the texture of its sides
void gather(uint l) {
    if (!isLavaLight(l)) return;
    ivec3 c = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 81; i++) {
        ivec2 off = ivec2(i % 9, i / 9) - 4;
        ivec3 at = c + ivec3(off.x, 0, off.y);
        if (any(lessThan(at.xz, ivec2(0))) || any(greaterThanEqual(at.xz, VOL.xz))) continue;
        if (off == ivec2(0) || (texelFetch(voxelTex, at, 0).r >> 29) == 1u) sum += vec3(off, 1.0);
    }
    vec2 middle = sum.xy / sum.z;
    ivec3 over = c + ivec3(round(middle.x), 1, round(middle.y));
    if (over.y < VOL.y && texelFetch(voxelTex, over, 0).r != 0u) middle = vec2(0.0);
    uvec2 q = uvec2(clamp(middle * 16.0 + 128.5, 0.0, 255.0));
    imageStore(uvSideImg, c, uvec4(q.x | (q.y << 8)));
}
void main() {
    uint mine = gl_GlobalInvocationID.x + 16u * (gl_GlobalInvocationID.y + 8u * gl_GlobalInvocationID.z); // 2048 of these run
    for (int i = 0; i < 9; i++) { // all of it within 64 frames
        int k = i < 8 ? int(mine) + 2048 * i + (frameCounter & 63) * 16384 : 1024 * 1024 + int(mine) + (frameCounter & 1) * 2048;
        forget(k);
    }
    if (mine < min(lightCount, MAX_LIGHTS)) gather(lights[mine]);
    if (mine + 2048u < min(lightCount, MAX_LIGHTS)) gather(lights[mine + 2048u]);
    ivec3 g = ivec3(gl_GlobalInvocationID);
    int base = (g.x + GRID.x * (g.y + GRID.y * g.z)) * GRID_STRIDE;
    vec3 lo = vec3(g * 16);
    for (int i = 0; i < 8; i++) { // a cell is two bricks wide
        ivec3 b = g * 2 + ivec3(i & 1, (i >> 1) & 1, i >> 2);
        if (imageLoad(brickImg, b).r != 0u) imageAtomicMax(brickImg, ivec3(0, 16, 0), uint(b.y + 1));
    }
    if (g.y == 0) for (int i = 0; i < 4; i++) { // which columns of bricks a mirror can send sunlight to
        ivec2 b = g.xz * 2 + ivec2(i & 1, i >> 1);
        bool near = false;
        for (int k = 0; k < 81 && !near; k++) {
            ivec2 at = b + ivec2(k % 9, k / 9) - 4;
            near = all(greaterThanEqual(at, ivec2(0))) && all(lessThan(at, ivec2(32))) && (imageLoad(brickImg, ivec3(at.x, 17, at.y)).r & 4u) != 0u;
        }
        if (near) imageAtomicOr(brickImg, ivec3(b.x, 17, b.y), 8u);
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
