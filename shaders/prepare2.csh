#version 430 compatibility
// The slopes of the waves around the camera, for lib/caustic.glsl
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
#include "/lib/stare.glsl"
#include "/lib/caustic.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
const ivec3 workGroups = ivec3(64, 64, 1);
uniform usampler3D brickTex;

void main() {
    if (!hasSkylight || texelFetch(brickTex, ivec3(2, 16, 0), 0).r == 0u) return; // no water around
    ivec2 from = ivec2(floor(cameraPosition.xz / CELL)) - CELLS / 2, c = from + ((ivec2(gl_GlobalInvocationID.xy) - from) & (CELLS - 1));
    slopes[slopeSlot(c)] = packHalf2x16(waveSlope(vec2(c) * CELL, 32.0)); // as seen from there: ripples finer than the cells are left out
}
