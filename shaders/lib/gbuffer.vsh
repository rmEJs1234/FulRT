#include "/lib/common.glsl"
#ifdef TERRAIN
in vec2 mc_Entity;
in vec4 at_midBlock;
in vec2 mc_midTexCoord;
flat out vec2 tileMid;
flat out vec2 tileHalf;
out vec2 leafSpeed;
#include "/lib/sky.glsl"
#include "/lib/wind.glsl"
#endif
out vec2 uv;
out vec2 lm;
out vec4 color;
out vec3 normal;
out vec3 playerPos;
flat out int blockId;
flat out float emission;

void main() {
    vec4 view = gl_ModelViewMatrix * gl_Vertex;
    playerPos = (gbufferModelViewInverse * view).xyz;
    uv = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lm = clamp(((gl_TextureMatrix[1] * gl_MultiTexCoord1).xy - 1.0 / 32.0) * 16.0 / 15.0, 0.0, 1.0);
    color = gl_Color;
#ifdef TERRAIN
    int plant = int(mc_Entity.x + 0.5);
    vec3 moved = sway(plant, playerPos + cameraPosition, playerPos, at_midBlock.xyz / 64.0, lm.y, 0.0);
    if (plant >= 41 && plant <= 43) color.rgb *= mix(0.74, 1.08, (clamp(0.5 - at_midBlock.y / 64.0, 0.0, 1.0) + (plant == 43 ? 1.0 : 0.0)) * (plant == 41 ? 1.0 : 0.5)); // little light gets down between the stalks
    leafSpeed = (moved - sway(plant, playerPos + cameraPosition, playerPos, at_midBlock.xyz / 64.0, lm.y, frameTime)).xz;
    playerPos += moved;
    view.xyz += mat3(gbufferModelView) * moved;
#endif
    gl_Position = gl_ProjectionMatrix * view;
    gl_Position.xy += taaJitter(frameCounter) * gl_Position.w;
    normal = mat3(gbufferModelViewInverse) * (gl_NormalMatrix * gl_Normal);
    blockId = -1;
    emission = 0.0;
#ifdef TERRAIN
    color.a = 1.0; // separateAo: alpha is vanilla AO, which the traced light replaces
    blockId = faceId(mc_Entity.x, gl_Color.rgb);
    emission = at_midBlock.w / 15.0;
    if (isFire(blockId)) emission *= sqrt(blaze(ivec3(floor(toVoxel(playerPos + at_midBlock.xyz / 64.0))) + ivec3(floor(cameraPosition)))); // the same as in shadow.gsh
    tileMid = mc_midTexCoord;
    tileHalf = abs(uv - mc_midTexCoord);
#endif
}
