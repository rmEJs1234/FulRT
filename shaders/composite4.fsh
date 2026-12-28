#version 430 compatibility
// Temporal anti-aliasing: accumulates the jittered frames into a supersampled image.
// UPSCALER 1 and 2 do what AMD describes for the upscaler of FSR 3, written from scratch: new samples count by how close they
// are to the middle of the pixel, what was hidden a frame ago starts anew, and thin details are locked so they do not flicker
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
#if UPSCALER > 0
uniform sampler2D colortex15;
/*
const int colortex15Format = RGBA16F;
*/
const bool colortex15Clear = false;
/* RENDERTARGETS: 0,7,15 */
layout(location = 2) out vec4 outKept; // distance, how firmly the pixel is locked, brightness around it, how recently something moved here
#else
/* RENDERTARGETS: 0,7 */
#endif
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outHistory; // a: how much has been gathered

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

#if defined TAA && UPSCALER > 0
vec3 toY(vec3 c) { return vec3(dot(c, vec3(0.25, 0.5, 0.25)), 0.5 * (c.r - c.b), dot(c, vec3(-0.25, 0.5, -0.25))); }
vec3 fromY(vec3 c) { return vec3(c.x + c.y - c.z, c.x + c.z, c.x - c.y - c.z); }
#if UPSCALER == 2
#define TRUST(s) s.a
#else
#define TRUST(s) 1.0
#endif
float lanczos(float x) { x = min(abs(x), 2.0) * 3.14159265; return x < 1e-3 ? 1.0 : 2.0 * sin(x) * sin(x * 0.5) / (x * x); }

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec2 size = vec2(viewWidth, viewHeight);
    ivec2 limit = ivec2(size) - 1, front = px;
    float depth = 1.0;
    for (int i = 0; i < 9; i++) {
        ivec2 q = clamp(px + ivec2(i % 3, i / 3) - 1, ivec2(0), limit);
        float z = texelFetch(depthtex0, q, 0).r;
        if (z < depth) { depth = z; front = q; }
    }
    vec4 material = texelFetch(colortex2, px, 0);
    bool through = isGlass(material) || seesGround(material, rayDir(uv));
    if (through) { front = px; depth = texelFetch(depthtex1, px, 0).r; } // follow what is seen through it
    vec2 motion = vec2(0.0);
    float dist = 0.0, before = 0.0; // to the camera, now and a frame ago
    if (depth >= 0.56) { // the hand moves with the camera
        vec2 frontUv = (vec2(front) + 0.5) / size;
        vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth(frontUv, depth), 1.0)).xyz;
        if (depth < 1.0) pos += cameraPosition - previousCameraPosition - leafMovement(texelFetch(colortex2, front, 0));
        else if (texelFetch(colortex10, px / RT_STRIDE, 0).a < 0.9) pos = previousCloud(normalize(pos));
        dist = depth < 1.0 ? length(viewFromDepth(frontUv, depth)) : far * 4.0;
        before = depth < 1.0 ? length(pos) : far * 4.0;
        vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(pos, 1.0));
        motion = clip.xy / clip.w * 0.5 + 0.5 - (frontUv - taaJitter(frameCounter) * 0.5);
    }
    vec2 prevUv = uv + motion;
    float speed = length(motion * size), gathered = 0.0, lock = 0.0, around = 0.0, passed = 0.0;
    vec3 hist = vec3(0.0);
    if (all(greaterThan(prevUv, vec2(0.0))) && all(lessThan(prevUv, vec2(1.0)))) {
        vec4 there = textureGather(colortex15, prevUv, 0);
        // Something nearer was in front of it a frame ago, so there is nothing to go on with
        bool hidden = before - max(max(there.x, there.y), max(there.z, there.w)) > 0.15 + 0.06 * before;
        gathered = hidden ? 0.0 : textureLod(colortex7, prevUv, 0.0).a;
        if (!(gathered > 0.01 && gathered < 1e3)) gathered = 0.0;
        hist = toY(squash(sampleHistory(prevUv, size)));
        vec3 kept = textureLod(colortex15, prevUv, 0.0).gba;
        lock = kept.x;
        around = kept.y;
        passed = max(kept.z - 1.0 / 16.0, 0.0);
    }

    // This frame's samples, each where the camera's shift of this frame really put it
    float weight = 0.0, total = 0.0;
    vec2 shift = taaJitter(frameCounter) * 0.5 * size;
    vec3 now = vec3(0.0), lo = vec3(1e9), hi = vec3(-1e9), mean = vec3(0.0), sq = vec3(0.0);
    float light[9];
    for (int i = 0; i < 9; i++) {
        ivec2 q = clamp(px + ivec2(i % 3, i / 3) - 1, ivec2(0), limit);
        vec4 s = texelFetch(colortex0, q, 0);
        vec3 c = max(s.rgb, vec3(0.0));
        c = any(isnan(c)) || any(isinf(c)) ? vec3(0.0) : toY(squash(c));
        vec2 d = vec2(q - px) - shift;
        float w = lanczos(length(d)) * TRUST(s), near = exp(-dot(d, d) * 0.7);
        now += c * w;
        weight += w;
        lo = min(lo, c);
        hi = max(hi, c);
        mean += c * near;
        sq += c * c * near;
        total += near;
        light[i] = c.x;
    }
    mean /= total;
    vec3 dev = sqrt(max(sq / total - mean * mean, vec3(0.0))) * 1.25;
    now = weight > 0.02 ? clamp(now / weight, lo, hi) : mean;

    // A detail as thin as one sample: nothing but a line or a dot is like it. Its neighbours must not push it out of the past
    if (abs(around - mean.x) > 0.12 * max(around, mean.x) + 0.01) { lock = 0.0; passed = 1.0; } // the light changed
    lock = max(lock - 1.0 / 16.0, 0.0);
    if (TRUST(texelFetch(colortex0, px, 0)) > 0.5) {
        uint alike = 0u;
        float least = 1e9, most = 0.0, own = light[4];
        for (int i = 0; i < 9; i++) {
            if (max(light[i], own) < min(light[i], own) * 1.08 + 0.002) alike |= 1u << i;
            else { least = min(least, light[i]); most = max(most, light[i]); }
        }
        bool block = (alike & 0x1Bu) == 0x1Bu || (alike & 0x36u) == 0x36u || (alike & 0xD8u) == 0xD8u || (alike & 0x1B0u) == 0x1B0u;
        vec3 room = (hi - lo) * 0.1 + 0.003;
        bool fits = passed == 0.0 || lock > 0.0 || clamp(hist, lo - room, hi + room) == hist;
        if (!block && fits && (own > most || own < least)) lock = 1.0;
    }
    bool changes = isWater(material) || (!isLeaf(material) && material.b > 0.9); // waves and mobs move in ways nothing here knows of
    if (changes || depth < 0.56) lock = 0.0;

    float share = 1.0;
    if (gathered > 0.0) {
        hist = mix(clamp(hist, mean - dev, mean + dev), hist, lock * (1.0 - smoothstep(4.0, 16.0, speed)));
        gathered = min(gathered, mix(15.0, 6.0, clamp(speed * 0.1, 0.0, 1.0)) * (changes ? 0.5 : 1.0));
        share = clamp(weight, 0.0, 1.0);
        now = mix(hist, now, share / (gathered + share));
    }
    vec3 c = unsquash(max(fromY(now), vec3(0.0)));
    if (any(isnan(c)) || any(isinf(c))) c = vec3(0.0);
    outColor = vec4(c, 1.0);
    outHistory = vec4(c, gathered + share);
    outKept = vec4(dist, lock, mean.x, changes ? 1.0 : passed);
}
#else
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
#endif
