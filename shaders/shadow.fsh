#version 430 compatibility
layout(location = 0) out vec4 outColor;
void main() { outColor = vec4(0.0); } // never runs: shadow.gsh emits no triangles