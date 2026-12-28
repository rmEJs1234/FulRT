#version 430 compatibility
// Only a quarter of the pixels have finished light, the others borrow it from those around them on the same surface. The texture is
// known at every pixel, so what they borrow is the light and not the colour: that is what an upscaler outside of the pack cannot do
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex5;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor; // a: how far composite4.fsh can rely on it

vec3 finished(ivec2 q) {
    vec3 c = max(texelFetch(colortex0, q / SHADE_STRIDE, 0).rgb, vec3(0.0));
    return any(isnan(c)) || any(isinf(c)) ? vec3(0.0) : c;
}
bool plain(float depth, vec4 material) { return depth < 1.0 && !isWater(material) && !isGlass(material); }

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy), home = shadedPixel(px), limit = ivec2(viewWidth, viewHeight) - 1;
    outColor = vec4(finished(home), 1.0);
    if (px == home) return;
    float depth = texelFetch(depthtex0, px, 0).r;
    vec4 material = texelFetch(colortex2, px, 0);
    bool solid = plain(depth, material);
    vec3 view = viewFromDepth(uvOf(px), depth), n = decodeNormal(texelFetch(colortex1, px, 0).xy), flat_ = mat3(gbufferModelView) * n, own = texelFetch(colortex5, px, 0).rgb;
    float dist = length(view), clear = depth < 1.0 ? 1.0 - fogAmount(dist) : 0.0;
    vec4 sum = vec4(0.0), any_ = vec4(0.0);
    for (int i = 0; i < 9; i++) {
        ivec2 q = home + (ivec2(i % 3, i / 3) - 1) * SHADE_STRIDE;
        if (q != clamp(q, ivec2(0), limit)) continue;
        vec2 d = vec2(q - px);
        float w = exp(-dot(d, d) * 0.5), there = texelFetch(depthtex0, q, 0).r;
        vec4 other = texelFetch(colortex2, q, 0);
        vec3 c = finished(q);
        any_ += vec4(c / (1.0 + lum(c)), 1.0) * w;
        if (plain(there, other) != solid || (there >= 1.0) != (depth >= 1.0) || (there < 0.56) != (depth < 0.56)) continue;
        if (solid) {
            w *= exp(-abs(dot(flat_, viewFromDepth(uvOf(q), there) - view)) / (0.02 + 0.004 * dist)) * pow(max(dot(decodeNormal(texelFetch(colortex1, q, 0).xy), n), 0.0), 8.0);
            c *= mix(vec3(1.0), clamp((own + 0.004) / (texelFetch(colortex5, q, 0).rgb + 0.004), 0.1, 10.0), clear);
        } else if (depth < 1.0) w *= exp(-abs(length(viewFromDepth(uvOf(q), there)) - dist) / (0.1 + 0.05 * dist));
        sum += vec4(c / (1.0 + lum(c)), 1.0) * w;
    }
    bool alone = sum.a < 1e-3;
    vec3 c = alone ? any_.rgb / any_.a : sum.rgb / sum.a;
    outColor = vec4(c / max(1.0 - lum(c), 1e-3), alone ? 0.05 : solid ? 0.6 : 0.2);
}
