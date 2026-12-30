#version 430 compatibility
// Looks for sections of 16^3 blocks that changed, an eighth of them every frame: what is in them as one number, and how many faces they have
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(256, 8, 1);
uniform usampler3D voxelTex;
uniform usampler3D faceTex;
uniform usampler3D uvSideTex;
uniform usampler3D uvTopTex;
#include "/lib/jobs.glsl"
shared uint sum, solids, holeys;

void main() {
    if (gl_LocalInvocationIndex == 0u) sum = solids = holeys = 0u;
    memoryBarrierShared(); barrier();
#ifdef VOXELRT_RT
    // A section keeps its place in the table as long as it is in the volume
    int slot = int(gl_WorkGroupID.x) * 8 + (frameCounter & 7), b = int(gl_WorkGroupID.y);
    ivec3 camera = ivec3(floor(cameraPosition)), at = ivec3(slot & 15, (slot >> 4) & 7, slot >> 7), first = (camera - VOL / 2 + 15) >> 4;
    ivec3 section = first + ((at - first) & ivec3(15, 7, 15)), base = section * 16 - camera + VOL / 2;
    bool whole = all(lessThanEqual(base + 16, VOL));
    ivec3 inside = ivec3(gl_LocalInvocationID) + ivec3(b & 1, (b >> 1) & 1, b >> 2) * 8, cell = base + inside;
    uint f = whole ? texelFetch(faceTex, cell, 0).r & (0x3f3fu | TINTED | WATER_TOP | SHINY) : 0u;
    if (f != 0u) {
        uint word = texelFetch(voxelTex, cell, 0).r;
        if (((word >> 24) & 15u) != 0u) word &= ((word >> 24) & 15u) == 13u ? 0xff000303u : 0xff000000u; // sea lanterns move, and their colour with them: their place in the block texture says enough
        atomicAdd(sum, hash(word + hash(texelFetch(uvSideTex, cell, 0).r + hash(texelFetch(uvTopTex, cell, 0).r + hash(f + hash(uint(inside.x | inside.y << 4 | inside.z << 8)))))));
        atomicAdd(solids, uint(bitCount(f & 63u)));
        uint more = uint(bitCount((f >> 8) & 63u & ~f)) + ((f & WATER_TOP) != 0u ? 1u : 0u);
        if ((f & TINTED) != 0u) for (int i = 0; i < 6; i++) { // glass of one colour in a row has no faces in between
            ivec3 next = cell;
            next[i >> 1] += (i & 1) * 2 - 1;
            if ((texelFetch(faceTex, next, 0).r & TINTED) == 0u || texelFetch(voxelTex, next, 0).r != word) more++;
        }
        atomicAdd(holeys, more);
    }
    memoryBarrierShared(); barrier();
    if (gl_LocalInvocationIndex == 0u && whole) {
        scans[slot].x = section.x;
        scans[slot].y = section.y;
        scans[slot].z = section.z;
        scans[slot].valid = 1u;
        atomicAdd(scans[slot].hash, sum);
        atomicAdd(scans[slot].solid, solids);
        atomicAdd(scans[slot].holey, holeys);
    }
#endif
}
