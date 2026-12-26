#version 430 compatibility
// Clouds at the ray render scale, in a pass of their own because they slow the path tracer down when they share one
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/weather.glsl"
uniform sampler2D depthtex0;
/* RENDERTARGETS: 10 */
layout(location = 0) out vec4 outCloud;    // rgb, a = background left

void main() {
    ivec2 px = rayPixel(ivec2(gl_FragCoord.xy));
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 eye = viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth);
    vec3 dir = mat3(gbufferModelViewInverse) * normalize(eye);
    bool sky = depth >= 1.0 || fadesIntoSky(dir, length(eye));
    outCloud = marchClouds(dir, sky ? 1e9 : length(eye), fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))) + 0.6180340 * float(frameCounter % 1024)), 28);
    if (sky) outCloud.rgb += aurora(dir, dither(gl_FragCoord.xy + 17.0), 14) * outCloud.a;
}
