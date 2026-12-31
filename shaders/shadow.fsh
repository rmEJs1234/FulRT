#version 430 compatibility
#include "/lib/common.glsl"
layout(location = 0) out vec4 outColor;
#ifdef RASTER
uniform sampler2D gtexture;
in vec2 at;
flat in vec4 dye;
void main() {
    outColor = vec4(dye.rgb, 1.0);
    if (dye.a <= 0.0) return;
    outColor = textureLod(gtexture, at, 0.0) * dye;
    if (outColor.a < 0.1) discard;
}
#else
void main() { outColor = vec4(0.0); } // never runs: shadow.gsh emits no triangles
#endif
