#version 430 compatibility
// Puts the pixels deferred8.fsh finished in a corner of the picture back in their places, before water, glass and particles are drawn over them
#include "/lib/common.glsl"
uniform sampler2D colortex0;
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    outColor = px == shadedPixel(px) ? texelFetch(colortex0, px / SHADE_STRIDE, 0) : vec4(0.0);
}
