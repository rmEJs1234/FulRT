#version 430 compatibility
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(std430, binding = 0) buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 4) buffer Eyes { vec4 eyes, eyesNext; float inWater, splash; }; // eyesNext is written by final.fsh, taken over between two frames
uniform int isEyeInWater;
uniform float frameTime;
void main() {
    eyes = eyesNext;
    float now = isEyeInWater == 1 ? 1.0 : 0.0; // splash: 1 the moment the camera goes into water or comes out, then fades
    splash = now != inWater ? 1.0 : splash * exp(-frameTime * 2.2);
    inWater = now;
    lightCount = 0u;
    triCount = 0u;
    nodeCount = 0u;
}