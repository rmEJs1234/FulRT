#version 430 compatibility
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(std430, binding = 0) buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 4) buffer Eyes { vec4 eyes, eyesNext; }; // written by final.fsh, taken over between two frames
void main() {
    eyes = eyesNext;
    lightCount = 0u;
    triCount = 0u;
    nodeCount = 0u;
}