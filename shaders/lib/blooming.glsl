// One picture of the bloom chain out of the one before, LEVEL = which. For final*.csh
#include "/lib/common.glsl"
#include "/lib/bloom.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f) uniform image2D bloomImg;
#if LEVEL == 0
layout(std430, binding = 4) readonly buffer Eyes { vec4 eyes; };
uniform sampler2D colortex0;
uniform sampler2D depthtex1;
const bool colortex0MipmapEnabled = true;
vec4 from(vec2 q, ivec4 place) {
    vec3 c = max(textureLod(colortex0, q / vec2(place.zw), 1.0).rgb, vec3(0.0));
    float sun = isEyeInWater == 0 && hasSkylight && !inEnd && dot(rayDir(q / vec2(place.zw)), sunDir()) > 0.9990 ? clamp((lum(c) - 5.0) / 15.0, 0.0, 1.0) : 0.0; // how much of the disc is seen here
    if (sun > 0.0 && all(lessThan(textureGather(depthtex1, q / vec2(place.zw)), vec4(1.0)))) sun = 0.0; // a lamp in front of it is no sun
    float lamp = smoothstep(1.0, 3.0, max(c.r, max(c.g, c.b)) / (1.6 + 5.0 * clamp(eyes.a, 0.0, 4.0))); // how much it outshines the rest
    return vec4(max(mix(vec3(lum(c)), c, 1.0 + 0.4 * lamp), 0.0) * mix(0.6, 4.2, lamp), sun);
}
#else
uniform sampler2D bloomTex;
vec4 from(vec2 q, ivec4 place) { return textureLod(bloomTex, (vec2(place.xy) + clamp(q, vec2(0.5), vec2(place.zw) - 0.5)) / vec2(textureSize(bloomTex, 0)), 0.0); }
#endif

void main() {
    ivec4 to = bloomPlace(LEVEL);
#if LEVEL == 1
    if (gl_GlobalInvocationID.xy == uvec2(0)) {
        ivec4 fine = bloomPlace(0);
        vec4 clip = gbufferProjection * vec4(normalize(sunPosition), 1.0);
        vec2 sun = clip.w > 0.0 ? (clip.xy / clip.w * 0.5 + 0.5) * vec2(fine.zw) : vec2(-1e4);
        float r = 0.0087 * gbufferProjection[1][1] * float(fine.w); // of the disc
        vec3 seen = vec3(0.0);
        for (int y = -10; y <= 10; y++) for (int x = -10; x <= 10; x++) {
            vec2 q = sun + vec2(x, y) * r * 0.15;
            if (all(equal(q, clamp(q, vec2(0.5), vec2(fine.zw) - 0.5)))) seen += vec3(q / vec2(fine.zw), 1.0) * from(q, fine).a;
        }
        float part = clamp(seen.z * 0.0225 / 3.1416, 0.0, 1.0), old = texelFetch(bloomTex, textureSize(bloomTex, 0) - 1, 0).b;
        float calm = part > 0.0 && old >= 0.0 && old <= 1.0 ? mix(old, part, 1.0 - exp(-frameTime * 25.0)) : part; // leaves in front of it must not make it flicker. Gone is gone at once
        imageStore(bloomImg, textureSize(bloomTex, 0) - 1, vec4(seen.xy / max(seen.z, 1e-3), calm, min(calm / max(part, 1e-3), 2.0)));
    }
#endif
    ivec2 at = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(at, to.zw))) return;
#if LEVEL == 0
    ivec4 old = ivec4(0, 0, ivec2(viewWidth, viewHeight) / 2);
#else
    ivec4 old = bloomPlace(LEVEL - 1);
#endif
    vec2 q = (vec2(at) + 0.5) * vec2(old.zw) / vec2(to.zw);
    vec4 s[13];
    for (int i = 0; i < 9; i++) s[i] = from(q + vec2(i % 3 - 1, i / 3 - 1) * 2.0, old);
    for (int i = 0; i < 4; i++) s[9 + i] = from(q + vec2((i & 1) * 2 - 1, (i >> 1) * 2 - 1), old);
    // five overlapping squares, the one in the middle counts half
    vec4 group[5] = vec4[5]((s[9] + s[10] + s[11] + s[12]) * 0.25, (s[0] + s[1] + s[3] + s[4]) * 0.25, (s[1] + s[2] + s[4] + s[5]) * 0.25, (s[3] + s[4] + s[6] + s[7]) * 0.25, (s[4] + s[5] + s[7] + s[8]) * 0.25);
    vec4 sum = vec4(0.0);
    float sun = 0.0;
    for (int i = 0; i < 5; i++) {
        float w = i == 0 ? 0.5 : 0.125;
        sun += group[i].a * w; // all of it, however bright
#if LEVEL == 0
        w /= 1.0 + 0.10 * lum(group[i].rgb); // a spark must not become a blinking blob
#endif
        sum += vec4(group[i].rgb, 1.0) * w;
    }
    vec3 c = sum.rgb / sum.a;
    imageStore(bloomImg, to.xy + at, vec4(any(isnan(c)) || any(isinf(c)) ? vec3(0.0) : c, sun));
}
