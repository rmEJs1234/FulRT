#version 430 compatibility
// Written by dlss-bridge/rtcore/build.py: the uniforms that rt/light.comp and rt/mirror.comp need, for their trip to Vulkan
// ... and what the camera sees at the pixels that get light this frame
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
// CORE_WIDTH and CORE_HEIGHT with a little to spare. Iris only understands plain numbers here
#if RT_RENDER_SCALE <= 33
const vec2 workGroupsRender = vec2(0.34, 0.347);
#elif RT_RENDER_SCALE == 50
const vec2 workGroupsRender = vec2(0.51, 0.52);
#else
const vec2 workGroupsRender = vec2(1.02, 1.04);
#endif
#ifdef VOXELRT_RT
#include "/lib/frame.glsl"
#include "/lib/jobs.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D atlasTex;
uniform vec3 relativeEyePosition;
uniform float cold;
uniform float thunderStrength;
layout(std430, binding = 8) writeonly buffer Frames { Frame frame; uvec4 gathered[]; };
#endif

void main() {
#ifdef VOXELRT_RT
    if (gl_GlobalInvocationID.xy == uvec2(0u)) {
        frame.gbufferModelViewInverse_ = gbufferModelViewInverse;
        frame.gbufferProjection_ = gbufferProjection;
        frame.gbufferProjectionInverse_ = gbufferProjectionInverse;
        frame.cameraPosition_ = vec4(cameraPosition, 0.0);
        frame.fogColor_ = vec4(fogColor, 0.0);
        frame.previousCameraPosition_ = vec4(previousCameraPosition, 0.0);
        frame.relativeEyePosition_ = vec4(relativeEyePosition, 0.0);
        frame.shadowLightPosition_ = vec4(shadowLightPosition, 0.0);
        frame.sunPosition_ = vec4(sunPosition, 0.0);
        frame.eyeBrightnessSmooth_ = eyeBrightnessSmooth;
        frame.cold_ = cold;
        frame.far_ = far;
        frame.frameCounter_ = frameCounter;
        frame.frameTime_ = frameTime;
        frame.frameTimeCounter_ = frameTimeCounter;
        frame.hasSkylight_ = hasSkylight ? 1 : 0;
        frame.inBasalt_ = inBasalt;
        frame.inCrimson_ = inCrimson;
        frame.inEnd_ = inEnd ? 1 : 0;
        frame.inNether_ = inNether ? 1 : 0;
        frame.inSoul_ = inSoul;
        frame.inWarped_ = inWarped;
        frame.isEyeInWater_ = isEyeInWater;
        frame.moonPhase_ = moonPhase;
        frame.nightVision_ = nightVision;
        frame.rainHere_ = rainHere;
        frame.rainStrength_ = rainStrength;
        frame.skyRain_ = skyRain;
        frame.thunderStrength_ = thunderStrength;
        frame.viewHeight_ = viewHeight;
        frame.viewWidth_ = viewWidth;
        frame.atlasSize = textureSize(atlasTex, 0);
    }
    ivec2 low = ivec2(gl_GlobalInvocationID.xy), px = rayPixel(low);
    if (low.x >= CORE_WIDTH || low.y >= CORE_HEIGHT) return;
    vec4 g = texelFetch(colortex1, px, 0);
    gathered[low.y * CORE_WIDTH + low.x] = uvec4(floatBitsToUint(texelFetch(depthtex0, px, 0).r), packUnorm2x16(g.xy), packUnorm2x16(g.zw), packUnorm4x8(texelFetch(colortex2, px, 0)));
#endif
}
