#version 430 compatibility
// Traced mirror reflections for water, glass, metal and polished blocks, then medium fog
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
in vec2 uv;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

vec3 shadeHit(Hit h, float skyVis) {
    // Use the rendered pixel when the hit point is on screen: full texture detail for free
    vec3 p = fromVoxel(h.pos);
    vec4 view = gbufferModelView * vec4(p, 1.0);
    vec4 clip = gbufferProjection * view;
    vec2 hitUv = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
    if (clip.w > 0.0 && all(greaterThan(hitUv, vec2(0.0))) && all(lessThan(hitUv, vec2(1.0)))) {
        float seen = length(viewFromDepth(hitUv, texture(depthtex1, hitUv).r));
        if (abs(seen - length(view.xyz)) < 0.1 + 0.02 * seen) return texture(colortex0, hitUv).rgb;
    }
    vec3 light = skyRadiance(h.normal) * 0.5 * skyVis + sampleSun(h.pos, h.normal) * skyVis + 0.02;
    int base = gridBase(h.pos);
    if (base >= 0) {
        uint count = min(grid[base], 63u);
        for (uint i = 0u; i < count; i++) {
            ivec3 cell;
            float w = lightWeight(grid[base + 1 + int(i)], h.pos, h.normal, cell);
            if (w > 0.002) light += voxelColor(texelFetch(voxelTex, cell, 0).r) * w;
        }
    }
    vec3 albedo = hitAlbedo(h);
    return albedo * (light + (((h.data >> 24) & 15u) != 0u ? emittedLight(h.data) : vec3(0.0)));
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec3 color = texelFetch(colortex0, px, 0).rgb;
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 view = viewFromDepth(uv, depth);
    float dist = length(view);
#ifdef REFLECTIONS
    float f0 = texelFetch(colortex2, px, 0).g;
    if (depth < 1.0 && f0 > 0.01 && isEyeInWater == 0) {
        initRng(px);
        vec4 g = texelFetch(colortex1, px, 0);
        vec3 n = decodeNormal(g.xy);
        vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
        vec3 v = normalize(pos);
        if (dot(n, v) > 0.0) n = -n;
        vec3 r = reflect(v, n);
        float skyVis = hasSkylight ? smoothstep(0.0, 0.2, g.w) : 1.0;
        float fresnel = f0 + (1.0 - f0) * pow(1.0 - max(-dot(n, v), 0.0), 5.0);
        Hit h = trace(toVoxel(pos) + n * 0.01, r, 1e9, ivec3(-1), depth < 0.56);
        vec3 refl = h.hit ? shadeHit(h, skyVis) : skyRadiance(vec3(r.x, abs(r.y), r.z)) * skyVis;
        color = mix(color, refl, fresnel * (1.0 - smoothstep(0.65, 1.0, dist / far)));
    }
#endif
    if (isEyeInWater == 1) color = mix(vec3(0.01, 0.07, 0.10) * (0.1 + lum(skyRadiance(vec3(0.0, 1.0, 0.0)))), color, exp(-dist * 0.05));
    if (isEyeInWater == 2) color = mix(vec3(1.2, 0.25, 0.03), color, exp(-dist * 1.5));
    if (isEyeInWater == 3) color = mix(vec3(0.6, 0.75, 0.9), color, exp(-dist * 1.5));
    color *= mix(1.0, exp(-dist * 0.35), max(blindness, darknessFactor));
    outColor = vec4(color, 1.0);
}
