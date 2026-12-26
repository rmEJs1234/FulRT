#version 430 compatibility
// Fills the colour table for the look of this moment
#include "/lib/common.glsl"
#include "/lib/room.glsl"
#include "/lib/grade.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(4, 4, 4);
layout(rgba16f) uniform writeonly image3D lutImg;

void main() {
    vec3 c = vec3(gl_GlobalInvocationID) / 31.0, plain = clamp(mix(vec3(lum(c)), c, 1.10 - 0.36 * skyRain), 0.0, 1.0);
    imageStore(lutImg, ivec3(gl_GlobalInvocationID), vec4(mix(plain, graded(c, lookNow()), COLOR_GRADE), 1.0));
}
