#version 430 compatibility
// Path traces indirect + block light, and one shadow ray towards the sun, at the ray render scale
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
#include "/lib/sky.glsl"
#include "/lib/memory.glsl"
#include "/lib/room.glsl"
#include "/lib/light.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA16F;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA16F;
const int colortex8Format = RGBA16F;
const int colortex9Format = RGBA16F;
const int colortex10Format = RGBA16F;
const int colortex11Format = RGBA16F;
const int colortex12Format = RGBA16F;
const int colortex13Format = RGBA16F;
*/
const bool colortex3Clear = false;
const bool colortex4Clear = false;
const bool colortex7Clear = false;
const bool colortex9Clear = false;
const bool colortex11Clear = false;
const bool colortex12Clear = false;
const bool colortex13Clear = false;
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
/* RENDERTARGETS: 6 */
layout(location = 0) out vec4 outLight;    // rgb light, a = 0 for sky, else 1 + sun visibility
#ifdef VOXELRT_RT
layout(std430, binding = 10) readonly buffer CoreLight { vec4 coreLight[]; }; // from rt/light.comp
#include "/lib/jobs.glsl"
#endif

#ifdef RASTER
uniform sampler2D colortex0;
uniform sampler2D depthtex1;
#include "/lib/onscreen.glsl"
// The same as lightAt without ray tracing
vec4 rasterLight(ivec2 px, float depth, vec4 g, vec4 material) {
    if (depth >= 1.0) return vec4(0.0);
    initRng(px);
    vec3 n = decodeNormal(g.xy), pos = (gbufferModelViewInverse * vec4(viewFromDepth(uvOf(px), depth), 1.0)).xyz, light = vec3(0.0), fill;
    bool hand = depth < 0.56, near;
    float sun = sunRay(pos, n, g.w, isLeaf(material), hand), least = min(tint.r, min(tint.g, tint.b));
    if (sun > 0.0 && least < 0.99) light = max(dyed(lightRadiance()) - lightRadiance() * least, vec3(0.0)) * max(dot(n, lightDir()), 0.0) * cloudShadow(pos);
    light += lampsAround(pos, n, g.z, !hand, fill) + around(pos, n, g.w, hand, near);
    light += fill * (near ? 0.35 : 1.0);
    if (any(isnan(light)) || any(isinf(light))) light = vec3(0.0);
    return vec4(light, 1.0 + sun);
}
#endif

void main() {
    ivec2 low = ivec2(gl_FragCoord.xy), px = rayPixel(low);
#ifdef VOXELRT_RT
    if (coresReady != 0u) { // not in the first moments, while the world is still on its way to the RT cores
        outLight = coreLight[low.y * CORE_WIDTH + low.x];
        return;
    }
#endif
#ifdef RASTER
    outLight = rasterLight(px, texelFetch(depthtex0, px, 0).r, texelFetch(colortex1, px, 0), texelFetch(colortex2, px, 0));
    return;
#endif
    outLight = lightAt(px, texelFetch(depthtex0, px, 0).r, texelFetch(colortex1, px, 0), texelFetch(colortex2, px, 0));
    if (bodyInWay && outLight.a > 0.0) outLight.a += 2.0; // see deferred1.fsh
}
