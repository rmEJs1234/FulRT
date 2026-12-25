#version 430 compatibility
// Rebuilds full-resolution reflections from the low-resolution mirror rays, then medium fog
#include "/lib/common.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex8;
uniform sampler2D colortex9;
in vec2 uv;
/* RENDERTARGETS: 0,9 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outHistory; // rgb reflection, a = summed sample confidence

vec4 resolveReflection(ivec2 px, vec3 n, vec3 pos, float dist) {
    vec4 sum = vec4(0.0);
    vec3 mean = vec3(0.0), sq = vec3(0.0);
    float count = 0.0, best = 0.0, reach = 0.0;
    ivec2 lowLimit = textureSize(colortex8, 0) - 1;
    const int R = RT_STRIDE == 1 ? 0 : 1;
    for (int y = -R; y <= R; y++) {
        for (int x = -R; x <= R; x++) {
            ivec2 low = clamp(px / RT_STRIDE + ivec2(x, y), ivec2(0), lowLimit);
            ivec2 q = rayPixel(low);
            vec4 s = texelFetch(colortex8, low, 0);
            if (s.a <= 0.0) continue;
            vec2 d = vec2(q - px);
            float w = exp(-dot(d, d) * 1.5) + 1e-5;
            vec3 qp = (gbufferModelViewInverse * vec4(viewFromDepth((vec2(q) + 0.5) / vec2(viewWidth, viewHeight), texelFetch(depthtex0, q, 0).r), 1.0)).xyz;
            if (dot(decodeNormal(texelFetch(colortex1, q, 0).xy), n) < 0.97 || abs(dot(n, qp - pos)) > 0.05 + 0.01 * dist) w *= 1e-3;
            else { mean += s.rgb; sq += s.rgb * s.rgb; count += 1.0; best = max(best, w); }
            sum += vec4(s.rgb, 1.0) * w;
            reach += s.a * w;
        }
    }
    if (sum.a <= 0.0) return vec4(skyRadiance(reflect(pos / dist, n)), 0.0);
    vec3 now = sum.rgb / sum.a;
    if (count == 0.0) return vec4(now, 0.0);
    mean /= count;
    vec3 dev = sqrt(max(sq / count - mean * mean, vec3(0.0))) * 1.5;
    // What a mirror shows moves like an object that far behind its surface
    vec3 virtualPos = pos * (1.0 + reach / sum.a / dist) + cameraPosition - previousCameraPosition;
    vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(virtualPos, 1.0));
    vec2 prevUv = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
    vec4 hist = vec4(0.0);
    if (clip.w > 0.0 && all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0)))) hist = texture(colortex9, prevUv);
    if (!(hist.a > 0.01)) return vec4(now, best);
    float trust = min(hist.a, 6.0);
    return vec4(mix(clamp(hist.rgb, mean - dev, mean + dev), now, best / (trust + best)), trust + best);
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec3 color = texelFetch(colortex0, px, 0).rgb;
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 view = viewFromDepth(uv, depth);
    float dist = length(view);
    outHistory = vec4(0.0);
#ifdef REFLECTIONS
    float f0 = texelFetch(colortex2, px, 0).g;
    if (depth < 1.0 && f0 > 0.01 && isEyeInWater == 0) {
        vec3 n = decodeNormal(texelFetch(colortex1, px, 0).xy);
        vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
#ifdef VOXELRT_DLSS
        outHistory = texelFetch(colortex8, min(px / RT_STRIDE, textureSize(colortex8, 0) - 1), 0);
        if (outHistory.a <= 0.0) outHistory = vec4(skyRadiance(reflect(pos / dist, n)), 0.0);
#else
        outHistory = resolveReflection(px, n, pos, dist);
#endif
        float fresnel = f0 + (1.0 - f0) * pow(1.0 - min(abs(dot(n, pos / dist)), 1.0), 5.0);
        color = mix(color, outHistory.rgb, fresnel * (1.0 - smoothstep(0.65, 1.0, dist / far)));
    }
#endif
    if (isEyeInWater == 1) color = mix(vec3(0.01, 0.07, 0.10) * (0.1 + lum(skyRadiance(vec3(0.0, 1.0, 0.0)))), color, exp(-dist * 0.05));
    if (isEyeInWater == 2) color = mix(vec3(1.2, 0.25, 0.03), color, exp(-dist * 1.5));
    if (isEyeInWater == 3) color = mix(vec3(0.6, 0.75, 0.9), color, exp(-dist * 1.5));
    color *= mix(1.0, exp(-dist * 0.35), max(blindness, darknessFactor));
    outColor = vec4(color, 1.0);
}