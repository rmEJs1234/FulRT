#version 430 compatibility
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(std430, binding = 0) buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 4) buffer Eyes { vec4 eyes, eyesNext; float inWater, splash, boltHere, boltAge; vec4 bolt; uint cleared, fresh; float focusNear, sunSeen; }; // eyesNext is written by final.fsh, taken over between two frames
layout(std430, binding = 6) buffer Stares { uint stareCount; float roomSeen, roomSoft; uint heartCount; };
uniform int isEyeInWater;
uniform float frameTime;
uniform vec4 lightningBoltPosition; // from the camera, w = 0 without a bolt
uniform int frameCounter;
uniform vec3 cameraPosition, previousCameraPosition;
void main() {
    eyes = eyesNext;
    fresh = cleared == 0x5A17u ? 0u : 1u; // new images hold garbage
    cleared = 0x5A17u;
    float now = isEyeInWater == 1 ? 1.0 : 0.0; // inWater follows within a second, splash swells and fades on the way
    inWater = fresh == 0u && inWater >= 0.0 && inWater <= 1.0 ? mix(inWater, now, 1.0 - exp(-frameTime * 3.0)) : now;
    if (abs(inWater - now) < 0.004) inWater = now;
    splash = 4.0 * inWater * (1.0 - inWater);
    bolt.xyz += previousCameraPosition - cameraPosition;
    boltAge = boltAge > 0.0 && boltAge < 2.0 ? boltAge + frameTime : 0.0;
    bool here = lightningBoltPosition.w > 0.5;
    if (here && (boltHere < 0.5 || distance(bolt.xyz, lightningBoltPosition.xyz) > 8.0)) {
        boltAge = max(frameTime, 0.001);
        bolt.w = float(frameCounter % 4096); // its shape
    }
    if (here) bolt.xyz = lightningBoltPosition.xyz;
    boltHere = here ? 1.0 : 0.0;
    stareCount = heartCount = 0u;
    lightCount = 0u;
    triCount = 8192u; // MOB_TRIS
    lights[4090] = lights[4091] = 0u;
    nodeCount = 0u;
}