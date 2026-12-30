#version 430 compatibility
layout(local_size_x = 1) in;
const ivec3 workGroups = ivec3(1, 1, 1);
layout(std430, binding = 0) buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 4) buffer Eyes { vec4 eyes, eyesNext; float inWater, splash, boltHere, boltAge; vec4 bolt; uint cleared, fresh; float focusNear; vec4 plants[1280]; float lit, gaze, glare; }; // eyesNext is written by final.fsh, taken over between two frames
layout(std430, binding = 6) buffer Stares { uint stareCount; float roomSeen, roomSoft; uint heartCount; };
uniform int isEyeInWater;
uniform sampler2D bloomTex;
uniform float frameTime;
uniform vec4 lightningBoltPosition; // from the camera, w = 0 without a bolt
uniform int frameCounter;
uniform vec3 cameraPosition, previousCameraPosition;
void main() {
    eyes = eyesNext;
    uint age = cleared - 0x5A17u; // frames since then, up to 60
    fresh = age <= 60u ? 0u : 1u; // new images hold garbage
    cleared = 0x5A17u + (fresh == 1u ? 0u : min(age + 1u, 60u));
    // lit: the light in the last picture. gaze: what the eyes are used to, in stops. glare: how many stops the picture is off
    float s = log2(lit > 0.002 ? min(lit, 4.0) : 0.002), dt = min(frameTime, 0.1);
    bool used = age == 60u && gaze > -20.0 && gaze < 20.0 && abs(glare) < 4.0;
    gaze = used ? mix(gaze, s, 1.0 - exp(-dt * (s > gaze ? 0.65 : 0.5))) : s; // getting used to the dark takes longer
    float off = s - gaze, want = clamp(sign(off) * max(abs(off) - 1.0, 0.0) * 0.8, -1.8, 2.3); // looking around in one place is less than that
    if (want > 0.0) want *= smoothstep(-4.5, -2.0, s); // a lamp at night does not blind
    float sun = texelFetch(bloomTex, textureSize(bloomTex, 0) - 1, 0).b;
    if (sun > 0.0 && sun <= 1.0) want -= 0.55 * sun;
    glare = used ? mix(glare, want, 1.0 - exp(-dt * 6.0)) : 0.0;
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