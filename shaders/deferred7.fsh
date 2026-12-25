#version 430 compatibility
// Combines albedo, traced light and direct sun
#include "/lib/common.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
in vec2 uv;
#ifdef VOXELRT_DLSS
// DLSS cleans up the raw rays itself: use them as they are and keep the albedo for it
uniform sampler2D colortex6;
/* RENDERTARGETS: 0,3 */
layout(location = 1) out vec4 outAlbedo;
#else
/* RENDERTARGETS: 0 */
#endif
layout(location = 0) out vec4 outColor;

// Cleans the last noise out of soft shadow edges, leaves hard ones alone
float sunVisibility(ivec2 px, vec3 n) {
    vec4 c = texelFetch(colortex4, px, 0);
    float sum = c.w, total = 1.0;
    ivec2 limit = ivec2(viewWidth, viewHeight) - 1;
    for (int y = -2; y <= 2; y++) {
        for (int x = -2; x <= 2; x++) {
            vec4 s = texelFetch(colortex4, clamp(px + ivec2(x, y), ivec2(0), limit), 0);
            float dv = s.w - c.w;
            float w = exp(-dv * dv * 10.0 - float(x * x + y * y) * 0.2);
            if (abs(s.z - c.z) > 0.02 * c.z + 0.05 || dot(decodeNormal(s.xy), n) < 0.9) w = 0.0;
            sum += s.w * w;
            total += w;
        }
    }
    return sum / total;
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 base = texelFetch(colortex0, px, 0).rgb;
#ifdef VOXELRT_DLSS
    outAlbedo = vec4(base, 1.0);
    vec4 raw = texelFetch(colortex6, min(px / RT_STRIDE, textureSize(colortex6, 0) - 1), 0);
#endif
    if (depth >= 1.0) {
        outColor = vec4(skyRadiance(rayDir(uv)) + base, 1.0);
        return;
    }
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth(uv, depth), 1.0)).xyz;
    vec3 n = decodeNormal(texelFetch(colortex1, px, 0).xy);
    float emission = texelFetch(colortex2, px, 0).r;
#ifdef VOXELRT_DLSS
    vec3 light = raw.rgb;
    float sunSeen = max(raw.a - 1.0, 0.0);
#else
    vec3 light = texelFetch(colortex5, px, 0).rgb;
    float sunSeen = sunVisibility(px, n);
#endif
    light += 0.004 + nightVision * 0.4;
    float ndl = max(dot(n, lightDir()), 0.0);
    if (ndl > 0.0 && hasSkylight) light += lightRadiance() * ndl * sunSeen;
    light += emission * emission * LIGHT_STRENGTH * smoothstep(0.05, 0.6, lum(base));
    float dist = length(pos);
    outColor = vec4(applyFog(base * light, pos / dist, dist), 1.0);
}
