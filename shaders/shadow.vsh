#version 430 compatibility
#include "/lib/common.glsl"
in vec2 mc_Entity;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;
out vec2 vUv;
out vec2 vMidUv;
out vec4 vColor;
out vec4 vMidBlock;
out vec3 vPos;
flat out int vId;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    vPos = (shadowModelViewInverse * view).xyz;
    gl_Position = gl_ProjectionMatrix * view;
    gl_Position.xyz = distortShadow(gl_Position.xyz);
    vUv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vMidUv = mc_midTexCoord.xy;
    vColor = gl_Color;
    vMidBlock = vec4(at_midBlock.xyz / 64.0, at_midBlock.w);
    vId = int(mc_Entity.x + 0.5);
}
