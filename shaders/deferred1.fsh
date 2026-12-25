#version 430 compatibility
// Rebuilds full-resolution light from the low-resolution rays: surface-aware upsampling of this
// frame's samples, blended into a reprojected history. Also traces one full-resolution sun ray per pixel.
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
uniform sampler2D colortex6;
in vec2 uv;
/* RENDERTARGETS: 3,4 */
layout(location = 0) out vec4 outLight;    // rgb light, a history length
layout(location = 1) out vec4 outSurface;  // xy normal, z distance (0 = sky), w sun visibility

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float depth = texelFetch(depthtex0, px, 0).r;
    outLight = vec4(0.0);
    outSurface = vec4(0.0);
    if (depth >= 1.0) return;
    bool hand = depth < 0.56;
    vec2 size = vec2(viewWidth, viewHeight);
    ivec2 limit = ivec2(size) - 1;
    vec4 g = texelFetch(colortex1, px, 0);
    vec3 n = decodeNormal(g.xy);
    vec3 view = viewFromDepth(uv, depth);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
    float dist = length(view);

    vec4 now = vec4(0.0);
#if RT_STRIDE == 1
    now = texelFetch(colortex6, px, 0);
#else
    vec3 nView = mat3(gbufferModelView) * n;
    vec4 loose = vec4(0.0);
    ivec2 lowLimit = textureSize(colortex6, 0) - 1;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            ivec2 low = clamp(px / RT_STRIDE + ivec2(x, y), ivec2(0), lowLimit);
            ivec2 q = rayPixel(low);
            vec4 s = texelFetch(colortex6, low, 0);
            if (s.a <= 0.0) continue;
            vec2 d = vec2(q - px) / float(RT_STRIDE);
            float w = exp(-dot(d, d) * 2.0);
            loose += vec4(s.rgb, 1.0) * w * 1e-4;
            vec3 qv = viewFromDepth((vec2(q) + 0.5) / size, texelFetch(depthtex0, q, 0).r);
            w *= exp(-abs(dot(nView, qv - view)) / (0.02 + 0.004 * dist));
            w *= pow(max(dot(decodeNormal(texelFetch(colortex1, q, 0).xy), n), 0.0), 16.0);
            now += vec4(s.rgb, 1.0) * w;
        }
    }
    now += loose; // thin shapes with no matching neighbour still get a value
    now.rgb /= max(now.a, 1e-8);
#endif

    // Temporal accumulation with per-tap surface checks. History lives on last frame's jittered grid.
    vec3 prevView = (gbufferPreviousModelView * vec4(pos + cameraPosition - previousCameraPosition, 1.0)).xyz;
    vec4 clip = gbufferPreviousProjection * vec4(prevView, 1.0);
    vec2 prevUv = hand ? uv : (clip.xy / clip.w + taaJitter(frameCounter - 1)) * 0.5 + 0.5;
    float prevDist = hand ? dist : length(prevView);
    vec4 hist = vec4(0.0);
    float weight = 0.0;
    float histSun = 0.0;
    if (clip.w > 0.0 && all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0)))) {
        vec2 q = prevUv * size - 0.5;
        ivec2 base = ivec2(floor(q));
        vec2 f = q - vec2(base);
        float slope = max(abs(dot(n, pos) / dist), 0.05);
        for (int i = 0; i < 4; i++) {
            ivec2 k = ivec2(i & 1, i >> 1);
            ivec2 c = clamp(base + k, ivec2(0), limit);
            vec4 s = texelFetch(colortex4, c, 0);
            float w = (k.x == 1 ? f.x : 1.0 - f.x) * (k.y == 1 ? f.y : 1.0 - f.y);
            if (abs(s.z - prevDist) > 0.05 + 0.01 * prevDist / slope || dot(decodeNormal(s.xy), n) < 0.85) w = 0.0;
            histSun += s.w * w;
            hist += texelFetch(colortex3, c, 0) * w;
            weight += w;
        }
    }
    if (weight > 0.01) { hist /= weight; histSun /= weight; } else hist = vec4(0.0);
    if (any(isnan(hist)) || any(isinf(hist))) hist = vec4(0.0);
    float len = min(hist.a + 1.0, hand ? 8.0 : 48.0);
    outLight = now.a > 0.0 ? vec4(mix(hist.rgb, now.rgb, 1.0 / len), len) : hist;
    outLight.a = max(outLight.a, 1.0);

    float sun = 0.0;
    if (hasSkylight && dot(n, lightDir()) > 0.0) {
        initRng(px);
        vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS);
        vec3 a = abs(pos) / vec3(VOL / 2);
        // Past the traced volume skylight is the only hint left
        sun = max(a.x, max(a.y, a.z)) > 0.97 ? smoothstep(0.85, 0.95, g.w)
            : trace(toVoxel(pos) + n * (0.01 + dist * 0.0005), l, 1e9, ivec3(-1), hand).hit ? 0.0 : 1.0;
    }
    sun = mix(histSun, sun, 1.0 / min(outLight.a, 6.0));
    outSurface = vec4(encodeNormal(n), dist, sun);
}
