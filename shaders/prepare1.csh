#version 430 compatibility
// Fills the colour table. It drifts towards the look of this moment, so that no door, dive, biome or storm changes the colours at once
#include "/lib/common.glsl"
#include "/lib/room.glsl"
#include "/lib/grade.glsl"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 8) in;
const ivec3 workGroups = ivec3(4, 4, 4);
layout(rgba32f) uniform image3D lutImg; // with 16 bits the last steps would be too small to be stored
layout(std430, binding = 4) readonly buffer Eyes { vec4 eyes, eyesNext; float inWater, splash, boltHere, boltAge; vec4 bolt; uint cleared, fresh; };
const float DRIFT = 2.5; // seconds

void main() {
    vec3 c = vec3(gl_GlobalInvocationID) / 31.0, plain = clamp(mix(vec3(lum(c)), c, 1.10 - 0.36 * skyRain), 0.0, 1.0);
    ivec3 at = ivec3(gl_GlobalInvocationID);
    vec3 now = mix(plain, graded(c, lookNow()), COLOR_GRADE), warm = vec3(1.0 + 0.16 * WARMTH, 1.0 + 0.02 * WARMTH, 1.0 - 0.22 * WARMTH);
    now = max(mix(vec3(lum(now)), now, SATURATION), 0.0) * warm / lum(warm); // what the player asks for comes last
    now = clamp((now - 0.4) * CONTRAST + 0.4, 0.0, 1.0);
    vec3 old = imageLoad(lutImg, at).rgb;
    if (fresh == 0u && !any(isnan(old))) now = mix(old, now, 1.0 - exp(-frameTime / DRIFT));
    imageStore(lutImg, at, vec4(now, 1.0));
}
