#version 430 compatibility
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/wind.glsl"
in vec2 mc_Entity;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;
out vec2 vUv;
out vec2 vMidUv;
out vec4 vColor;
out vec4 vMidBlock;
out vec3 vPos;
out vec3 vRest;   // before the wind
flat out int vId;
uniform int blockEntityId; // 0 for everything but chests, signs and the like
flat out int vBlockEntity;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    vPos = (shadowModelViewInverse * view).xyz;
    gl_Position = gl_ProjectionMatrix * view;
    vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vMidUv = mc_midTexCoord.xy;
    vColor = gl_Color;
    vMidBlock = vec4(at_midBlock.xyz / 64.0, at_midBlock.w);
    vId = int(mc_Entity.x + 0.5);
    vBlockEntity = blockEntityId;
    vRest = vPos;
    // Leaf blocks stay full cubes here, their small movement is not worth thousands of triangles
    if (vId > 40) vPos += sway(vId, vPos + cameraPosition, vPos, vMidBlock.xyz, clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).y - 1.0 / 32.0) * 16.0 / 15.0, 0.0, 1.0), frameTimeCounter);
}
