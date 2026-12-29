#version 430 compatibility
// Forgets where it was hot, shadow.gsh notes it again
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(4, 4, 4);
layout(rgba32f) writeonly uniform image3D lutImg;
void main() { imageStore(lutImg, ivec3(gl_GlobalInvocationID) + ivec3(0, 0, 32), vec4(0.0)); }
