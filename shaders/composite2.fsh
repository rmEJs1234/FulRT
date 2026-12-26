#version 430 compatibility
// Temporal anti-aliasing: accumulates the jittered frames into a supersampled image
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex0;
uniform sampler2D colortex2;
uniform sampler2D colortex7;
uniform sampler2D colortex10;
in vec2 uv;
/* RENDERTARGETS: 0,7 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outHistory;

vec3 squash(vec3 c) { return c / (1.0 + lum(c)); }
vec3 unsquash(vec3 c) { return c / max(1.0 - lum(c), 1e-3); }

// 9-tap Catmull-Rom, keeps the history sharp while it is resampled
vec3 sampleHistory(vec2 p, vec2 size) {
    vec2 c = floor(p * size - 0.5) + 0.5;
    vec2 f = p * size - c;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
    vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    vec2 w3 = f * f * (-0.5 + 0.5 * f);
    vec2 w2 = 1.0 - w0 - w1 - w3;
    vec2 w12 = w1 + w2;
    vec2 t0 = (c - 1.0) / size, t12 = (c + w2 / w12) / size, t3 = (c + 2.0) / size;
    vec3 r = texture(colortex7, vec2(t0.x, t0.y)).rgb * w0.x * w0.y + texture(colortex7, vec2(t12.x, t0.y)).rgb * w12.x * w0.y
        + texture(colortex7, vec2(t3.x, t0.y)).rgb * w3.x * w0.y + texture(colortex7, vec2(t0.x, t12.y)).rgb * w0.x * w12.y
        + texture(colortex7, vec2(t12.x, t12.y)).rgb * w12.x * w12.y + texture(colortex7, vec2(t3.x, t12.y)).rgb * w3.x * w12.y
        + texture(colortex7, vec2(t0.x, t3.y)).rgb * w0.x * w3.y + texture(colortex7, vec2(t12.x, t3.y)).rgb * w12.x * w3.y
        + texture(colortex7, vec2(t3.x, t3.y)).rgb * w3.x * w3.y;
    return max(r, vec3(0.0));
}

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    outColor = texelFetch(colortex0, px, 0);
    outHistory = outColor;
#ifdef TAA
    vec2 size = vec2(viewWidth, viewHeight);
    ivec2 limit = ivec2(size) - 1;
    vec3 now = squash(max(outColor.rgb, vec3(0.0)));
    vec3 mean = vec3(0.0), sq = vec3(0.0);
    float depth = 1.0;
    ivec2 front = px;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            ivec2 q = clamp(px + ivec2(x, y), ivec2(0), limit);
            vec3 c = squash(max(texelFetch(colortex0, q, 0).rgb, vec3(0.0)));
            mean += c;
            sq += c * c;
            float z = texelFetch(depthtex0, q, 0).r;
            if (z < depth) { depth = z; front = q; }
        }
    }
    vec4 material = texelFetch(colortex2, px, 0);
    if (isGlass(material) || (seesGround(material, rayDir(uv)))) { front = px; depth = texelFetch(depthtex1, px, 0).r; } // follow what is seen through it
    mean /= 9.0;
    vec3 dev = sqrt(max(sq / 9.0 - mean * mean, vec3(0.0))) * 1.25;

    vec2 motion = vec2(0.0);
    if (depth >= 0.56) { // the hand moves with the camera
        vec2 frontUv = (vec2(front) + 0.5) / size;
        vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth(frontUv, depth), 1.0)).xyz;
        if (depth < 1.0) pos += cameraPosition - previousCameraPosition - leafMovement(texelFetch(colortex2, front, 0));
        else if (texelFetch(colortex10, px / RT_STRIDE, 0).a < 0.9) pos = previousCloud(normalize(pos));
        vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(pos, 1.0));
        motion = clip.xy / clip.w * 0.5 + 0.5 - (frontUv - taaJitter(frameCounter) * 0.5);
    }
    vec2 prevUv = uv + motion;
    if (all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0)))) {
        vec3 hist = squash(sampleHistory(prevUv, size));
        hist = clamp(hist, mean - dev, mean + dev);
        float speed = length(motion * size);
        now = mix(hist, now, mix(0.06, 0.14, clamp(speed * 0.1, 0.0, 1.0)));
    }
    vec3 c = unsquash(now);
    if (any(isnan(c)) || any(isinf(c))) c = outColor.rgb;
    outColor = vec4(c, 1.0);
    outHistory = outColor;
#endif
}
