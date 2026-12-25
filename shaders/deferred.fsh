#version 430 compatibility
// Path traces indirect + block light through the voxel volume and accumulates it over time
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex3;
uniform sampler2D colortex4;
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA16F;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
*/
const bool colortex3Clear = false;
const bool colortex4Clear = false;
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
in vec2 uv;
/* RENDERTARGETS: 3,4 */
layout(location = 0) out vec4 outLight;    // rgb light, a history length
layout(location = 1) out vec4 outSurface;  // xyz normal, w distance (0 = sky)

vec3 tracePath(vec3 o, vec3 n, float skyVis) {
    vec3 total = sampleLights(o, n);
    vec3 through = vec3(1.0);
    for (int b = 0; b < RT_BOUNCES; b++) {
        vec3 dir = cosineDir(n);
        Hit h = trace(o, dir, 1e9, ivec3(-1));
        if (!h.hit) {
            total += through * skyRadiance(dir) * (dir.y < 0.0 ? 0.35 : 1.0) * skyVis;
            break;
        }
        if (isLava(h.data)) {
            total += through * emittedLight(h.data);
            break;
        }
        through *= voxelColor(h.data);
        o = h.pos;
        n = h.normal;
        total += through * (sampleSun(o, n) * skyVis + sampleLights(o, n));
    }
    return min(total, vec3(12.0));
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    float depth = texelFetch(depthtex0, px, 0).r;
    if (depth >= 1.0) {
        outLight = vec4(0.0);
        outSurface = vec4(0.0);
        return;
    }
    bool hand = depth < 0.56;
    vec4 g = texelFetch(colortex1, px, 0);
    vec3 n = decodeNormal(g.xy);
    vec2 lm = g.zw;
    vec3 view = viewFromDepth(uv, depth);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
    float dist = length(view);
    initRng(px);

    // Outside the volume (or fading towards its edge) fall back to vanilla light levels
    vec3 a = abs(pos) / vec3(VOL / 2);
    float edge = smoothstep(0.85, 0.97, max(a.x, max(a.y, a.z)));
    // Sky seen from places without skylight is just geometry missing from the volume
    float skyVis = hasSkylight ? smoothstep(0.0, 0.2, lm.y) : 1.0;
    vec3 light = vec3(0.0);
    if (edge < 1.0) {
        vec3 o = toVoxel(pos) + n * (0.01 + dist * 0.0005);
        for (int i = 0; i < RT_SPP; i++) light += tracePath(o, n, skyVis);
        light /= float(RT_SPP);
    }
    vec3 vanilla = skyRadiance(vec3(0.0, 1.0, 0.0)) * (hasSkylight ? lm.y * lm.y * 0.8 : 1.0)
        + vec3(1.0, 0.65, 0.35) * pow(lm.x, 4.0) * 1.5;
    light = mix(light, vanilla, edge);

    // Temporal accumulation with per-tap surface checks
    vec3 prevView = (gbufferPreviousModelView * vec4(pos + cameraPosition - previousCameraPosition, 1.0)).xyz;
    vec4 clip = gbufferPreviousProjection * vec4(prevView, 1.0);
    vec2 prevUv = hand ? uv : clip.xy / clip.w * 0.5 + 0.5;
    float prevDist = hand ? dist : length(prevView);
    vec4 hist = vec4(0.0);
    float weight = 0.0;
    if (clip.w > 0.0 && all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0)))) {
        vec2 q = prevUv * vec2(viewWidth, viewHeight) - 0.5;
        ivec2 base = ivec2(floor(q));
        vec2 f = q - vec2(base);
        ivec2 limit = ivec2(viewWidth, viewHeight) - 1;
        for (int i = 0; i < 4; i++) {
            ivec2 k = ivec2(i & 1, i >> 1);
            ivec2 c = clamp(base + k, ivec2(0), limit);
            vec4 s = texelFetch(colortex4, c, 0);
            float w = (k.x == 1 ? f.x : 1.0 - f.x) * (k.y == 1 ? f.y : 1.0 - f.y);
            float slope = max(abs(dot(n, view) / dist), 0.05);
            if (abs(s.w - prevDist) > 0.05 + 0.01 * prevDist / slope || dot(s.xyz, n) < 0.85) w = 0.0;
            hist += texelFetch(colortex3, c, 0) * w;
            weight += w;
        }
    }
    if (weight > 0.01) hist /= weight; else hist = vec4(0.0);
    if (any(isnan(hist)) || any(isinf(hist))) hist = vec4(0.0);
    if (any(isnan(light)) || any(isinf(light))) light = hist.rgb;
    float len = min(hist.a + 1.0, hand ? 8.0 : 48.0);
    outLight = vec4(mix(hist.rgb, light, 1.0 / len), len);
    outSurface = vec4(n, dist);
}
