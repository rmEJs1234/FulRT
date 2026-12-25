#include "/lib/common.glsl"
uniform sampler2D gtexture;
uniform float alphaTestRef;
uniform vec4 entityColor;
uniform int renderStage;
in vec2 uv;
in vec2 lm;
in vec4 color;
in vec3 normal;
in vec3 playerPos;
flat in int blockId;
flat in float emission;

#ifdef FORWARD
#include "/lib/trace.glsl"
#endif

#if defined SKY || defined COLOR_ONLY || (defined FORWARD && !defined WATER)
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
#else
/* RENDERTARGETS: 0,1,2 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNormal;
layout(location = 2) out vec4 outMaterial;
#define HAS_GBUFFER
#endif

vec3 waterNormal(vec2 p) {
    float t = frameTimeCounter;
    vec2 g = vec2(0.0);
    g += vec2(0.8, 0.6) * cos(dot(p, vec2(0.8, 0.6)) * 1.7 + t * 1.3);
    g += vec2(-0.6, 0.8) * cos(dot(p, vec2(-0.6, 0.8)) * 2.9 + t * 1.9) * 0.7;
    g += vec2(0.28, -0.96) * cos(dot(p, vec2(0.28, -0.96)) * 5.3 + t * 2.7) * 0.5;
    return normalize(vec3(g.x * 0.018, 1.0, g.y * 0.018));
}

void main() {
    vec4 c = color;
#ifndef UNTEXTURED
    c *= texture(gtexture, uv);
#endif
#ifdef ENTITY
    c.rgb = mix(c.rgb, entityColor.rgb, entityColor.a);
#endif
#ifdef SKY
#ifdef UNTEXTURED
    if (renderStage != MC_RENDER_STAGE_STARS) discard;
#endif
    outColor = vec4(toLinear(c.rgb) * 2.0, c.a);
    return;
#else
#ifndef COLOR_ONLY
    if (c.a < alphaTestRef) discard;
#endif
    vec3 albedo = toLinear(c.rgb);
    vec3 n = length(normal) > 0.1 ? normalize(normal) : vec3(0.0, 1.0, 0.0);
#endif

#ifdef COLOR_ONLY
    outColor = c;
#endif

#ifdef FORWARD
#ifdef WATER
    if (blockId == 1) {
        albedo = toLinear(color.rgb) * 0.25;
        c.a = 0.6;
        if (n.y > 0.5) n = waterNormal(playerPos.xz + cameraPosition.xz);
    }
#endif
    vec3 so = toVoxel(playerPos) + n * 0.02;
    float sunVis = hasSkylight && !trace(so, lightDir(), 1e9, ivec3(-1), false).hit ? 1.0 : 0.0;
    vec3 light = skyRadiance(vec3(0.0, 1.0, 0.0)) * (hasSkylight ? lm.y * lm.y : 1.0)
        + lightRadiance() * max(dot(n, lightDir()), 0.0) * sunVis
        + vec3(1.0, 0.65, 0.35) * pow(lm.x, 4.0) * 1.5 + 0.02 + nightVision * 0.4;
    float dist = length(playerPos);
    outColor = vec4(applyFog(albedo * (light + emission * LIGHT_STRENGTH), playerPos / dist, dist), c.a);
#elif !defined SKY && !defined COLOR_ONLY
    outColor = vec4(albedo, c.a);
#endif

#ifdef HAS_GBUFFER
    float glow = emission;
#ifdef GLOW
    glow = 1.0;
#endif
    float f0 = 0.0;
#ifdef WATER
    f0 = blockId == 1 ? 0.02 : 0.04;
#else
    if (blockId == 30) f0 = 0.5;
    if (blockId == 31) f0 = 0.05;
#endif
    outNormal = vec4(encodeNormal(n), lm);
#ifdef ENTITY
    outMaterial = vec4(glow, f0, 1.0, 1.0); // b: moves on its own
#else
    outMaterial = vec4(glow, f0, 0.0, 1.0);
#endif
#endif
}
