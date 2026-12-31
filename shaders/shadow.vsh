#version 430 compatibility
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/wind.glsl"
in vec2 mc_Entity;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;
out vec3 place;
flat out uvec3 marks;   // packed, a geometry shader is only as fast as its inputs are small: texture place, middle of the texture, colour
flat out uvec4 details; // middle of the block and its light, id, how far the wind moved it

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    vec3 rest = (shadowModelViewInverse * view).xyz, moved = vec3(0.0);
    gl_Position = vec4(0.0);
    marks = uvec3(packUnorm2x16((gl_TextureMatrix[0] * gl_MultiTexCoord0).xy), packUnorm2x16(mc_midTexCoord), packUnorm4x8(gl_Color));
    ivec4 middle = ivec4(round(at_midBlock));
    int id = faceId(mc_Entity.x, gl_Color.rgb);
    id = id == 38 || id == 39 ? 34 : id >= 4 && id <= 6 ? 0 : id; // rays know no more than this about ice and snow
    // Leaf blocks stay full cubes here, their small movement is not worth thousands of triangles
    if (id > 40) moved = sway(id, rest + cameraPosition, rest, at_midBlock.xyz / 64.0, clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).y - 1.0 / 32.0) * 16.0 / 15.0, 0.0, 1.0), 0.0);
    place = rest;
    details = uvec4(uint(middle.x & 255) | (uint(middle.y & 255) << 8) | (uint(middle.z & 255) << 16) | (uint(middle.w & 255) << 24), uint(id), packHalf2x16(moved.xy), packHalf2x16(vec2(moved.z, 0.0)));
}
