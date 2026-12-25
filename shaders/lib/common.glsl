#define RT_RENDER_SCALE 33 // [25 33 50 100]
#define TAA
#define RT_SPP 1 // [1 2 4 8]
#define RT_BOUNCES 2 // [1 2 3 4]
#define LIGHT_STRENGTH 7.0 // [2.0 3.5 5.0 7.0 10.0]
#define SUN_SOFTNESS 0.010 // [0.002 0.005 0.010 0.020 0.040]
#define EXPOSURE 1.0 // [0.5 0.7 0.85 1.0 1.2 1.5 2.0]
#define REFLECTIONS

const ivec3 VOL = ivec3(256, 128, 256);
const ivec3 GRID = ivec3(16, 8, 16);
const float LIGHT_RANGE = 24.0;
const uint MAX_LIGHTS = 4092u;
const uint MAX_TRIS = 1000000u;
const uint MAX_NODES = 2000000u;
const uint HAS_TRIS = 1u << 16; // faceTex: bits 0-5 opaque faces, 8-13 cutout faces

const float shadowDistance = 128.0;
const float shadowDistanceRenderMul = 1.0;
const int shadowMapResolution = 128; // the shadow pass only collects geometry, nothing is rasterised
const float sunPathRotation = -30.0;

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferPreviousModelView;
uniform mat4 gbufferPreviousProjection;
uniform mat4 shadowModelViewInverse;
uniform vec3 cameraPosition;
uniform vec3 previousCameraPosition;
uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform vec3 fogColor;
uniform float rainStrength;
uniform float viewWidth;
uniform float viewHeight;
uniform float far;
uniform float frameTimeCounter;
uniform float nightVision;
uniform float blindness;
uniform float darknessFactor;
uniform int frameCounter;
uniform int isEyeInWater;
uniform bool hasSkylight;

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 toLinear(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

// Player space (camera-relative, world axes) <-> voxel volume space
vec3 toVoxel(vec3 p) { return p + fract(cameraPosition) + vec3(VOL) * 0.5; }
vec3 fromVoxel(vec3 v) { return v - fract(cameraPosition) - vec3(VOL) * 0.5; }

// Surface word: entity(1) lit(1) lava(1) topFace(1) level(4) rgb8 (tint, or light colour when level > 0)
vec3 voxelColor(uint v) {
    return toLinear(vec3((v >> 16) & 255u, (v >> 8) & 255u, v & 255u) / 255.0);
}

vec2 rtSignNotZero(vec2 v) { return vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0); }
vec2 encodeNormal(vec3 n) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 e = n.z >= 0.0 ? n.xy : (1.0 - abs(n.yx)) * rtSignNotZero(n.xy);
    return e * 0.5 + 0.5;
}
vec3 decodeNormal(vec2 e) {
    e = e * 2.0 - 1.0;
    vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
    if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * rtSignNotZero(n.xy);
    return normalize(n);
}

// VOXELRT_DLSS is defined by the FulRT DLSS mod; DLSS goes down to a third of the resolution at most
#if RT_RENDER_SCALE == 25 && !defined VOXELRT_DLSS
#define RT_STRIDE 4
#elif RT_RENDER_SCALE <= 33
#define RT_STRIDE 3
#elif RT_RENDER_SCALE == 50
#define RT_STRIDE 2
#else
#define RT_STRIDE 1
#endif
// Full-resolution pixel that a low-resolution ray pixel stands for this frame; cycles through all of them
ivec2 rayPixel(ivec2 low) {
    int i = (frameCounter * (RT_STRIDE == 4 ? 7 : RT_STRIDE == 3 ? 5 : 3)) % (RT_STRIDE * RT_STRIDE);
    return min(low * RT_STRIDE + ivec2(i % RT_STRIDE, i / RT_STRIDE), ivec2(viewWidth, viewHeight) - 1);
}

// Sub-pixel camera offset in NDC (R2 sequence, 16 frames)
vec2 taaJitter(int frame) {
#if defined TAA || defined VOXELRT_DLSS
    float i = float((frame + 16) % 16) + 1.0;
    return (fract(vec2(0.7548777, 0.5698403) * i) - 0.5) * 2.0 / vec2(viewWidth, viewHeight);
#else
    return vec2(0.0);
#endif
}

vec3 viewFromDepth(vec2 uv, float depth) {
    uv -= taaJitter(frameCounter) * 0.5;
    if (depth < 0.56) depth = (depth - 0.5) / MC_HAND_DEPTH + 0.5;
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return p.xyz / p.w;
}
vec3 rayDir(vec2 uv) {
    uv -= taaJitter(frameCounter) * 0.5;
    vec4 p = gbufferProjectionInverse * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
    return mat3(gbufferModelViewInverse) * normalize(p.xyz / p.w);
}

vec3 sunDir() { return normalize(mat3(gbufferModelViewInverse) * sunPosition); }
vec3 lightDir() { return normalize(mat3(gbufferModelViewInverse) * shadowLightPosition); }

vec3 lightRadiance() {
    if (!hasSkylight) return vec3(0.0);
    float s = sunDir().y;
    vec3 day = mix(vec3(3.4, 1.4, 0.45), vec3(2.7, 2.4, 2.05), smoothstep(0.0, 0.4, s));
    vec3 c = s > 0.0 ? day : vec3(0.05, 0.08, 0.14);
    return c * smoothstep(0.0, 0.1, abs(s)) * (1.0 - 0.9 * rainStrength);
}

vec3 skyRadiance(vec3 d) {
    if (!hasSkylight) return toLinear(fogColor) * 0.6 + 0.03;
    vec3 sun = sunDir();
    float day = smoothstep(-0.12, 0.25, sun.y);
    vec3 zenith = mix(vec3(0.004, 0.007, 0.017), vec3(0.12, 0.28, 0.70), day);
    vec3 horizon = mix(vec3(0.010, 0.015, 0.028), vec3(0.50, 0.65, 0.88), day);
    float dusk = smoothstep(0.35, 0.0, abs(sun.y));
    horizon += vec3(1.0, 0.33, 0.07) * dusk * pow(dot(d, sun) * 0.5 + 0.5, 5.0);
    vec3 c = mix(horizon, zenith, 1.0 - exp(-4.0 * max(d.y, 0.0)));
    return mix(c, vec3(lum(c) * 0.6), rainStrength * 0.85);
}

vec3 applyFog(vec3 c, vec3 dir, float dist) {
    return mix(c, skyRadiance(vec3(dir.x, max(dir.y, 0.0), dir.z)), smoothstep(0.65, 1.0, dist / far));
}

uint rngState;
uint hash(uint v) { // PCG
    v = v * 747796405u + 2891336453u;
    v = ((v >> ((v >> 28) + 4u)) ^ v) * 277803737u;
    return (v >> 22) ^ v;
}
void initRng(ivec2 p) { rngState = hash(uint(p.x) + hash(uint(p.y) + hash(uint(frameCounter)))); }
float rand() {
    rngState = rngState * 747796405u + 2891336453u;
    uint w = ((rngState >> ((rngState >> 28) + 4u)) ^ rngState) * 277803737u;
    return float((w >> 22) ^ w) * (1.0 / 4294967296.0);
}
