#version 430 compatibility
// Empties the block volume, but only the bricks of 8x8x8 blocks that something was put into last frame
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(32, 16, 32);
layout(r32ui) uniform uimage3D brickImg;
layout(r32ui) writeonly uniform uimage3D voxelImg;
layout(r32ui) writeonly uniform uimage3D faceImg;
layout(r32ui) writeonly uniform uimage3D headImg;
layout(r32ui) writeonly uniform uimage3D uvSideImg;
layout(r32ui) writeonly uniform uimage3D uvTopImg;
layout(r32ui) writeonly uniform uimage3D maskImg;
layout(std430, binding = 4) readonly buffer Eyes { vec4 eyes, eyesNext; float inWater, splash, boltHere, boltAge; vec4 bolt; uint cleared, fresh; float focusNear, sunSeen; };

void main() {
    ivec3 brick = ivec3(gl_WorkGroupID), cell = ivec3(gl_GlobalInvocationID);
    if (gl_WorkGroupID.y == 0u && gl_LocalInvocationID.y < 2u) imageStore(brickImg, ivec3(cell.x >> 3, 16 + cell.y, cell.z >> 3), uvec4(0u)); // notes for the whole volume
    if (fresh == 0u && imageLoad(brickImg, brick).r == 0u) return;
    imageStore(voxelImg, cell, uvec4(0u));
    imageStore(faceImg, cell, uvec4(0u));
    imageStore(headImg, cell, uvec4(0u));
    imageStore(uvSideImg, cell, uvec4(0u));
    imageStore(uvTopImg, cell, uvec4(0u));
    imageStore(maskImg, cell >> ivec3(2, 1, 2), uvec4(0u));
}
