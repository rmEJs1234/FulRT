#version 430 compatibility
// Writes down the block faces of the sections the mod asked for
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(64, 8, 1);
uniform usampler3D voxelTex;
uniform usampler3D faceTex;
uniform usampler3D uvSideTex;
uniform usampler3D uvTopTex;
#ifdef VOXELRT_RT
#include "/lib/jobs.glsl"
layout(std430, binding = 9) buffer Sides { uint lamps[65536]; uint sides[]; }; // per face: surface word, place in the atlas, direction
layout(std430, binding = 11) writeonly buffer Corners { float corners[]; }; // four per face, inside the section

void face(int j, ivec3 cell, ivec3 inside, int dir, bool holey, uint word) {
    uint n = atomicAdd(written[j * 2 + (holey ? 1 : 0)], 1u);
    if (n >= (holey ? jobs[j].holey : jobs[j].solid)) return; // the section changed again since it was counted, it will be back
    if (holey) n += jobs[j].solid;
    int axis = dir >> 1, u = (axis + 1) % 3, v = (axis + 2) % 3, s = int(jobs[j].quads + n) * 3, c = int(jobs[j].corners + n) * 12;
    sides[s] = word;
    sides[s + 1] = axis == 1 ? texelFetch(uvTopTex, cell, 0).r : texelFetch(uvSideTex, cell, 0).r;
    if (axis != 1 && ((sides[s + 1] >> 30) & 1u) != 0u && stoveWay(word)[axis] * float((dir & 1) * 2 - 1) < 0.5) sides[s + 1] = texelFetch(uvTopTex, cell, 0).r;
    sides[s + 2] = uint(dir) | ((texelFetch(faceTex, cell, 0).r & SHINY) >> 19) << 3;
    for (int i = 0; i < 4; i++) {
        int k = (dir & 1) == 1 ? i : (4 - i) & 3; // counterclockwise from outside
        vec3 p = vec3(inside);
        p[axis] += float(dir & 1);
        p[u] += float(k == 1 || k == 2);
        p[v] += float(k >= 2);
        if (word == WATER_WORD) p.y -= 0.112; // shortcut: flowing water is lower than that
        corners[c + i * 3] = p.x;
        corners[c + i * 3 + 1] = p.y;
        corners[c + i * 3 + 2] = p.z;
    }
}
#endif

void main() {
#ifdef VOXELRT_RT
    int j = int(gl_WorkGroupID.x), b = int(gl_WorkGroupID.y);
    if (j >= int(jobCount)) return;
    ivec3 inside = ivec3(gl_LocalInvocationID) + ivec3(b & 1, (b >> 1) & 1, b >> 2) * 8, cell = ivec3(jobs[j].x, jobs[j].y, jobs[j].z) * 16 - ivec3(floor(cameraPosition)) + VOL / 2 + inside;
    if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) return;
    uint f = texelFetch(faceTex, cell, 0).r;
    if ((f & (0x3f3fu | TINTED | WATER_TOP)) == 0u) return;
    if ((f & WATER_TOP) != 0u) face(j, cell, inside, 3, true, WATER_WORD);
    uint word = texelFetch(voxelTex, cell, 0).r;
    for (int i = 0; i < 6; i++) {
        if ((f & (1u << i)) != 0u) face(j, cell, inside, i, false, word);
        else if ((f & (256u << i)) != 0u) face(j, cell, inside, i, true, word);
        if ((f & TINTED) != 0u) {
            ivec3 next = cell;
            next[i >> 1] += (i & 1) * 2 - 1;
            if ((texelFetch(faceTex, next, 0).r & TINTED) == 0u || texelFetch(voxelTex, next, 0).r != word) face(j, cell, inside, i, true, word);
        }
    }
#endif
}
