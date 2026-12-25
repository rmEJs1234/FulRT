#version 430 compatibility
// Traces mirror reflections for water, glass, metal and polished blocks at the ray render scale
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
/* RENDERTARGETS: 8 */
layout(location = 0) out vec4 outRefl;    // rgb, a = distance to what is mirrored (0 = not a mirror)

vec3 shadeHit(Hit h, float skyVis) {
    // Use the rendered pixel when the hit point is on screen: full texture detail for free
    vec3 p = fromVoxel(h.pos);
    vec4 view = gbufferModelView * vec4(p, 1.0);
    vec4 clip = gbufferProjection * view;
    vec2 hitUv = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
    if (clip.w > 0.0 && all(greaterThan(hitUv, vec2(0.0))) && all(lessThan(hitUv, vec2(1.0)))) {
#ifdef VOXELRT_DLSS // only the traced pixels hold finished light
        hitUv = (vec2(rayPixel(ivec2(hitUv * vec2(viewWidth, viewHeight)) / RT_STRIDE)) + 0.5) / vec2(viewWidth, viewHeight);
#endif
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
    ivec2 px = rayPixel(ivec2(gl_FragCoord.xy));
    outRefl = vec4(0.0);
#ifdef REFLECTIONS
    float depth = texelFetch(depthtex0, px, 0).r;
    if (depth >= 1.0 || texelFetch(colortex2, px, 0).g <= 0.01 || isEyeInWater != 0) return;
    initRng(px);
    vec4 g = texelFetch(colortex1, px, 0);
    vec3 n = decodeNormal(g.xy);
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth), 1.0)).xyz;
    vec3 v = normalize(pos);
    if (dot(n, v) > 0.0) n = -n;
    vec3 r = reflect(v, n);
    float skyVis = hasSkylight ? smoothstep(0.0, 0.2, g.w) : 1.0;
    vec3 o = toVoxel(pos) + n * 0.01;
    Hit h = trace(o, r, 1e9, ivec3(-1), depth < 0.56);
    outRefl = h.hit ? vec4(shadeHit(h, skyVis), length(h.pos - o) + 0.01) : vec4(skyRadiance(vec3(r.x, abs(r.y), r.z)) * skyVis, 500.0);
#endif
}