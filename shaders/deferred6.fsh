#version 430 compatibility
// Combines albedo, traced light and direct sun
#include "/lib/common.glsl"
#include "/lib/shadowmap.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex5;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 base = texelFetch(colortex0, px, 0).rgb;
    if (depth >= 1.0) {
        outColor = vec4(skyRadiance(rayDir(uv)) + base, 1.0);
        return;
    }
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth(uv, depth), 1.0)).xyz;
    vec3 n = decodeNormal(texelFetch(colortex1, px, 0).xy);
    float emission = texelFetch(colortex2, px, 0).r;
    vec3 light = texelFetch(colortex5, px, 0).rgb + 0.004 + nightVision * 0.4;
    float ndl = max(dot(n, lightDir()), 0.0);
    if (ndl > 0.0 && hasSkylight) light += lightRadiance() * ndl * sunShadow(pos, n);
    light += emission * emission * LIGHT_STRENGTH * smoothstep(0.05, 0.6, lum(base));
    float dist = length(pos);
    outColor = vec4(applyFog(base * light, pos / dist, dist), 1.0);
}
