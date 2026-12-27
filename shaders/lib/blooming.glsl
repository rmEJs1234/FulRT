// One picture of the bloom chain out of the one before, LEVEL = which. For final*.csh
#include "/lib/common.glsl"
#include "/lib/bloom.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f) uniform image2D colorimg14;
#if LEVEL == 0
layout(std430, binding = 4) readonly buffer Eyes { vec4 eyes; };
uniform sampler2D colortex0;
const bool colortex0MipmapEnabled = true;
vec3 from(vec2 q, ivec4 place) { return max(textureLod(colortex0, q / vec2(place.zw), 1.0).rgb, vec3(0.0)); }
#else
uniform sampler2D colortex14;
vec3 from(vec2 q, ivec4 place) { return textureLod(colortex14, (vec2(place.xy) + clamp(q, vec2(0.5), vec2(place.zw) - 0.5)) / vec2(textureSize(colortex14, 0)), 0.0).rgb; }
#endif

void main() {
    ivec4 to = bloomPlace(LEVEL);
    ivec2 at = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(at, to.zw))) return;
#if LEVEL == 0
    ivec4 old = ivec4(0, 0, ivec2(viewWidth, viewHeight) / 2);
#else
    ivec4 old = bloomPlace(LEVEL - 1);
#endif
    vec2 q = (vec2(at) + 0.5) * vec2(old.zw) / vec2(to.zw);
    vec3 s[13];
    for (int i = 0; i < 9; i++) s[i] = from(q + vec2(i % 3 - 1, i / 3 - 1) * 2.0, old);
    for (int i = 0; i < 4; i++) s[9 + i] = from(q + vec2((i & 1) * 2 - 1, (i >> 1) * 2 - 1), old);
    // five overlapping squares, the one in the middle counts half
    vec3 group[5] = vec3[5]((s[9] + s[10] + s[11] + s[12]) * 0.25, (s[0] + s[1] + s[3] + s[4]) * 0.25, (s[1] + s[2] + s[4] + s[5]) * 0.25, (s[3] + s[4] + s[6] + s[7]) * 0.25, (s[4] + s[5] + s[7] + s[8]) * 0.25);
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 5; i++) {
        float w = i == 0 ? 0.5 : 0.125;
#if LEVEL == 0
        w /= 1.0 + 0.10 * lum(group[i]); // a spark must not become a blinking blob
#endif
        sum += vec4(group[i], 1.0) * w;
    }
    vec3 c = sum.rgb / sum.a;
#if LEVEL == 0
    float lamp = smoothstep(1.0, 3.0, max(c.r, max(c.g, c.b)) / (1.6 + 5.0 * clamp(eyes.a, 0.0, 4.0))); // how much it outshines the rest
    c = max(mix(vec3(lum(c)), c, 1.0 + 0.4 * lamp), 0.0) * mix(0.6, 4.2, lamp);
#endif
    imageStore(colorimg14, to.xy + at, vec4(any(isnan(c)) || any(isinf(c)) ? vec3(0.0) : c, 1.0));
}
