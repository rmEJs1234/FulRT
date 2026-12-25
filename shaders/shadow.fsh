#version 430 compatibility
uniform sampler2D gtexture;
in vec2 gUv;
in float gAlpha;
layout(location = 0) out vec4 outColor;
void main() {
    // separateAo puts AO in terrain alpha, so only the texture decides cutouts
    outColor = texture(gtexture, gUv);
    if (outColor.a < 0.1 || gAlpha <= 0.0) discard;
}
