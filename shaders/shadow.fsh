#version 430 compatibility
// Only mobs and players get here, everything else stays in shadow.gsh
uniform sampler2D gtexture;
in vec2 gUv;
layout(location = 0) out vec4 outColor;
void main() {
    if (texture(gtexture, gUv).a < 0.1) discard;
    outColor = vec4(0.0);
}
