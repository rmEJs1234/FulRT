#version 430 compatibility
#include "/lib/common.glsl"
uniform sampler2D colortex0;
in vec2 uv;
layout(location = 0) out vec4 outColor;

void main() {
    vec3 c = max(texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb, vec3(0.0)) * EXPOSURE * 0.6;
    c = clamp(c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0); // ACES fit
    c = pow(c, vec3(1.0 / 2.2));
    initRng(ivec2(gl_FragCoord.xy));
    outColor = vec4(c + (rand() - 0.5) / 255.0, 1.0);
}
