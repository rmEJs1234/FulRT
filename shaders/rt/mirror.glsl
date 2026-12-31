#version 460
#extension GL_EXT_ray_query : require
#define RT_CORES
#define VOXELRT_RT
#define VOXELRT_DLSS
#define MC_HAND_DEPTH 0.125
// Written by dlss-bridge/rtcore/build.py: the uniforms that rt/light.comp and rt/mirror.comp need, for their trip to Vulkan
struct Frame {
    mat4 gbufferModelViewInverse_;
    mat4 gbufferProjection_;
    mat4 gbufferProjectionInverse_;
    vec4 cameraPosition_;
    vec4 fogColor_;
    vec4 previousCameraPosition_;
    vec4 relativeEyePosition_;
    vec4 shadowLightPosition_;
    vec4 sunPosition_;
    ivec2 eyeBrightnessSmooth_;
    float cold_;
    float far_;
    int frameCounter_;
    float frameTime_;
    float frameTimeCounter_;
    int hasSkylight_;
    float inBasalt_;
    float inCrimson_;
    int inEnd_;
    int inNether_;
    float inSoul_;
    float inWarped_;
    int isEyeInWater_;
    int moonPhase_;
    float nightVision_;
    float rainHere_;
    float rainStrength_;
    float skyRain_;
    float thunderStrength_;
    float viewHeight_;
    float viewWidth_;
    ivec2 atlasSize;
};

layout(std430, binding = 8) readonly buffer Frames { Frame frame; uvec4 gathered[]; };
mat4 gbufferModelViewInverse = frame.gbufferModelViewInverse_;
mat4 gbufferProjection = frame.gbufferProjection_;
mat4 gbufferProjectionInverse = frame.gbufferProjectionInverse_;
vec3 cameraPosition = frame.cameraPosition_.xyz;
vec3 previousCameraPosition = frame.previousCameraPosition_.xyz;
vec3 sunPosition = frame.sunPosition_.xyz;
vec3 shadowLightPosition = frame.shadowLightPosition_.xyz;
vec3 fogColor = frame.fogColor_.xyz;
float rainStrength = frame.rainStrength_;
float skyRain = frame.skyRain_;
float cold = frame.cold_;
float rainHere = frame.rainHere_;
float viewWidth = frame.viewWidth_;
float viewHeight = frame.viewHeight_;
float far = frame.far_;
float frameTimeCounter = frame.frameTimeCounter_;
float frameTime = frame.frameTime_;
float nightVision = frame.nightVision_;
int frameCounter = frame.frameCounter_;
int isEyeInWater = frame.isEyeInWater_;
ivec2 eyeBrightnessSmooth = frame.eyeBrightnessSmooth_;
bool hasSkylight = (frame.hasSkylight_ != 0);
bool inEnd = (frame.inEnd_ != 0);
bool inNether = (frame.inNether_ != 0);
float inCrimson = frame.inCrimson_;
float inWarped = frame.inWarped_;
float inSoul = frame.inSoul_;
float inBasalt = frame.inBasalt_;
int moonPhase = frame.moonPhase_;
float thunderStrength = frame.thunderStrength_;
vec3 relativeEyePosition = frame.relativeEyePosition_.xyz;
// Vulkan, for the RT cores: what water, glass, metal and polished blocks mirror, mirrors in mirrors included, and what lies below water.
// The sky is left to composite.fsh. dlss-bridge/rtcore/build.py makes rt/mirror.glsl of it, the mod compiles that
#define RT_RENDER_SCALE 33 // [25 33 50 100]
#define TAA
#define UPSCALE_WITH 1 // [0 1 2] 0 = the own upscaler, 1 = DLSS, 2 = AMD FSR. Read by the FulRT DLSS mod from 1.1.4 on (2 from 1.2.0 on), without it the pack always takes the first
#define UPSCALER 2 // [0 1 2] only without the DLSS mod. 0 plain TAA, 1 and 2 work like FSR 3: 1 at full resolution, 2 finishes a quarter of the pixels each frame
#define RT_SPP 1 // [1 2 3 4 6 8]
#define RT_BOUNCES 2 // [1 2 3 4 5 6]
#define RAYTRACING // off: shadow map, light levels and what is on the screen, see lib/raster.glsl
#define REFLECTIONS
#define QUARTZ_MIRROR // smooth quartz blocks are mirrors
#define SELF_REFLECTION // mirrors show the player in first person as well
#define CLOUDS
#define LIGHT_SHAFTS
// Percent, 100 is how it is meant to look. makepack.py writes these together with the pages in shaders.properties and their names in lang
#define SET_LAMPS 100 // [10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float LIGHT_STRENGTH = 10.0 * 0.01 * float(SET_LAMPS);
#define SET_HAND 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float HAND_LIGHT = 1.0 * 0.01 * float(SET_HAND);
#define SET_EYES 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float EYE_LIGHT = 1.0 * 0.01 * float(SET_EYES);
#define SET_LAMP_HAZE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float LAMP_HAZE = 1.0 * 0.01 * float(SET_LAMP_HAZE);
#define SET_SUN 100 // [10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float SUN_LIGHT = 1.0 * 0.01 * float(SET_SUN);
#define SET_MOON 100 // [10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200 205 210 215 220 225 230 235 240 245 250 255 260 265 270 275 280 285 290 295 300]
const float MOON_LIGHT = 1.0 * 0.01 * float(SET_MOON);
#define SET_BOUNCE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float BOUNCE_LIGHT = 3.0 * 0.01 * float(SET_BOUNCE);
#define SET_SUN_SIZE 100 // [0 25 50 75 100 125 150 175 200 250 300 400 600 800]
const float SUN_SOFTNESS = 0.005 * 0.01 * float(SET_SUN_SIZE);
#define SET_SHAFTS 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float SHAFTS = 1.0 * 0.01 * float(SET_SHAFTS);
#define SET_EXPOSURE 100 // [30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200 205 210 215 220 225 230 235 240 245 250]
const float EXPOSURE = 1.0 * 0.01 * float(SET_EXPOSURE);
#define SET_ADAPT 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150]
const float ADAPT = 1.0 * 0.01 * float(SET_ADAPT);
#define SET_SATURATION 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float SATURATION = 1.0 * 0.01 * float(SET_SATURATION);
#define SET_CONTRAST 100 // [50 52 54 56 58 60 62 64 66 68 70 72 74 76 78 80 82 84 86 88 90 92 94 96 98 100 102 104 106 108 110 112 114 116 118 120 122 124 126 128 130 132 134 136 138 140 142 144 146 148 150]
const float CONTRAST = 1.0 * 0.01 * float(SET_CONTRAST);
#define SET_WARMTH 0 // [-100 -95 -90 -85 -80 -75 -70 -65 -60 -55 -50 -45 -40 -35 -30 -25 -20 -15 -10 -5 0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100]
const float WARMTH = 1.0 * 0.01 * float(SET_WARMTH);
#define SET_GRADE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100]
const float COLOR_GRADE = 1.0 * 0.01 * float(SET_GRADE);
#define SET_BLOOM 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float BLOOM = 0.18 * 0.01 * float(SET_BLOOM);
#define SET_SUN_GLARE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float SUN_GLARE = 1.0 * 0.01 * float(SET_SUN_GLARE);
#define SET_LENS_FLARE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float LENS_FLARE = 1.0 * 0.01 * float(SET_LENS_FLARE);
#define SET_FOCUS 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float FOCUS_BLUR = 1.0 * 0.01 * float(SET_FOCUS);
#define SET_MOTION_BLUR 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float MOTION_BLUR = 0.5 * 0.01 * float(SET_MOTION_BLUR);
#define SET_VIGNETTE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150]
const float VIGNETTE = 1.0 * 0.01 * float(SET_VIGNETTE);
#define SET_FRINGE 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float FRINGE = 1.0 * 0.01 * float(SET_FRINGE);
#define SET_HEAT 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float HEAT_HAZE = 1.0 * 0.01 * float(SET_HEAT);
#define SET_WET_LENS 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150]
const float WET_LENS = 1.0 * 0.01 * float(SET_WET_LENS);
#define SET_WAVES 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float WAVES = 1.0 * 0.01 * float(SET_WAVES);
#define SET_CLARITY 100 // [25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 160 170 180 190 200 210 220 230 240 250 260 270 280 290 300 310 320 330 340 350 360 370 380 390 400]
const float CLARITY = 1.0 * 0.01 * float(SET_CLARITY);
#define SET_GLITTER 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float SUN_GLITTER = 1.0 * 0.01 * float(SET_GLITTER);
#define SET_CAUSTICS 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float CAUSTICS = 1.0 * 0.01 * float(SET_CAUSTICS);
#define SET_CLOUD_AMOUNT 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float CLOUD_AMOUNT = 1.0 * 0.01 * float(SET_CLOUD_AMOUNT);
#define SET_AIR 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200 205 210 215 220 225 230 235 240 245 250 255 260 265 270 275 280 285 290 295 300]
const float AIR_HAZE = 1.0 * 0.01 * float(SET_AIR);
#define SET_MORNING_FOG 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float MORNING_FOG = 1.0 * 0.01 * float(SET_MORNING_FOG);
#define SET_STARS 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200 205 210 215 220 225 230 235 240 245 250 255 260 265 270 275 280 285 290 295 300]
const float STARS = 1.0 * 0.01 * float(SET_STARS);
#define SET_AURORA 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float AURORA = 1.0 * 0.01 * float(SET_AURORA);
#define SET_RAIN 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float RAIN_AMOUNT = 1.0 * 0.01 * float(SET_RAIN);
#define SET_RAIN_SEEN 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float RAIN_SEEN = 1.0 * 0.01 * float(SET_RAIN_SEEN);
#define SET_FLASH 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float LIGHTNING_FLASH = 1.0 * 0.01 * float(SET_FLASH);
#define SET_PUDDLES 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150]
const float PUDDLES = 1.0 * 0.01 * float(SET_PUDDLES);
#define SET_WIND 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float WIND = 1.0 * 0.01 * float(SET_WIND);
#define SET_SHARPNESS 100 // [0 5 10 15 20 25 30 35 40 45 50 55 60 65 70 75 80 85 90 95 100 105 110 115 120 125 130 135 140 145 150 155 160 165 170 175 180 185 190 195 200]
const float SHARPNESS = 0.5 * 0.01 * float(SET_SHARPNESS);

#ifndef RAYTRACING
#ifndef RT_CORES
#define RASTER
#undef VOXELRT_RT
#endif
#endif

const ivec3 VOL = ivec3(256, 128, 256);
const ivec3 GRID = ivec3(16, 8, 16);
const float LIGHT_RANGE = 24.0;
const int GRID_STRIDE = 256; // one word for the count, the rest lights
const uint MAX_LIGHTS = 4090u; // lights[4090] counts the pixels of skins, lights[4091] the triangles of mobs
const uint MOB_TRIS = 8192u; // the first places in the list of triangles are kept for them
const uint MAX_TRIS = 900000u;
const uint SKINS = MAX_TRIS * 10u, SKIN_ROOM = 1000000u; // the pixels of skins lie behind the triangles, in the same buffer
const uint MAX_NODES = 2000000u;
const uint HAS_TRIS = 1u << 16; // faceTex: bits 0-5 opaque faces, 8-13 cutout faces
const uint TINTED = 1u << 17; // a full block of coloured glass, its voxel holds the colour
const uint OWN = 1u << 28; // surface word of a mob: it is the player at the camera
const uint WATER_TOP = 1u << 18; // the surface of water is in here. Rays do not see it, only waterGlitter in deferred8.fsh looks for it
const uint SHINY = 7u << 19;     // blocks that mirror, block.properties number - 29. Only the RT cores look at it
const uint WATER_WORD = 7u << 29;     // surface word of water, only the RT cores know it
const uint GLASS = 3u << 29;  // surface word of coloured glass: both the lit and the lava bit

#ifdef VOXELRT_LAND
const float shadowDistance = 512.0; // the land map needs far chunks, the mod sends a few of them per frame. shadow.gsh takes only what is close into the volume
#else
const float shadowDistance = 128.0; // all of it would have to be drawn every frame
#endif
const float entityShadowDistanceMul = 0.25;
const float shadowDistanceRenderMul = 1.0;
#ifdef RASTER
const int shadowMapResolution = 3072;
#else
const int shadowMapResolution = 128; // the shadow pass only collects geometry, nothing is rasterised
#endif
const float sunPathRotation = -30.0;







































// block.properties number of a face. The water in a cauldron belongs to the block of metal, only the tint of the biome gives it away
int faceId(float entity, vec3 tint) {
    int id = int(entity + 0.5);
#ifndef QUARTZ_MIRROR
    if (id == 36) id = 33;
#endif
    return id == 32 && max(tint.r, max(tint.g, tint.b)) - min(tint.r, min(tint.g, tint.b)) > 0.05 ? 1 : id;
}
// Leaves and plants, which light shines through. Entities have 1.0 there and water its tint, but water has a g as well
bool isLeaf(vec4 material) { return material.g == 0.0 && material.b > 0.1 && material.b < 0.5; }

// How far the wind moved a leaf since the last frame, its r and a hold it (128 = still)
const float LEAF_SPEED = 0.04;
vec3 leafMovement(vec4 material) {
    return isLeaf(material) ? vec3(floor(material.r * 255.0 + 0.5) - 128.0, 0.0, floor(material.a * 255.0 + 0.5) - 128.0) / 127.0 * LEAF_SPEED : vec3(0.0);
}
// Eyes that shine and other glowing layers on mobs
bool isEyes(vec4 material) { return material.g == 0.0 && material.b > 0.9 && abs(material.a - 0.5) < 0.01; }
bool isMetal(vec4 material) { return material.g > 0.5 && material.a < 0.95; } // metal is never this smooth, that is the mirror: it shows nothing but what it mirrors
const float GLASS_F0 = 0.05; // only marks glass, see specularOf
bool isGlass(vec4 material) { return abs(material.g - GLASS_F0) < 0.003; }
// What coloured glass lets through: strong colours, and dark glass less of it. Kept in the free channels of the material, 4 bits each
vec3 glassDye(vec3 c) {
    float most = max(max(c.r, c.g), max(c.b, 0.002));
    return c / most * pow(most, 0.35);
}
vec2 packDye(vec3 c) { vec3 q = floor(sqrt(clamp(c, 0.0, 1.0)) * 15.0 + 0.5); return vec2(q.r * 16.0 + q.g, q.b) / 255.0; }
vec3 dyeOf(vec4 material) { uvec2 q = uvec2(material.rb * 255.0 + 0.5); vec3 c = vec3(q.x >> 4, q.x & 15u, q.y & 15u) / 15.0; return c * c; }
// The white streaks and the frame of plain glass, not something behind it
bool isPaint(vec4 material) { return uint(material.b * 255.0 + 0.5) > 15u; }
// Share of the light a solid surface mirrors
vec3 specularOf(vec4 material, vec3 albedo, float facing) {
    vec3 f0 = isMetal(material) ? albedo : vec3(isGlass(material) ? 0.09 : material.g); // glass mirrors with its front and its back
    return f0 + (max(vec3(material.a), f0) - f0) * pow(1.0 - facing, 5.0);
}

// Light has a stronger colour than the pale glass it comes through. c: its strongest channel is 1
vec3 vivid(vec3 c) { float pale = min(c.r, min(c.g, c.b)); return pow(max(c, vec3(1e-4)), vec3(1.0 + 3.2 * pale * pale)); }
float glowOf(vec3 c) { return smoothstep(0.05, 0.6, max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.65 * max(c.r, max(c.g, c.b)))); } // the dark parts of a lamp do not shine, but blue and red ones do
float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 capped(vec3 c, float most) { return c * min(1.0, most / max(max(c.r, max(c.g, c.b)), 1e-6)); } // each colour for itself would turn torchlight green
vec3 toLinear(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

bool isEmber(vec3 c) { return c.r > 0.55 && c.r > c.g * 1.25 && c.r > c.b * 2.0; } // the eyes in the skin of a creaking
const float ORE_LEVEL = 3.0; // block light an ore gives off
// The mineral in an ore texture: coloured in grey stone, bright in netherrack
float oreSpeck(int id, vec3 albedo) {
    float most = max(albedo.r, max(albedo.g, albedo.b)), least = min(albedo.r, min(albedo.g, albedo.b));
    return id == 24 ? smoothstep(0.25, 0.50, (most - least) / max(most, 1e-3)) * smoothstep(0.06, 0.14, most) : smoothstep(0.08, 0.16, lum(albedo));
}

// Leaves and grass in autumn, red to yellow: 0..1. Neither blossoms, which are pink, nor redstone dust, which has no green at all
float autumn(vec3 c) { return smoothstep(1.3, 2.4, c.r / max(c.g, 1e-3)) * smoothstep(22.0, 16.0, c.r / max(c.g, 1e-3)) * smoothstep(1.25, 1.10, c.b / max(c.g, 1e-3)); }
vec3 faded(vec3 c, float much) { return mix(c, vec3(lum(c)) * vec3(1.12, 0.98, 0.72), 0.28 * much); }

// Player space (camera-relative, world axes) <-> voxel volume space
vec3 toVoxel(vec3 p) { return p + fract(cameraPosition) + vec3(VOL) * 0.5; }
vec3 fromVoxel(vec3 v) { return v - fract(cameraPosition) - vec3(VOL) * 0.5; }

// Surface word: entity(1) lit(1) lava(1) topFace(1) level(4) rgb8 (tint, or light colour when level > 0)
vec3 voxelColor(uint v) {
    return toLinear(vec3((v >> 16) & 255u, (v >> 8) & 255u, v & 255u) / 255.0);
}

const uint AFLAME = 1u << 28; // in the voxel word of a light that a body carries: fire, its place in 24 bits. Without: eyes, their place in 15 bits and colour in 9
// Colour of the light a lamp gives off
vec3 lampColor(uint v) {
    if (v >= 3u << 30) return (v & AFLAME) != 0u ? vec3(1.30, 0.42, 0.12) : toLinear(vec3((v >> 6) & 7u, (v >> 3) & 7u, v & 7u) / 7.0); // someone on fire, or eyes
    vec3 c = voxelColor(v);
    float warm = clamp((c.r - c.b) / max(c.r, 0.01), 0.0, 1.0);
    if (!hasSkylight) c = mix(c, lum(c) * vec3(1.28, 0.94, 0.72), 0.65 * warm * smoothstep(0.08, 0.22, c.g / max(c.r, 0.01))); // lava and fire, not what is red or violet
    return c * mix(1.0, 1.30, warm);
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

// One of the four pixels in each square of 2x2, another one every frame
ivec2 quarterPixel(ivec2 q) {
    int i = (frameCounter * 3) & 3;
    return min(q / 2 * 2 + ivec2(i & 1, (i >> 1) ^ (i & 1)), ivec2(viewWidth, viewHeight) - 1);
}

// VOXELRT_FSR is defined by the mod when AMD FSR rebuilds the picture
#if defined VOXELRT_FSR || defined TAA && UPSCALER == 2
#define QUARTER
#endif

// Not every pixel gets finished light when something rebuilds the picture afterwards. This is the one next to q that does
#if defined VOXELRT_DLSS
#define SPARSE
#define SHADE_STRIDE RT_STRIDE
ivec2 shadedPixel(ivec2 q) { return rayPixel(q / RT_STRIDE); }
#elif defined QUARTER
#define SPARSE
#define SHADE_STRIDE 2
ivec2 shadedPixel(ivec2 q) { return quarterPixel(q); }
#else
#define SHADE_STRIDE 1
ivec2 shadedPixel(ivec2 q) { return q; }
#endif

// To finish them, they stand close together in a corner of the picture, pixel q at q / SHADE_STRIDE. Where they belong,
// the GPU would work on all the others along with them, because it takes pixels in groups. False: not in that corner
bool fromCorner(inout ivec2 px) {
    if (any(greaterThanEqual(px * SHADE_STRIDE, ivec2(viewWidth, viewHeight)))) return false;
    px = shadedPixel(px * SHADE_STRIDE);
    return true;
}
vec2 uvOf(ivec2 px) { return (vec2(px) + 0.5) / vec2(viewWidth, viewHeight); }

ivec2 centerPixel(ivec2 low) { return min(low * RT_STRIDE + RT_STRIDE / 2, ivec2(viewWidth, viewHeight) - 1); }

// Sub-pixel camera offset in NDC (R2 sequence, 16 frames)
vec2 taaJitter(int frame) {
#if defined QUARTER && !defined VOXELRT_DLSS
    // A pixel is finished every fourth frame. The sequence below comes back to almost the same place after four, this one is
    // spread over the pixel both from one frame to the next and in steps of four
    int a = frame & 3, b = (frame >> 2) & 3, c = (a + b) & 3, d = (a + 2 * b) & 3;
    vec2 at = vec2(c >> 1, (c >> 1) ^ (c & 1)) * 0.5 + vec2(d >> 1, (d >> 1) ^ (d & 1)) * 0.25 + 0.125;
    return (at - 0.5) * 2.0 / vec2(viewWidth, viewHeight);
#elif defined TAA || defined VOXELRT_DLSS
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

const vec3 GALAXY = vec3(0.48027, 0.79043, -0.38018); // the light of the End comes from there, see endSky in lib/sky.glsl
vec3 sunDir() { if (inEnd) return GALAXY; return normalize(mat3(gbufferModelViewInverse) * sunPosition); }
float moonFull() { return 0.5 + 0.5 * cos(float(moonPhase) * 0.7853982); }
vec3 lightDir() { if (inEnd) return GALAXY; return normalize(mat3(gbufferModelViewInverse) * shadowLightPosition); }

vec3 lightRadiance() {
    if (!hasSkylight) return vec3(0.0);
    if (inEnd) return vec3(0.40, 0.41, 0.64);
    float s = sunDir().y;
    vec3 day = mix(vec3(2.5, 1.05, 0.32), mix(vec3(2.9, 2.38, 1.80), vec3(1.95, 1.86, 1.80), cold), smoothstep(0.0, 0.42, s));
    vec3 c = s > 0.0 ? day : vec3(0.300, 0.355, 0.490) * mix(0.45, 1.0, moonFull());
    c = mix(c, vec3(0.88, 1.00, 1.20) * lum(c), skyRain * 0.9);
    return c * smoothstep(0.0, 0.1, abs(s)) * (1.0 - 0.9 * skyRain) * (s > 0.0 ? SUN_LIGHT : MOON_LIGHT);
}

vec3 skyRadiance(vec3 d) {
    if (!hasSkylight) return toLinear(fogColor) * 0.6 + vec3(0.034, 0.026, 0.023);
    if (inEnd) return mix(vec3(0.004, 0.009, 0.030), vec3(0.010, 0.028, 0.078), exp(-3.2 * abs(d.y)));
    vec3 sun = sunDir();
    float day = smoothstep(-0.12, 0.25, sun.y);
    vec3 zenith = mix(vec3(0.002, 0.006, 0.028), mix(vec3(0.070, 0.19, 0.66), vec3(0.250, 0.320, 0.425), cold), day);
    vec3 horizon = mix(vec3(0.009, 0.015, 0.046), mix(vec3(0.47, 0.67, 1.06), vec3(0.66, 0.73, 0.80), cold), day);
    vec3 c = mix(horizon, zenith, 1.0 - exp(-5.5 * max(d.y, 0.0)));
    // Sunset: violet blue overhead, pink below it, orange along the horizon and gold around the sun
    float dusk = smoothstep(0.34, 0.13, sun.y) * smoothstep(-0.26, -0.06, sun.y);
    if (dusk > 0.0) {
        float up = max(d.y, 0.0), side = dot(d, sun) * 0.5 + 0.5, near = pow(side, 9.0), late = smoothstep(0.12, -0.10, sun.y);
        vec3 high = mix(mix(vec3(0.070, 0.090, 0.260), vec3(0.120, 0.080, 0.190), near), vec3(0.045, 0.055, 0.150), late);
        vec3 mid = mix(mix(vec3(0.210, 0.130, 0.240), vec3(0.560, 0.180, 0.130), near), mix(vec3(0.110, 0.090, 0.180), vec3(0.400, 0.120, 0.110), near), late);
        vec3 low = mix(mix(vec3(0.700, 0.240, 0.190), vec3(3.200, 0.600, 0.120), near), mix(vec3(0.300, 0.130, 0.170), vec3(2.200, 0.380, 0.070), near), late);
        float gold = 0.9 * smoothstep(0.04, 0.15, sun.y); // an hour after sunrise only the horizon is gold, the sky above is blue again
        high = mix(high, vec3(0.070, 0.120, 0.360), gold);
        mid = mix(mid, mix(vec3(0.150, 0.190, 0.380), vec3(0.260, 0.250, 0.330), near), gold);
        low = mix(low, mix(vec3(0.480, 0.360, 0.330), vec3(1.300, 0.760, 0.400), near), gold);
        c = mix(c, mix(mix(high, mid, exp(-3.0 * up)), low, exp(-mix(7.0, 11.0, gold) * up)), dusk);
    }
    return mix(c, vec3(0.81, 1.00, 1.38) * lum(c) * 0.80, skyRain * 0.9);
}

// Light from the sky on the ground: less blue than the sky looks, and more of it when the sun is low or it rains
vec3 skyFill(vec3 d) {
    vec3 c = skyRadiance(d);
    float s = sunDir().y;
    float low = smoothstep(0.40, 0.15, s) * smoothstep(-0.26, -0.06, s) * (1.0 - skyRain);
    return mix(vec3(lum(c)), c, mix(0.66, 0.38, smoothstep(0.12, 0.38, s)) * (1.0 - skyRain) + skyRain) * (1.1 + 0.35 * skyRain) * mix(vec3(1.0), vec3(2.9, 2.3, 1.7), low);
}

// The air of the Nether: smoke that gets thicker and glows over the lava sea, in the colours of the land. a = how much of it is in the way
vec3 ofLand(vec3 wastes, vec3 crimson, vec3 warped, vec3 soul, vec3 basalt) {
    return wastes * max(1.0 - inCrimson - inWarped - inSoul - inBasalt, 0.0) + crimson * inCrimson + warped * inWarped + soul * inSoul + basalt * inBasalt;
}
float indoors = 0.0; // how much of the look is inside of a house, see lib/indoors.glsl
float airFrom = 10.0; // where it starts. Closed in, only behind everything that is dark there, see lib/room.glsl
vec4 netherAir(vec3 dir, float dist) {
    const float SEA = 31.0, THICK = 16.0;
    float reach = min(max(dist - airFrom, 0.0), 400.0), rise = dir.y / THICK, x = clamp(rise * reach, -max(cameraPosition.y - SEA, 0.0) / THICK - 0.3, 30.0);
    float low = exp(-max(cameraPosition.y - SEA, 0.0) / THICK) * (abs(x) > 1e-3 ? (1.0 - exp(-x)) / x : 1.0) * reach * 0.0075, high = reach * 0.0060; // how much of either is in the way
    vec3 smoke = ofLand(vec3(0.080, 0.030, 0.016), vec3(0.052, 0.019, 0.023), vec3(0.018, 0.046, 0.050), vec3(0.014, 0.042, 0.056), vec3(0.054, 0.045, 0.043));
    vec3 glow = ofLand(vec3(0.360, 0.128, 0.040), vec3(0.200, 0.064, 0.052), vec3(0.075, 0.130, 0.120), vec3(0.045, 0.120, 0.145), vec3(0.220, 0.130, 0.080));
    return vec4((smoke * mix(1.0, 0.45, smoothstep(0.0, 0.7, dir.y)) * high + glow * low) / max(high + low, 1e-4), 1.0 - exp(-high - low));
}

float falling() { return rainStrength * smoothstep(0.40, 0.80, skyRain); }

// The air itself turns distant things pale and blue, and hides where the world ends. Not from inside a cave, there it would glow
float airAmount(float dist) { dist = max(dist - indoors, 0.0); return isEyeInWater == 0 ? 1.0 - exp(-0.38 * (1.0 + 3.0 * cold) * AIR_HAZE * smoothstep(0.2, 0.8, float(eyeBrightnessSmooth.y) / 240.0) * dist * dist / (far * far)) : 0.0; }
float edgeAmount(float dist) { return smoothstep(0.74, 1.0, dist / far); }
float fogAmount(float dist) { return 1.0 - (1.0 - airAmount(dist)) * (1.0 - edgeAmount(dist)); }
// A low sun lights up the haze in front of it
vec3 goldenHaze(vec3 c, vec3 dir, float dist) {
    if (!hasSkylight || inEnd || isEyeInWater != 0) return c;
    vec3 sun = sunDir();
    float gold = pow(max(dot(dir, sun), 0.0), 5.0) * smoothstep(0.45, 0.10, sun.y) * smoothstep(-0.10, 0.04, sun.y) * (1.0 - skyRain) * smoothstep(0.2, 0.8, float(eyeBrightnessSmooth.y) / 240.0);
    return mix(c, vec3(1.35, 0.66, 0.24), gold * 0.6 * (1.0 - exp(-max(dist - indoors, 0.0) * 0.005)));
}
vec3 applyFog(vec3 c, vec3 dir, float dist) {
    if (inNether) {
        vec4 air = netherAir(dir, dist);
        return mix(c, air.rgb, max(air.a, edgeAmount(dist)));
    }
    c = mix(c, skyRadiance(vec3(dir.x, max(dir.y, 0.0), dir.z)) * (1.0 - 0.45 * skyRain), fogAmount(dist));
    return goldenHaze(c, dir, dist);
}

// Torches reach as far as LIGHT_RANGE, dim lights like glow lichen less
// Listed light: cell x8 y7 z8, level(4), moves(1). One that moves keeps its place inside the cell in the voxel's colour bits
// The top four bits say how far a flame has died down at the moment, 0 for lights that burn evenly
const uint MOVES = 1u << 27;
const uint BURNING = 3u << 30; // its voxel word, no block has both bits and a level
// No light has a level below 3 in the list, there 0 and 1 are lanterns and soul lanterns, 2 is lava
bool isLantern(uint l) { return ((l >> 23) & 15u) < 2u; }
float lightLevel(uint l) { uint v = (l >> 23) & 15u; return v == 0u || v == 2u ? 15.0 : v == 1u ? 10.0 : float(v); }
bool isLavaLight(uint l) { return ((l >> 23) & 15u) == 2u; }
const float LAVA_NEAR = 24.0; // lava further away than this only lights what a ray leads to it from
float lavaShare(vec3 voxel) { return smoothstep(LAVA_NEAR, LAVA_NEAR * 0.65, distance(voxel, fract(cameraPosition) + vec3(VOL) * 0.5)); }
float lightReach(uint l) { return isLavaLight(l) ? 20.0 : LIGHT_RANGE * min(lightLevel(l) / 14.0, 1.0); } // caves are full of lava, from afar it would only keep the rays busy

// Eyes shine in one direction, kept where a full block has the texture of its sides.
// 20 bits of direction, 8 for the fifth row of the pixels that shine, 3 for how many rows there are. The other rows are where a block has the texture of its top
uint packAim(vec3 d) { uvec2 q = uvec2(encodeNormal(d) * 1023.0 + 0.5); return (q.x << 10) | q.y; }
vec3 unpackAim(uint v) { return decodeNormal(vec2((v >> 10) & 1023u, v & 1023u) / 1023.0); }

float flicker(uint l) { return 1.0 - 0.14 * float(l >> 28) / 15.0; }

uint rngState;
uint hash(uint v) { // PCG
    v = v * 747796405u + 2891336453u;
    v = ((v >> ((v >> 28) + 4u)) ^ v) * 277803737u;
    return (v >> 22) ^ v;
}
void initRng(ivec2 p) { rngState = hash(uint(p.x) + hash(uint(p.y) + hash(uint(frameCounter)))); }
// Flames breathe slowly, each in its own rhythm
float flamePhase(ivec3 world) { return float(hash(uint(world.x) + hash(uint(world.y) + hash(uint(world.z)))) >> 20) * 0.0015339808; }
uint flameNow(float p) {
    float t = frameTimeCounter;
    return uint(clamp((0.5 + 0.24 * sin(t * 2.3 + p) + 0.16 * sin(t * 5.1 + p * 3.0) + 0.10 * sin(t * 8.7 + p * 5.0)) * 15.0 + 0.5, 1.0, 15.0));
}
// Open fire: how strong it burns at the moment, 0.45 to 1. Uneven like the real thing, never a jump
bool isStoveId(int id) { return id >= 64 && id <= 75; }
bool isFire(int id) { return isStoveId(id) || id == 27 || id == 28; }
float gust(float t) {
    int i = int(floor(t));
    float f = fract(t);
    return mix(float(hash(uint(i)) >> 20), float(hash(uint(i + 1)) >> 20), f * f * (3.0 - 2.0 * f)) / 4095.0;
}
float blaze(ivec3 world) {
    float t = frameTimeCounter + flamePhase(world) * 40.0;
    return mix(0.45, 1.0, smoothstep(0.05, 0.95, gust(t * 1.9) * 0.58 + gust(t * 4.1 + 1000.0) * 0.33 + gust(t * 8.7 + 2000.0) * 0.09));
}
// What of a picture is fire, not the stone, iron or wood around it
float fireShare(vec3 c) {
    float most = max(c.r, max(c.g, c.b)), pure = 1.0 - min(c.r, min(c.g, c.b)) / max(most, 1e-3);
    return (c.b > c.r ? smoothstep(0.18, 0.28, most) : smoothstep(0.36, 0.46, most)) * max(smoothstep(0.82, 0.92, pure), smoothstep(0.58, 0.74, most) * max(smoothstep(0.30, 0.45, pure), smoothstep(0.75, 0.90, most))); // sawn wood is as bright, but paler than flames of that brightness
}
// A furnace is a lamp with MOVES set but no body that carries it. The lowest two bits of its blue say where its fire looks out, those of its green what it is: 0 furnace, 1 blast furnace, 2 smoker
bool isStove(uint l, uint word) { return (l & MOVES) != 0u && word < BURNING; }
vec3 stoveWay(uint word) { return vec3[4](vec3(0.0, 0.0, -1.0), vec3(0.0, 0.0, 1.0), vec3(-1.0, 0.0, 0.0), vec3(1.0, 0.0, 0.0))[word & 3u]; }
vec3 stovePlace(uint word) { return stoveWay(word) * 0.46 + vec3(0.0, vec3(-0.25, -0.12, -0.30)[(word >> 8) & 3u], 0.0); } // from the middle of the block
float stoveLobe(uint word, vec3 v) { return 1.6 * smoothstep(0.0, 0.5, dot(normalize(v), stoveWay(word))); } // v = away from its fire
// Its light has the shape of the hole it comes out of: a wide one, three slits in a blast furnace, three flames in a smoker.
// shortcut: measured from the game's own pictures, resource packs that move the holes keep the light of these
float stoveShape(uint word, vec3 v) {
    vec3 way = stoveWay(word);
    uint kind = (word >> 8) & 3u;
    float ahead = max(dot(v, way), 0.0), shrink = 0.35 / (0.35 + ahead), x = dot(v, vec3(way.z, 0.0, -way.x)) * shrink; // where the light went through the front, seen from a point behind it
    float hole;
    if (kind == 0u) hole = 1.25 * smoothstep(0.42, 0.24, abs(x));
    else {
        vec3 at = kind == 1u ? vec3(-0.094, 0.031, 0.156) : vec3(-0.28, -0.03, 0.25), off = abs(vec3(x) - at);
        vec3 bars = kind == 1u ? smoothstep(vec3(0.062), vec3(0.018), off) : smoothstep(vec3(0.140), vec3(0.050), off);
        hole = (kind == 1u ? 2.2 : 1.5) * max(bars.x, max(bars.y, bars.z));
        if (kind == 1u) hole *= smoothstep(-0.19, -0.09, v.y * shrink); // they end above the ground
    }
    return stoveLobe(word, v) * mix(kind == 0u ? 0.35 : 0.22, 1.0, min(hole, 1.0)) * max(hole, 1.0);
}
vec3 flameSway(float p) {
    float t = frameTimeCounter;
    return vec3(sin(t * 2.1 + p) + 0.5 * sin(t * 4.7 + p * 3.0), 0.6 * sin(t * 3.3 + p * 2.0), sin(t * 2.6 + p * 4.0) + 0.5 * sin(t * 5.3 + p)) * 0.035;
}
float rand() {
    rngState = rngState * 747796405u + 2891336453u;
    uint w = ((rngState >> ((rngState >> 28) + 4u)) ^ rngState) * 277803737u;
    return float((w >> 22) ^ w) * (1.0 / 4294967296.0);
}

// 9-tap Catmull-Rom, keeps the history sharp while it is resampled
vec3 sampleHistory(sampler2D from, vec2 p, vec2 size) {
    vec2 c = floor(p * size - 0.5) + 0.5;
    vec2 f = p * size - c;
    vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
    vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    vec2 w3 = f * f * (-0.5 + 0.5 * f);
    vec2 w2 = 1.0 - w0 - w1 - w3;
    vec2 w12 = w1 + w2;
    vec2 t0 = (c - 1.0) / size, t12 = (c + w2 / w12) / size, t3 = (c + 2.0) / size;
    vec3 r = textureLod(from, vec2(t0.x, t0.y), 0.0).rgb * w0.x * w0.y + textureLod(from, vec2(t12.x, t0.y), 0.0).rgb * w12.x * w0.y
        + textureLod(from, vec2(t3.x, t0.y), 0.0).rgb * w3.x * w0.y + textureLod(from, vec2(t0.x, t12.y), 0.0).rgb * w0.x * w12.y
        + textureLod(from, vec2(t12.x, t12.y), 0.0).rgb * w12.x * w12.y + textureLod(from, vec2(t3.x, t12.y), 0.0).rgb * w3.x * w12.y
        + textureLod(from, vec2(t0.x, t3.y), 0.0).rgb * w0.x * w3.y + textureLod(from, vec2(t12.x, t3.y), 0.0).rgb * w12.x * w3.y
        + textureLod(from, vec2(t3.x, t3.y), 0.0).rgb * w3.x * w3.y;
    return max(r, vec3(0.0));
}

layout(std430, binding = 2) readonly buffer Triangles { uint tris[]; };
#ifndef RT_CORES








layout(std430, binding = 1) readonly buffer LightGrid { uint grid[]; };
layout(std430, binding = 3) readonly buffer Nodes { uint nodes[]; };
#endif

#ifdef NO_TINT // where only hit or miss counts. In final.fsh the unused colour even crashes NVIDIA's shader compiler (621.24)
#define DYE(c)
#else
#define DYE(c) tint *= c
#endif
const float EYES_OUT = 0.05;
vec3 lampAt = vec3(0.0); // where lampDark looks for bodies
#define ROUNDS(n) (n + min(frameCounter, 0))
vec3 tint = vec3(1.0); // what coloured glass left of the light, set by every trace()
// Light behind that glass. A lamp has little blue to let through, so part of its other light counts too: blue glass has to shine blue
vec3 dyed(vec3 light) {
    float most = max(tint.r, max(tint.g, tint.b)), least = min(tint.r, min(tint.g, tint.b));
    return mix(light, vec3(lum(light) + max(light.r, max(light.g, light.b))) * 0.5, 0.75 * (1.0 - least / max(most, 1e-4))) * tint;
}

// Pixel of a mob's texture at a place on one of its triangles, see bakeSkin in shadow.gsh. 0 = a hole
uint skinPixel(int t, vec2 b) {
    uint more = tris[t + 8];
    vec4 c = unpackUnorm4x8(tris[t + 7]);
    vec2 st = c.xy * (1.0 - b.x - b.y) + c.zw * b.x + unpackUnorm4x8(more).xy * b.y;
    ivec2 n = ivec2(more >> 16, more >> 21) & 31;
    ivec2 p = clamp(ivec2(st * vec2(n + 1)), ivec2(0), n);
    return tris[tris[t + 6] + uint(p.y * (n.x + 1) + p.x)];
}
uint skinned(uint word, uint pixel) { return (word & 0xff000000u) | (pixel & 0xffffffu); }

struct Hit { bool hit; vec3 pos; vec3 normal; uint data; ivec2 texel; };

#ifdef RT_CORES
// trace() answered by the RT cores (Vulkan only), the same as the walk through the volume in trace.glsl
layout(binding = 20) uniform accelerationStructureEXT world;
layout(std430, binding = 1) readonly buffer LightGrid { uint grid[]; };
layout(std430, binding = 9) readonly buffer Sides { uint lamps[65536]; uint sides[]; };
layout(std430, binding = 14) readonly buffer Atlas { uint atlas[]; };

uint texelAt(ivec2 t) { t = clamp(t, ivec2(0), frame.atlasSize - 1); return atlas[t.y * frame.atlasSize.x + t.x]; }
vec3 atlasColor(ivec2 t) { return unpackUnorm4x8(texelAt(t)).rgb; }
int lamp(ivec3 cell) {
    uint key = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | (1u << 31), at = hash(key);
    for (uint k = 0u; k < 64u; k++) {
        int slot = int((at + k) & 16383u) * 4;
        if (lamps[slot] == key) return slot;
        if (lamps[slot] == 0u) break;
    }
    return -1;
}
uint lampWord(ivec3 cell) { int l = lamp(cell); return l < 0 ? 0u : lamps[l + 1]; }
uint lampAim(ivec3 cell) { int l = lamp(cell); return l < 0 ? 0u : lamps[l + 2]; }
uint lampSlide(ivec3 cell) { int l = lamp(cell); return l < 0 ? 0u : lamps[l + 3]; }

const uint LOOSE = 0x800000u; // instances of plants, fences and mobs, the others are sections of blocks
ivec2 looseTexel(int t, vec2 b) {
    vec2 uv = unpackUnorm2x16(tris[t + 6]) * (1.0 - b.x - b.y) + unpackUnorm2x16(tris[t + 7]) * b.x + unpackUnorm2x16(tris[t + 8]) * b.y;
    return ivec2(uv * vec2(frame.atlasSize));
}
ivec2 sideTexel(int s, vec3 p) {
    uint tile = sides[s + 1], dir = sides[s + 2] & 7u;
    int axis = int(dir >> 1);
    vec3 l = clamp(p - floor(p - mix(vec3(0.0), vec3(float(dir & 1u) - 0.5), equal(ivec3(axis), ivec3(0, 1, 2)))), 0.0, 0.9999);
    vec2 st = axis == 0 ? vec2(l.z, 0.9999 - l.y) : axis == 1 ? l.xz : vec2(l.x, 0.9999 - l.y);
    int px = 1 << int((tile >> 26) & 15u);
    return ivec2(tile & 8191u, (tile >> 13) & 8191u) * 2 - px / 2 + ivec2(st * float(px));
}

rayQueryEXT q;
bool seeWater = false; // only mirrors do
uint shine = 0u;       // of the block that was hit: its block.properties number - 29, 0 = dull
Hit ask(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities, uint flags) {
    Hit h = Hit(false, o, vec3(0.0), 0u, ivec2(-1));
    tint = vec3(1.0);
    shine = 0u;
    if (any(lessThan(o, vec3(0.0))) || any(greaterThanEqual(o, vec3(VOL)))) return h;
    if (stopCell.x >= 0) { // up to where it enters the block of the lamp
        if (ivec3(floor(o)) == stopCell) return h;
        vec3 inv = 1.0 / mix(d, vec3(1e-9), equal(d, vec3(0.0))), a = (vec3(stopCell) - o) * inv, b = (vec3(stopCell) + 1.0 - o) * inv, near = min(a, b);
        float enter = max(near.x, max(near.y, near.z));
        tMax = min(tMax, enter - 0.0005);
        if (tMax <= 1e-4) return h;
    }
    int panes = 0;
    float paneAt[6];
    vec3 paneColor[6];
    rayQueryInitializeEXT(q, world, gl_RayFlagsCullBackFacingTrianglesEXT | flags, skipEntities ? 1u : 3u, o, 1e-4, d, tMax);
    while (rayQueryProceedEXT(q)) { // only what has holes or is glass comes by here
        uint index = rayQueryGetIntersectionInstanceCustomIndexEXT(q, false);
        int k = rayQueryGetIntersectionPrimitiveIndexEXT(q, false);
        float t = rayQueryGetIntersectionTEXT(q, false);
        uint word;
        ivec2 texel;
        if (index == LOOSE) {
            word = tris[k * 10 + 9];
            if ((word >> 31) != 0u) { // convert.comp puts what has holes of a mob next to the plants
                if (!skipEntities && skinPixel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, false)) != 0u) rayQueryConfirmIntersectionEXT(q);
                continue;
            }
            texel = looseTexel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, false));
        } else {
            int s = (int(index + rayQueryGetIntersectionInstanceShaderBindingTableRecordOffsetEXT(q, false)) + (k >> 1)) * 3;
            word = sides[s];
            if (word == WATER_WORD) {
                if (seeWater) rayQueryConfirmIntersectionEXT(q);
                continue;
            }
            texel = (word & GLASS) == GLASS ? ivec2(0) : sideTexel(s, o + d * t);
        }
        if ((word & GLASS) == GLASS) {
            if (panes < 6) { // a pane has two sides that a ray meets, of a whole block it only meets the one it comes in through
                paneAt[panes] = t;
                paneColor[panes++] = index == LOOSE ? sqrt(voxelColor(word)) : voxelColor(word);
            }
        } else if ((texelAt(texel) >> 24) >= 26u) rayQueryConfirmIntersectionEXT(q);
    }
    float t = 1e30;
    if (rayQueryGetIntersectionTypeEXT(q, true) != gl_RayQueryCommittedIntersectionNoneEXT) {
        t = rayQueryGetIntersectionTEXT(q, true);
        uint index = rayQueryGetIntersectionInstanceCustomIndexEXT(q, true);
        int k = rayQueryGetIntersectionPrimitiveIndexEXT(q, true);
        h.hit = true;
        if (index == LOOSE) {
            h.data = tris[k * 10 + 9];
            if ((h.data >> 31) != 0u) h.data = skinned(h.data, skinPixel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, true)));
            else h.texel = looseTexel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, true));
            vec2 h0 = unpackHalf2x16(tris[k * 10 + 3]), h1 = unpackHalf2x16(tris[k * 10 + 4]), h2 = unpackHalf2x16(tris[k * 10 + 5]);
            h.normal = normalize(cross(vec3(h0, h1.x), vec3(h1.y, h2)));
            if (dot(h.normal, d) > 0.0) h.normal = -h.normal;
        } else {
            uint holey = uint(rayQueryGetIntersectionGeometryIndexEXT(q, true));
            int s = (int(index + holey * rayQueryGetIntersectionInstanceShaderBindingTableRecordOffsetEXT(q, true)) + (k >> 1)) * 3;
            h.data = sides[s];
            h.texel = sideTexel(s, o + d * t);
            h.normal[(sides[s + 2] & 7u) >> 1] = (sides[s + 2] & 1u) != 0u ? 1.0 : -1.0;
            shine = sides[s + 2] >> 3;
        }
        h.pos = o + d * t + h.normal * 0.002;
    }
    for (int i = 0; i < panes; i++) if (paneAt[i] < t) tint *= paneColor[i];
    return h;
}
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) { return ask(o, d, tMax, stopCell, skipEntities, 0u); }
bool obstructed(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) { return ask(o, d, tMax, stopCell, skipEntities, gl_RayFlagsTerminateOnFirstHitEXT).hit; }
bool bodyBefore(vec3 o, vec3 d, float len) { // solid parts of bodies only
    rayQueryInitializeEXT(q, world, gl_RayFlagsCullBackFacingTrianglesEXT | gl_RayFlagsTerminateOnFirstHitEXT | gl_RayFlagsOpaqueEXT, 2u, o, 1e-4, d, len);
    while (rayQueryProceedEXT(q)) {}
    return rayQueryGetIntersectionTypeEXT(q, true) != gl_RayQueryCommittedIntersectionNoneEXT;
}

#else
// Atlas texel under a point on a full block face
ivec2 cubeTexel(ivec3 cell, vec3 p, int axis) {
    vec3 l = clamp(p - vec3(cell), 0.0, 0.9999);
    uint tile = axis == 1 ? texelFetch(uvTopTex, cell, 0).r : texelFetch(uvSideTex, cell, 0).r;
    if (axis != 1 && ((tile >> 30) & 1u) != 0u && (stoveWay(texelFetch(voxelTex, cell, 0).r) * (l - 0.5))[axis] <= 0.0) tile = texelFetch(uvTopTex, cell, 0).r;
    vec2 st = axis == 0 ? vec2(l.z, 0.9999 - l.y) : axis == 1 ? l.xz : vec2(l.x, 0.9999 - l.y);
    int px = 1 << int((tile >> 26) & 15u);
    return ivec2(tile & 8191u, (tile >> 13) & 8191u) * 2 - px / 2 + ivec2(st * float(px));
}

// For rays to a lamp, back to these after each: up to where bodies count, whether the ray goes on through them and only tells, whether they can hide the lamp from inside its block
float bodiesUntil = 1e9;
bool passBodies = false, metBody = false, bodiesHide = false;

// Closest triangle of one voxel's list
bool hitTriangles(ivec3 cell, vec3 o, vec3 d, float tMax, bool skipEntities, bool onlyEntities, inout Hit h) {
    bool found = false;
    uint node = texelFetch(headTex, cell, 0).r;
    for (int i = 0; i < 1024 && node != 0u; i++) {
        int t = int(nodes[(node - 1u) * 2u]) * 10;
        node = nodes[(node - 1u) * 2u + 1u];
        uint word = tris[t + 9];
        bool entity = (word >> 31) != 0u;
        if (entity ? skipEntities : onlyEntities) continue;
        vec2 h0 = unpackHalf2x16(tris[t + 3]), h1 = unpackHalf2x16(tris[t + 4]), h2 = unpackHalf2x16(tris[t + 5]);
        vec3 e1 = vec3(h0, h1.x), e2 = vec3(h1.y, h2);
        vec3 pv = cross(d, e2);
        float det = dot(e1, pv);
        if (abs(det) < 1e-9) continue;
        vec3 tv = o - vec3(uintBitsToFloat(tris[t]), uintBitsToFloat(tris[t + 1]), uintBitsToFloat(tris[t + 2]));
        float b1 = dot(tv, pv) / det;
        if (b1 < -1e-4 || b1 > 1.0001) continue;
        vec3 qv = cross(tv, e1);
        float b2 = dot(d, qv) / det;
        if (b2 < -1e-4 || b1 + b2 > 1.0001) continue;
        float dist = dot(e2, qv) / det;
        if (dist < 1e-4 || dist > tMax || (entity && dist > bodiesUntil)) continue;
        if (!entity && (word & GLASS) == GLASS) { // a pane: in through one side, out through the other
            DYE(sqrt(voxelColor(word)));
            continue;
        }
        ivec2 texel = ivec2(-1);
        if (entity) {
            uint pixel = skinPixel(t, vec2(b1, b2));
            if (pixel == 0u) continue;
            if (passBodies && !onlyEntities) {
                metBody = true;
                continue;
            }
            word = skinned(word, pixel);
        } else {
            vec2 uv = unpackUnorm2x16(tris[t + 6]) * (1.0 - b1 - b2) + unpackUnorm2x16(tris[t + 7]) * b1 + unpackUnorm2x16(tris[t + 8]) * b2;
            texel = ivec2(uv * vec2(textureSize(atlasTex, 0)));
            if (texelFetch(atlasTex, texel, 0).a < 0.1) continue;
        }
        tMax = dist;
        found = true;
        vec3 n = normalize(cross(e1, e2));
        if (dot(n, d) > 0.0) n = -n;
        h = Hit(true, o + d * dist + n * 0.002, n, word, texel);
    }
    return found;
}

#if defined RASTER && !defined KEEP_RAYS
// Stands in for trace() when ray tracing is off. Towards the sun the shadow map answers, upwards the map of the land.
// Everything else counts as open: what lamps and mirrors need comes from lib/onscreen.glsl
#ifndef LAND_GLSL
#define LAND_GLSL
// How high the land is, seen from above: 1024 x 1024 blocks that repeat over the world, and behind them the highest of every chunk
// A word is height + 2048 and above that when it was drawn, so newer ones win and nothing has to be cleared before
const int LAND = 4000000, LAND_CHUNKS = LAND + 1024 * 1024;
int landTurn(ivec2 block) { ivec2 c = (block >> 6) & 3; return c.x | (c.y << 2); } // see BoxCullerMixin in the mod
uint landAge(ivec2 block) { return uint((frameCounter + 8 - landTurn(block)) >> 4); }
int landAt(ivec2 block) { block &= 1023; return LAND + block.x + block.y * 1024; }
int landChunkAt(ivec2 block) { block = (block >> 4) & 63; return LAND_CHUNKS + block.x + block.y * 64; }
int landHeight(int at) { return int(nodes[at] & 4095u) - 2048; }
#endif

// Where something is on the shadow map, 0 to 1. p from the camera. Close things get most of the map. z grows by 1 in 512 blocks away from the sun
const float SUN_WIDE = 192.0, SUN_CENTRE = 0.15;
float sunPull(vec2 v) { return SUN_CENTRE + (1.0 - SUN_CENTRE) * length(v); }
vec3 sunMapAt(vec3 p) {
    vec3 l = lightDir(), x = normalize(cross(vec3(0.0, 0.0, 1.0), l)); // of its own, the light of the End does not come from where Iris thinks
    vec2 v = vec2(dot(p, x), dot(p, cross(l, x))) / SUN_WIDE;
    return vec3(v / sunPull(v), -dot(p, l) / 256.0) * 0.5 + 0.5;
}
// Size of one pixel of it, in blocks
float sunTexel(vec3 p) {
    vec3 l = lightDir();
    float pull = sunPull(vec2(length(p - l * dot(p, l)) / SUN_WIDE, 0.0));
    return SUN_WIDE * 2.0 / float(shadowMapResolution) * pull * pull / SUN_CENTRE;
}




Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) {
    Hit h = Hit(false, o, vec3(0.0, 1.0, 0.0), 0u, ivec2(0));
    tint = vec3(1.0);
    if (tMax < 40.0 || !hasSkylight) return h;
    vec3 p = fromVoxel(o), l = lightDir();
    if (dot(d, l) > 0.99) {
        vec3 e = d - l;
        float away = 0.0;
        p += l * (0.02 + sunTexel(p));
        for (int i = 0; i < 3; i++) { // how far is what stands in the way? The further, the softer the edge
            vec3 s = sunMapAt(p + e * float(i * 16 - 16));
            away = max(away, (s.z - textureLod(shadowtex1, s.xy, 0.0).r) * 512.0);
        }
        vec3 s = sunMapAt(p + e * away);
        s.xy += (vec2(rand(), rand()) - 0.5) * 1.4 / float(shadowMapResolution);
        if (any(lessThan(s, vec3(0.0))) || any(greaterThan(s, vec3(1.0)))) return h;
        float solid = textureLod(shadowtex1, s.xy, 0.0).r;
        if (s.z > solid) {
            h.hit = true;
            h.pos = o + d * (s.z - solid) * 512.0;
        } else if (s.z > textureLod(shadowtex0, s.xy, 0.0).r) DYE(toLinear(textureLod(shadowcolor0, s.xy, 0.0).rgb));
    } else if (d.y > 0.2) {
        vec3 w = p + cameraPosition;
        for (int i = 0; i < 7 && !h.hit; i++) {
            float t = float[7](0.0, 1.5, 3.0, 6.0, 12.0, 24.0, 48.0)[i];
            vec3 q = w + d * t;
            float top = float(landHeight(landAt(ivec2(floor(q.xz)))));
            if (q.y + 0.02 < top) {
                h.hit = true;
                h.pos = o + d * (t + max(top - q.y - 1.0, 0.0) / d.y);
            }
        }
    }
    return h;
}

#else
// Voxel DDA: full faces are tested on entry, triangle lists inside each voxel.
// `stopCell` ends the ray early without a hit (used for shadow rays towards a light).
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) {
    Hit h = Hit(false, o, vec3(0.0), 0u, ivec2(-1));
    tint = vec3(1.0);
    uint glass = 0u;
    ivec3 cell = ivec3(floor(o));
    if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) return h;
    ivec3 stepDir = ivec3(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1, d.z < 0.0 ? -1 : 1);
    vec3 inv = vec3(stepDir) / max(abs(d), vec3(1e-6));
    ivec3 ahead = max(stepDir, ivec3(0));
    uint faces = texelFetch(faceTex, cell, 0).r;
    int top = d.y > 0.0 ? int(texelFetch(brickTex, ivec3(0, 16, 0), 0).r) : 99;
    ivec3 brick = cell >> 3;
    if (brick.y >= top) return h;
    ivec3 small = cell >> ivec3(2, 1, 2), room = ivec3(3); // room = size of the empty box around the ray, as powers of two
    uint mask = 0u;
    if (texelFetch(brickTex, brick, 0).r != 0u) {
        mask = texelFetch(maskTex, small, 0).r;
        room = mask == 0u ? ivec3(2, 1, 2) : ivec3(0);
    }
    for (int i = 0; i < 384; i++) {
        bool last = cell == stopCell;
        if (last && (!bodiesHide || (faces & 0x3f3fu) != 0u)) return h;
        vec3 side = (vec3(((cell >> room) + ahead) << room) - o) * inv;
        float t = min(side.x, min(side.y, side.z));
        if ((faces & HAS_TRIS) != 0u && hitTriangles(cell, o, last ? normalize(lampAt) : d, last ? length(lampAt) : min(t + 0.001, tMax), skipEntities, last, h)) return h;
        if (last || t > tMax) return h;
        int axis = side.x < side.y && side.x < side.z ? 0 : side.y < side.z ? 1 : 2;
        if (room.x != 0) {
            ivec3 low = (cell >> room) << room, high = low + (ivec3(1) << room) - 1, next = clamp(ivec3(floor(o + d * t)), low, high);
            next[axis] = stepDir[axis] > 0 ? high[axis] : low[axis];
            // The light's own voxel is never in an empty box, so the jump cannot miss stopCell
            cell = next;
        }
        cell[axis] += stepDir[axis];
        if (cell[axis] < 0 || cell[axis] >= VOL[axis]) return h;
        if (small != cell >> ivec3(2, 1, 2)) {
            small = cell >> ivec3(2, 1, 2);
            if (brick != cell >> 3) {
                brick = cell >> 3;
                if (brick.y >= top) return h;
                room = texelFetch(brickTex, brick, 0).r == 0u ? ivec3(3) : ivec3(0);
            }
            if (room.x != 3) {
                mask = texelFetch(maskTex, small, 0).r;
                room = mask == 0u ? ivec3(2, 1, 2) : ivec3(0);
            }
        }
        if (room.x != 0 || (mask >> ((cell.x & 3) | ((cell.z & 3) << 2) | ((cell.y & 1) << 4)) & 1u) == 0u) { // nothing in there to look at
            faces = glass = 0u;
            continue;
        }
        faces = texelFetch(faceTex, cell, 0).r;
        if (cell == stopCell) continue; // a lamp is not in its own way
        if ((faces & TINTED) != 0u) { // blocks of one colour in a row dye only once, like one thick piece
            uint word = texelFetch(voxelTex, cell, 0).r;
            if (word != glass) { DYE(voxelColor(word)); }
            glass = word;
        } else glass = 0u;
        int face = axis * 2 + (stepDir[axis] < 0 ? 1 : 0);
        if ((faces & (257u << face)) != 0u) {
            ivec2 texel = cubeTexel(cell, o + d * t, axis);
            if ((faces & (1u << face)) != 0u || texelFetch(atlasTex, texel, 0).a >= 0.1) {
                vec3 n = vec3(0.0);
                n[axis] = -float(stepDir[axis]);
                return Hit(true, o + d * t + n * 0.002, n, texelFetch(voxelTex, cell, 0).r, texel);
            }
        }
    }
    return h;
}
#endif
bool obstructed(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) { return trace(o, d, tMax, stopCell, skipEntities).hit; }
vec3 atlasColor(ivec2 texel) { return texelFetch(atlasTex, texel, 0).rgb; }
uint lampWord(ivec3 cell) { return texelFetch(voxelTex, cell, 0).r; }
uint lampAim(ivec3 cell) { return texelFetch(uvSideTex, cell, 0).r; }
uint lampSlide(ivec3 cell) { return texelFetch(uvTopTex, cell, 0).r; }
#endif

bool isLeafBlock(Hit h) { return h.texel.x >= 0 && (h.data >> 31) != 0u; }
vec3 hitAlbedo(Hit h) {
    if (h.texel.x < 0) return voxelColor(h.data);
    vec3 c = toLinear(atlasColor(h.texel));
    if (((h.data >> 24) & 15u) != 0u) return c;
    vec3 tint = voxelColor(h.data);
    c *= tint;
    return faded(c, isLeafBlock(h) ? autumn(c) : autumn(tint));
}
vec3 randomSphere() {
    float z = rand() * 2.0 - 1.0;
    float a = rand() * 6.2831853;
    return vec3(sqrt(max(1.0 - z * z, 0.0)) * vec2(cos(a), sin(a)), z);
}
vec3 cosineDir(vec3 n) { return normalize(n * 1.001 + randomSphere()); }

// Something in the way of a light that a body carries. own = how close to it bodies do not count: one that burns is all around its light, eyes lie on the outside
bool blockedToBody(vec3 o, vec3 d, float len, float own) {
#ifndef RT_CORES
    bodiesUntil = len - own;
    bool dark = trace(o, d, len, ivec3(-1), false).hit;
    bodiesUntil = 1e9;
    return dark;
#else
    float far = max(len - own, 0.0);
    vec3 dye = vec3(1.0);
    if (far > 0.0) {
        if (obstructed(o, d, far, ivec3(-1), false)) return true;
        dye = tint;
    }
    bool hit = obstructed(o + d * far, d, len - far, ivec3(-1), true);
    tint *= dye;
    return hit;
#endif
}

vec3 lightPlace(ivec3 cell, uint word) {
    if (word < BURNING) return vec3(cell) + 0.5;
    return vec3(cell) + ((word & AFLAME) != 0u ? vec3((word >> 16) & 255u, (word >> 8) & 255u, word & 255u) / 255.0 : vec3((word >> 19) & 31u, (word >> 14) & 31u, (word >> 9) & 31u) / 31.0);
}
// Share of an eye light that goes towards v, seen from the eyes
float eyeShape(ivec3 cell, vec3 v) {
    uint side = lampAim(cell), top = lampSlide(cell);
    vec3 aim = unpackAim(side), right = normalize(cross(vec3(0.0, 1.0, 0.0), aim) + vec3(1e-5, 0.0, 0.0)), up = cross(aim, right);
    float ahead = dot(v, aim);
    if (ahead <= 0.0) return 0.0;
    vec2 q = vec2(dot(v, right), -dot(v, up)) / ((ahead + 0.05) * 0.125) + vec2(4.0, float(side >> 28 & 7u) * 0.5) - 0.5, f = smoothstep(0.22, 0.78, fract(q)); // one pixel is an eighth of the distance wide
    vec4 on = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        ivec2 p = ivec2(floor(q)) + ivec2(i & 1, i >> 1);
        if (p.x >= 0 && p.x < 8 && p.y >= 0 && p.y < 5) on[i] = float((p.y < 4 ? top >> (p.y * 8 + p.x) : side >> (20 + p.x)) & 1u);
    }
    return mix(mix(on.x, on.y, f.x), mix(on.z, on.w, f.x), f.y);
}
// A lantern shines through its four windows, the frame between them and the lid stay dark. v = away from its flame
float lanternShape(vec3 v) {
    vec2 a = abs(v.xz);
    float side = max(max(a.x, a.y), 1e-3), across = min(a.x, a.y) / side, rise = v.y / side;
    return 0.17 + 1.20 * smoothstep(0.84, 0.60, across) * smoothstep(1.00, 0.66, rise) * smoothstep(-1.25, -0.85, rise);
}
// The middle of a lamp in the ground is below the ground, so for what is above it the light comes from over it
float lightLift(uint l, ivec3 cell, vec3 p, vec3 n) {
    float above = p.y - float(cell.y);
    if (above < 0.55 || (l >> 27) != 0u || isLantern(l) || lightLevel(l) <= ORE_LEVEL || cell == ivec3(floor(p - n * 0.5))) return 0.0;
    return (n.y > 0.5 ? 1.0 : 0.65) * smoothstep(0.55, 0.98, above);
}
float lightWeight(uint l, vec3 p, vec3 n, out ivec3 cell) {
    cell = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
    bool moves = (l & MOVES) != 0u;
    float level = lightLevel(l) / 15.0;
    uint word = moves ? lampWord(cell) : 0u;
    vec3 d = lightPlace(cell, word) - p;
    bool stove = isStove(l, word);
    if (stove) d += stovePlace(word);
    if (isLantern(l)) d.y -= 0.25;
    float lift = lightLift(l, cell, p, n);
    d.y += lift;
    float d2 = dot(d, d);
    float reach = lightReach(l), window = max(1.0 - d2 / (reach * reach), 0.0);
    if (word >= BURNING && (word & AFLAME) == 0u) window *= mix(0.03, 0.80, eyeShape(cell, -d)) * sqrt(EYE_LIGHT); // and a little light beside it
    if (isLantern(l)) window *= sqrt(lanternShape(-d)); // it counts twice below
    if (stove) window *= sqrt(stoveShape(word, -d));
    if (lift > 0.0) window *= mix(1.0, n.y > 0.5 ? hasSkylight ? 0.65 : 0.45 : 0.8, min(lift * 1.55, 1.0)); // only its top shines there, and the Nether is red enough
    if (isLavaLight(l)) window *= sqrt((hasSkylight ? 0.35 : 0.2) * lavaShare(vec3(cell) + 0.5)); // there is mostly a lot of it
    return max(dot(n, d) / sqrt(d2 + 1e-4), moves && !stove && d2 < 1.2 ? 0.25 : 0.0) * level * level * window * window * LIGHT_STRENGTH / (d2 + 0.6) * flicker(l);
}

int gridBase(vec3 p) {
    ivec3 g = ivec3(floor(p)) >> 4;
    if (any(lessThan(g, ivec3(0))) || any(greaterThanEqual(g, GRID))) return -1;
    return (g.x + GRID.x * (g.y + GRID.y * g.z)) * GRID_STRIDE;
}

// To somewhere in the flame of a lamp
vec3 towardsLamp(ivec3 chosen, uint picked, uint word, vec3 p, vec3 n) {
    bool burning = word >= BURNING;
    vec3 off = (vec3(rand(), rand(), rand()) - 0.5) * (!burning ? 0.2 : (word & AFLAME) != 0u ? 0.4 : 0.1), d = lightPlace(chosen, word) + off - p; // the size of a flame: a bigger light has softer shadows
    if (isStove(picked, word)) d += stovePlace(word);
    if (isLantern(picked)) d.y -= 0.25;
    float lift = lightLift(picked, chosen, p, n);
    if (((word >> 28) & 1u) != 0u) { // its top is only drawn when no block is on it
        d.y += lift;
        if (isLavaLight(picked)) d.xz += (vec2(lampAim(chosen) & 255u, (lampAim(chosen) >> 8) & 255u) - 128.0) / 16.0 * min(lift * 2.0, 1.0); // see shadowcomp.csh
    }
    if ((picked >> 28) != 0u && !burning) d += flameSway(flamePhase(chosen + ivec3(floor(cameraPosition)))); // and the shadows move with it
    lampAt = d - off * 0.7;
    return d;
}

// A pool of lava is bigger than a body, only a single block of it can be covered. The portal in the End is a body itself
bool canHide(uint l, ivec3 cell, uint word) { return isLavaLight(l) ? (lampAim(cell) & 0xffffu) == 0x8080u : (word & 0xffffffu) != 0x9e99ffu; }
#ifdef RT_CORES
bool lampDark(vec3 p, vec3 way, float len, ivec3 cell, uint l, uint word) { return obstructed(p, way, len, cell, false) || (canHide(l, cell, word) && (bodyBefore(p, way, max(len - 0.9, 0.01)) || bodyBefore(p, normalize(lampAt), length(lampAt)))); }
#else
bool lampDark(vec3 p, vec3 way, float len, ivec3 cell, uint l, uint word) {
    bodiesHide = canHide(l, cell, word);
    bool dark = trace(p, way, len, cell, false).hit;
    bodiesHide = false;
    return dark;
}
bool splitBodies = false, bodyInWay = false; // sampleLights: leave bodies out and only tell that one is there, see bodyShade
// Light of the lamps around that only a body keeps away. Always the same few lamps, so it hardly has noise
vec3 bodyShade(vec3 p, vec3 n) {
    int base = gridBase(p);
    if (base < 0) return vec3(0.0);
    uint count = min(grid[base] & 255u, 64u), picked[3] = uint[3](0u, 0u, 0u);
    vec3 most = vec3(0.0), sum = vec3(0.0); // shortcut: the three strongest lamps, a shadow from a fourth one is too faint to miss
    ivec3 cells[3];
    for (uint i = 0u; i < count; i++) {
        ivec3 cell;
        uint l = grid[base + 1 + int(i)];
        float w = lightWeight(l, p, n, cell);
        int at = w > most.x ? 0 : w > most.y ? 1 : w > most.z ? 2 : 3;
        for (int k = 2; k > at; k--) { most[k] = most[k - 1]; picked[k] = picked[k - 1]; cells[k] = cells[k - 1]; }
        if (at < 3) { most[at] = w; picked[at] = l; cells[at] = cell; }
    }
    for (int k = 0; k < 3; k++) {
        if (most[k] <= most.x * 0.05) break;
        uint word = lampWord(cells[k]);
        if (word >= BURNING) continue;
        vec3 d = towardsLamp(cells[k], picked[k], word, p, n);
        float len = length(d);
        passBodies = true;
        metBody = false;
        bool dark = lampDark(p, d / len, len, cells[k], picked[k], word);
        passBodies = false;
        if (metBody && !dark) sum += dyed(lampColor(word)) * most[k];
    }
    return sum * float(grid[base] >> 8) / 256.0;
}
#endif

// Resampled importance sampling over nearby light blocks, then one shadow ray to the winner
vec3 sampleLights(vec3 p, vec3 n, uint most) {
    int base = gridBase(p);
    if (base < 0) return vec3(0.0);
    uint count = grid[base] & 255u;
    if (count == 0u) return vec3(0.0);
    uint tries = min(count, most);
    float sum = 0.0;
    ivec3 chosen = ivec3(-1);
    uint picked = 0u;
    for (uint i = 0u; i < tries; i++) {
        uint k = count <= most ? i : min(uint((float(i) + rand()) * float(count) / float(tries)), count - 1u);
        ivec3 cell;
        uint l = grid[base + 1 + int(k)];
        float w = lightWeight(l, p, n, cell);
        sum += w;
        if (w > 0.0 && rand() * sum <= w) {
            chosen = cell;
            picked = l;
        }
    }
    if (chosen.x < 0) return vec3(0.0);
    uint word = lampWord(chosen);
    bool burning = word >= BURNING;
    vec3 d = towardsLamp(chosen, picked, word, p, n);
    float len = length(d);
#ifndef RT_CORES
    bodiesUntil = burning ? len - ((word & AFLAME) != 0u ? 1.0 : EYES_OUT) : 1e9;
    passBodies = splitBodies && !burning;
    metBody = false;
    bool dark = lampDark(p, d / len, len, burning ? ivec3(-1) : chosen, picked, word);
    bodiesUntil = 1e9;
    passBodies = false;
    if (dark) return vec3(0.0);
    bodyInWay = bodyInWay || metBody;
#else
    if (burning ? blockedToBody(p, d / len, len, (word & AFLAME) != 0u ? 1.0 : EYES_OUT) : lampDark(p, d / len, len, chosen, picked, word)) return vec3(0.0);
#endif
    return dyed(lampColor(word)) * sum * float(count) / float(tries) * float(grid[base] >> 8) / 256.0;
}

vec3 emittedLight(uint v) {
    float level = float((v >> 24) & 15u) / 15.0;
    return lampColor(v) * level * level * LIGHT_STRENGTH;
}
bool isLava(uint v) { return ((v >> 29) & 1u) != 0u; }
// Which part of a block that glows is its fire. c = the pixel of it that a mirror shows
float shineOf(Hit h, vec3 c) {
    vec3 lamp = voxelColor(h.data);
    uint level = (h.data >> 24) & 15u;
    if (h.texel.x < 0 || level < 13u || isLava(h.data) || lamp.b > 0.12 * lamp.r) return 1.0;
    return level == 13u && dot(h.normal, stoveWay(h.data)) < 0.5 ? 0.0 : fireShare(c);
}
vec3 glowSeen(Hit h, vec3 c) {
    if (((h.data >> 24) & 15u) == 0u) return vec3(0.0);
    uint word = h.data;
#ifdef RT_CORES
    if (h.texel.x >= 0 && (word >> 30) == 1u) { // there the blocks are only written down when they change, the list of lamps knows how high the fire is now
        uint now = lampWord(ivec3(floor(h.pos - h.normal * 0.01)));
        if ((now >> 30) == 1u) word = now;
    }
#endif
    return emittedLight(word) * shineOf(h, c);
}

// A ray that hit nothing: did it get out into the open, or only to where the known world ends inside of a cave? skyVis = what the game's skylight says where it started
// shortcut: below this height nothing is asked and only skyVis counts, worlds that lie deeper keep the hard line
const float ROCK = 50.0;
#ifndef RT_CORES
#ifndef LAND_GLSL
#define LAND_GLSL
// How high the land is, seen from above: 1024 x 1024 blocks that repeat over the world, and behind them the highest of every chunk
// A word is height + 2048 and above that when it was drawn, so newer ones win and nothing has to be cleared before
const int LAND = 4000000, LAND_CHUNKS = LAND + 1024 * 1024;
int landTurn(ivec2 block) { ivec2 c = (block >> 6) & 3; return c.x | (c.y << 2); } // see BoxCullerMixin in the mod
uint landAge(ivec2 block) { return uint((frameCounter + 8 - landTurn(block)) >> 4); }
int landAt(ivec2 block) { block &= 1023; return LAND + block.x + block.y * 1024; }
int landChunkAt(ivec2 block) { block = (block >> 4) & 63; return LAND_CHUNKS + block.x + block.y * 64; }
int landHeight(int at) { return int(nodes[at] & 4095u) - 2048; }
#endif

#endif
float skyPast(float skyVis, vec3 o, vec3 d, float reach) {
    if (!hasSkylight || skyVis >= 1.0) return skyVis;
    vec3 on = mix(d, vec3(1e-6), lessThan(abs(d), vec3(1e-6))), leave = (vec3(greaterThan(on, vec3(0.0))) * vec3(VOL) - o) / on, end = o + d * min(reach, max(min(leave.x, min(leave.y, leave.z)) - 0.5, 0.0));
    if (fromVoxel(end).y + cameraPosition.y < ROCK) return skyVis;
#ifdef RT_CORES
    vec3 dye = tint;
    bool roof = trace(end, vec3(0.0, 1.0, 0.0), 1e9, ivec3(-1), true).hit;
    tint = dye;
#else
    vec3 at = fromVoxel(end) + cameraPosition;
    bool roof = at.y < float(landHeight(landAt(ivec2(floor(at.xz)))));
#endif
    return roof ? skyVis : 1.0;
}

// One ray towards the sun from what a pixel shows. tint = what glass on the way does to it
float sunRay(vec3 pos, vec3 n, float skylight, bool leaf, bool hand) {
    bool behind = dot(n, lightDir()) <= 0.0;
    if (!hasSkylight || (behind && !leaf)) return 0.0;
    vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS), a = abs(pos) / vec3(VOL / 2);
    // Past the traced volume skylight is the only hint left
    if (max(a.x, max(a.y, a.z)) > 0.97) return smoothstep(0.85, 0.95, skylight);
#if defined RASTER && !defined KEEP_RAYS
    if (!behind) pos += n * sunTexel(pos) * 1.5; // or the ground would throw shadows on itself
#endif
    if (obstructed(toVoxel(pos * 0.9995) + (behind ? l * 1.1 : n * (0.01 + length(pos) * 0.0005)), l, 1e9, ivec3(-1), hand)) return 0.0;
    if (skylight <= 0.01 && skyPast(0.0, toVoxel(pos), l, 1e9) <= 0.0) return 0.0; // a chunk that is not loaded yet must not let it into a cave
    return min(tint.r, min(tint.g, tint.b)); // only one number per pixel is kept for the sun
}
vec3 sampleSun(vec3 p, vec3 n, float skyVis) {
    vec3 radiance = lightRadiance();
    vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS);
    float ndl = dot(n, l);
    if (ndl <= 0.0 || radiance.x <= 0.0) return vec3(0.0);
    if (obstructed(p, l, 1e9, ivec3(-1), false)) return vec3(0.0);
    return dyed(radiance) * ndl * skyPast(skyVis, p, l, 1e9);
}

// Sun, ray-marched clouds and their shadows. Needs common.glsl.
const float CLOUD_LOW = 192.0, CLOUD_HIGH = 300.0;
const vec2 CLOUD_WIND = vec2(2.2, 0.7); // blocks per second
// The game's clock jumps back to 0 every hour, so the wind blows there and back instead of moving every cloud at once
float cloudTime() { return 1800.0 - abs(frameTimeCounter - 1800.0); }

float hashCell(ivec3 p) {
    return float(hash(uint(p.x) * 73856093u ^ uint(p.y) * 19349663u ^ uint(p.z) * 83492791u)) * (1.0 / 4294967296.0);
}
float noise2(vec2 p) {
    ivec3 i = ivec3(floor(p), 0);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + ivec3(1, 0, 0)), f.x), mix(hashCell(i + ivec3(0, 1, 0)), hashCell(i + ivec3(1, 1, 0)), f.x), f.y);
}
float noise3(vec3 p) {
    ivec3 i = ivec3(floor(p));
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hashCell(i), hashCell(i + ivec3(1, 0, 0)), f.x), mix(hashCell(i + ivec3(0, 1, 0)), hashCell(i + ivec3(1, 1, 0)), f.x), f.y),
        mix(mix(hashCell(i + ivec3(0, 0, 1)), hashCell(i + ivec3(1, 0, 1)), f.x), mix(hashCell(i + ivec3(0, 1, 1)), hashCell(i + ivec3(1, 1, 1)), f.x), f.y), f.z);
}

// Even spread over every 3x3 block of pixels, so a small blur removes the pattern
float dither(vec2 p) {
    p += 5.588238 * float(frameCounter % 64);
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// Henyey-Greenstein, scaled so that 1 means "the same in every direction"
float phase(float c, float g) { return (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c, 1.5); }


float cloudCover(vec2 q) {
    float c = noise2(q * 0.0026) * 0.46 + noise2(q * 0.0070 + 17.0) * 0.34 + noise2(q * 0.0180 + 5.0) * 0.20;
    return c + 0.25 * (CLOUD_AMOUNT - 1.0) * (1.0 - skyRain) - 0.09 * cold - mix(0.51, 0.04 - 0.12 * thunderStrength, skyRain * skyRain * (3.0 - 2.0 * skyRain));
}
// p in world blocks
float cloudDensity(vec3 p, bool fine) {
    float h = (p.y - CLOUD_LOW) / (CLOUD_HIGH - CLOUD_LOW);
    if (h <= 0.0 || h >= 1.0) return 0.0;
    vec3 q = vec3(p.x + cloudTime() * CLOUD_WIND.x, p.y, p.z + cloudTime() * CLOUD_WIND.y);
    h -= 0.20 * noise2(q.xz * 0.019 + 41.0) * (1.0 - h); // lumpy undersides
    if (h <= 0.0) return 0.0;
    float d = cloudCover(q.xz) * mix(4.0, 5.0, skyRain);
    d = min(d, 1.0) - h * h * 0.9;
    if (d <= 0.0) return 0.0;
    float n = noise3(q * 0.026) * 0.50;
    // folded noise has round bumps with sharp creases between them, like a cauliflower
    n += fine ? abs(noise3(q * 0.060) * 2.0 - 1.0) * 0.36 + abs(noise3(q * 0.140) * 2.0 - 1.0) * 0.20 + abs(noise3(q * 0.330) * 2.0 - 1.0) * 0.10 : 0.23;
    d = (d - n * 0.80) * smoothstep(0.0, 0.10, h);
    return clamp(d * 5.0, 0.0, 1.0);
}

// rgb light scattered towards the camera, a = how much of the background is left
vec4 marchClouds(vec3 dir, float maxDist, float jitter, int steps) {
#ifdef CLOUDS
    if (!hasSkylight || inEnd) return vec4(0.0, 0.0, 0.0, 1.0);
    float inv = 1.0 / (abs(dir.y) < 1e-4 ? 1e-4 : dir.y);
    float ta = (CLOUD_LOW - cameraPosition.y) * inv, tb = (CLOUD_HIGH - cameraPosition.y) * inv;
    float t0 = max(min(ta, tb), 0.0), t1 = min(max(ta, tb), maxDist);
    if (t1 <= t0 || t0 > 5000.0) return vec4(0.0, 0.0, 0.0, 1.0);
    t1 = min(t1, t0 + 500.0);
    float dt = (t1 - t0) / float(steps);
    vec3 l = lightDir(), sun = lightRadiance(), top = skyRadiance(vec3(0.0, 1.0, 0.0));
    vec3 ambient = mix(top, skyRadiance(normalize(vec3(dir.x, 0.35 * length(dir.xz) + 1e-3, dir.z))), 0.45), breaks = vec3(0.0);
    if (skyRain > 0.0) { // rain clouds are one closed sheet, thick and dark here, thin enough for daylight there
        vec2 q = cameraPosition.xz + dir.xz / (abs(dir.y) + 0.14) * 130.0 + cloudTime() * CLOUD_WIND; // less flattened towards the horizon than it should be
        q += 60.0 * noise2(q * 0.006 + 3.0);
        float thin = noise2(q * 0.0046) * 0.36 + noise2(q * 0.0115 + 7.0) * 0.28 + noise2(q * 0.027 + 1.0) * 0.19 + noise2(q * 0.060 + 11.0) * 0.11 + noise2(q * 0.130 + 2.0) * 0.06;
        ambient = mix(ambient, top * mix(0.55, 2.3, smoothstep(0.30, 0.72, thin)), skyRain);
        breaks = top * skyRain * 10.0 * pow(smoothstep(0.51, 0.78, thin), 1.7) * mix(1.0, 0.25, smoothstep(0.12, 0.55, abs(dir.y)));
    }
    float c = dot(dir, l), high = smoothstep(0.05, 0.40, abs(sunDir().y)), forward = min(phase(c, 0.75), mix(2.6, 5.0, high)) * mix(0.30, 0.42, high) + mix(0.12, 0.26, high);
    sun *= mix(mix(vec3(1.05, 0.44, 0.40), vec3(0.34, 0.42, 0.66), smoothstep(0.04, 0.15, sunDir().y)), vec3(sunDir().y > 0.0 ? 0.76 : 0.25), high); // low sunlight has come a long way through the air
    sun = mix(sun, vec3(lum(sun)), 0.75 * smoothstep(0.20, 0.55, sunDir().y));
    ambient = mix(vec3(lum(ambient)), ambient, 1.0 - 0.60 * smoothstep(0.05, 0.40, sunDir().y) * (1.0 - skyRain)) * mix(0.40, 0.90, high);
    vec3 sum = vec3(0.0);
    float left = 1.0;
    for (int i = 0; i < steps && left > 0.02; i++) {
        vec3 p = cameraPosition + dir * (t0 + dt * (float(i) + jitter));
        float d = cloudDensity(p, true);
        if (d <= 0.0) continue;
        float depth = 0.0, s = 11.0;
        for (int k = 0; k < 3; k++) {
            depth += cloudDensity(p + l * s, false) * s;
            s *= 2.3;
        }
        float h = (p.y - CLOUD_LOW) / (CLOUD_HIGH - CLOUD_LOW);
        // the second term stands in for light that bounced around inside the cloud
        vec3 light = sun * (exp(-depth * 0.10) * forward + exp(-depth * 0.022) * mix(0.07, 0.15, high)) + ambient * mix(0.60, 1.0, h) + breaks;
        float pass = exp(-d * dt * 0.13);
        sum += light * left * (1.0 - pass);
        left *= pass;
    }
    left = max(left - 0.02, 0.0) / 0.98; // the march stops at 0.02, enough for the sun to show through as a disc
    float haze = exp(-t0 * t0 / mix(6.0e6, 1.0e6, skyRain));
    left = mix(1.0, left, smoothstep(5000.0, 3000.0, t0));
    return vec4(mix(skyRadiance(dir), sum / max(1.0 - left, 1e-3), haze) * (1.0 - left), left);
#else
    return vec4(0.0, 0.0, 0.0, 1.0);
#endif
}

// How much sun gets through the clouds to a point (camera-relative)
float cloudShadow(vec3 p) {
#ifdef CLOUDS
    vec3 l = lightDir(), w = p + cameraPosition;
    float up = CLOUD_LOW + 25.0 - w.y;
    if (up <= 0.0 || l.y < 0.02 || inEnd) return 1.0;
    w += l * up / l.y;
    float d = cloudCover(w.xz + cloudTime() * CLOUD_WIND) * 5.0 - 0.25;
    return mix(1.0, sunDir().y > 0.0 ? 0.25 : 0.5, smoothstep(0.0, 0.8, d)); // moonlight comes through all over the sky
#else
    return 1.0;
#endif
}

// Where a cloud seen in this direction was one frame ago, relative to the previous camera
vec3 previousCloud(vec3 dir) {
    float t = ((CLOUD_LOW + CLOUD_HIGH) * 0.5 - cameraPosition.y) / dir.y;
    vec3 p = dir * (t > 0.0 ? min(t, 5000.0) : 5000.0) + cameraPosition - previousCameraPosition;
    p.xz += CLOUD_WIND * frameTime * (frameTimeCounter < 1800.0 ? 1.0 : -1.0);
    return p;
}

// The sky turns around this line, see sunPathRotation
const vec3 SKY_AXIS = vec3(0.0, -0.5, 0.8660254);
const float MOON_SIZE = 0.064; // radius, six times as big as the real one but smaller than the game's square
// The moon is a photograph: NASA's Scientific Visualization Studio, CGI Moon Kit, made of pictures from the Lunar Reconnaissance Orbiter.
// textures/moon.png holds the side that faces the earth four times, each half as big as the one before
#ifdef RT_CORES
vec3 moonPicture(vec2 p) { return vec3(0.4); }
#else

vec3 moonTexel(ivec2 q, int size, ivec2 at) { return texelFetch(moonTex, at + clamp(q, ivec2(0), ivec2(size - 1)), 0).rgb; }
vec3 moonLevel(vec2 p, int k) {
    int size = 512 >> k;
    ivec2 at = k == 0 ? ivec2(0) : ivec2(512, 512 - (1024 >> k));
    vec2 q = vec2(p.x, -p.y) * 0.5 * float(size) + 0.5 * float(size) - 0.5, f = fract(q);
    ivec2 b = ivec2(floor(q));
    return mix(mix(moonTexel(b, size, at), moonTexel(b + ivec2(1, 0), size, at), f.x), mix(moonTexel(b + ivec2(0, 1), size, at), moonTexel(b + 1, size, at), f.x), f.y);
}
vec3 moonPicture(vec2 p) {
    float fine = clamp(log2(512.0 / (gbufferProjection[1][1] * viewHeight * MOON_SIZE)) - 0.5, 0.0, 2.999); // as many pixels as the screen has for it
    return toLinear(mix(moonLevel(p, int(fine)), moonLevel(p, int(fine) + 1), fract(fine)));
}
#endif
// p from -1 to 1 across the disc, a = 0 full, half a turn = new. rgb light, a = how much it hides
vec4 moonDisc(vec2 p, float a) {
    float r = length(p), soft = max(1.6 / (gbufferProjection[1][1] * viewHeight * 0.5 * MOON_SIZE), 0.03); // the picture is not smoothed after this
    if (r > 1.0 + soft) return vec4(0.0);
    float z = sqrt(max(1.0 - r * r, 0.0)), sun = dot(vec3(p, z), vec3(-sin(a), 0.0, cos(a))), lit = 2.0 * max(sun, 0.0) / (max(sun, 0.0) + z + 0.02); // dust throws light straight back: a full moon is as bright at its edge as in the middle
    vec3 c = moonPicture(p / max(r, 1.0));
    float grey = lum(c);
    c = mix(vec3(grey), c, 0.4) / max(grey, 1e-3) * 2.6 * pow(grey, 1.30) * vec3(0.94, 0.99, 1.10); // what the camera does to bright things would leave it flat and yellow
    c *= mix(0.78, 1.0, smoothstep(0.0, 0.75, z)); // a ball, not a coin
    float dusk = smoothstep(-0.02, 0.55, sun + 0.55 * max(cos(a), 0.0) * step(0.99, cos(a)));
    float cover = smoothstep(1.0 + soft, 1.0 - soft, r);
    return vec4(c * (2.4 * min(lit, 1.3) * dusk + 0.004) * cover * cover, cover * (0.5 + 0.5 * smoothstep(0.0, 0.5, dusk * lit))); // squared: this bright, half a pixel of it would look like a whole one
}

vec4 moonView(vec3 d) {
    vec3 m = -sunDir();
    return dot(d, m) < 0.0 ? vec4(0.0) : moonDisc(vec2(dot(d, cross(SKY_AXIS, m)), -dot(d, SKY_AXIS)) / MOON_SIZE, float(moonPhase) * 0.7853982);
}

// Land this far away fades into what is behind it, clouds included, or it would stand in front of them like cut out paper
bool fadesIntoSky(vec3 dir, float dist) { return !inNether && dist > far * 0.6 && dir.y > 0.0 && max(dir.y * dist, 0.0) + cameraPosition.y < CLOUD_LOW; }

// Thin ice clouds high above the others, combed out by the wind. a = how much of the sky they cover
vec4 cirrus(vec3 d) {
#ifdef CLOUDS
    if (d.y < 0.05 || skyRain > 0.99) return vec4(0.0);
    vec2 q = (cameraPosition.xz + d.xz / (d.y + 0.06) * 1500.0 + cloudTime() * CLOUD_WIND * 2.0) * 0.001;
    float where = smoothstep(0.42, 0.78, noise2(q * 0.55 + 31.0) * 0.65 + noise2(q * 1.3 + 7.0) * 0.35);
    if (where <= 0.0) return vec4(0.0);
    q += (vec2(noise2(q * 1.1), noise2(q * 1.1 + 19.0)) - 0.5) * 0.35;
    q = vec2(dot(q, vec2(0.90, 0.44)), dot(q, vec2(-0.44, 0.90))); // along the strands and across them
    float strands = noise2(q * vec2(1.3, 3.1)) * 0.40 + noise2(q * vec2(2.9, 9.0) + 3.0) * 0.27 + noise2(q * vec2(6.0, 24.0) + 9.0) * 0.19 + noise2(q * vec2(13.0, 58.0) + 5.0) * 0.14;
    float sun = sunDir().y, high = smoothstep(0.05, 0.40, abs(sun));
    vec3 light = mix(lightRadiance(), vec3(lum(lightRadiance())), 0.75 * smoothstep(0.20, 0.55, sun)) * mix(vec3(0.62, 0.27, 0.25), vec3(0.42), high) * (0.8 + 0.35 * min(phase(dot(d, lightDir()), 0.6), 3.0)) + skyRadiance(vec3(0.0, 1.0, 0.0)) * 0.35;
    return vec4(light, where * smoothstep(0.28, 0.85, strands) * 0.60 * smoothstep(0.05, 0.25, d.y) * (1.0 - skyRain));
#else
    return vec4(0.0);
#endif
}

// The End: curtains of light stand around the horizon, and all of it is drawn up into one point high above
vec3 endSky(vec3 d) {
    const vec3 LONG = normalize(cross(GALAXY, vec3(0.45, 0.35, 0.80))), WIDE = cross(LONG, GALAXY);
    float t = frameTimeCounter, away = 2.0 * asin(min(distance(d, GALAXY) * 0.5, 1.0)), close = log(away + 0.004), around = atan(dot(d, WIDE), dot(d, LONG));
    // Gas, wound up towards that point and always moving in
    float turn = around + 1.7 * close - t * 0.008, flow = close * 1.5 + t * 0.025;
    vec2 u = vec2(cos(turn), sin(turn));
    vec4 fine = smoothstep(vec4(0.000, 0.000, 0.008, 0.035), vec4(0.022, 0.035, 0.075, 0.22), vec4(away)); // rays get narrower towards the middle: the finest ones end first, or all would meet there as wedges
    float gas = 0.5 + dot(vec4(noise3(vec3(u * 1.5, flow)), noise3(vec3(u * 3.4, flow * 1.8 + 11.0)), noise3(vec3(u * 7.5, flow * 3.1 + 3.0)), noise3(vec3(u * 16.0, flow * 5.7 + 5.0))) - 0.5, vec4(0.48, 0.28, 0.16, 0.08) * fine);
    float hue = noise3(vec3(u * 1.1, flow * 0.6 + 20.0)), near = exp(-away * 1.9);
    vec3 c = skyRadiance(d) * 0.55 + mix(vec3(0.02, 0.10, 0.55), vec3(0.02, 0.42, 0.55), smoothstep(0.42, 0.68, hue)) * pow(smoothstep(0.40, 0.82, gas), 1.9) * (0.07 + 1.0 * near) + vec3(0.10, 0.42, 0.62) * (0.30 * near * near * near + 0.20 * exp(-away * 11.0) + 0.9 * exp(-away * 60.0));
    // The curtains. Their lower edge is sharp and bright, from there rays run up along the pull
    float high = asin(clamp(d.y, -1.0, 1.0));
    if (high > -0.25) for (int i = 0; i < 4; i++) {
        float k = float(i) * 9.0, w = around + 1.15 * close + t * (0.004 + 0.003 * float(i)) * (i % 2 == 0 ? 1.0 : -1.0) + float(i) * 1.9;
        vec2 v = vec2(cos(w), sin(w));
        float edge = float[4](0.02, 0.20, 0.42, 0.72)[i] + (noise3(vec3(v * 1.3, k + t * 0.012)) - 0.5) * 0.55 + (noise3(vec3(v * 4.5, k + 3.0 + t * 0.03)) - 0.5) * 0.20 + (noise3(vec3(v * 13.0, k + 5.0 + t * 0.05)) - 0.5) * 0.05;
        float up = high - edge, there = smoothstep(0.36, 0.62, noise3(vec3(v * 1.6, k + 40.0 + t * 0.015)));
        if (up < -0.03 || there <= 0.0) continue;
        float rays = 0.5 + (noise3(vec3(v * 55.0, k + t * 0.12)) - 0.5) * 0.5 * fine.w + (noise3(vec3(v * 19.0, k + 7.0 + t * 0.07)) - 0.5) * 0.5 * fine.z, tall = 0.10 + 0.42 * noise3(vec3(v * 7.0, k + 60.0 + t * 0.06));
        float pulse = 0.65 + 0.7 * noise3(vec3(v * 5.0, high * 3.5 - t * 0.22 + k)); // light that travels up the rays
        float shine = smoothstep(-0.03, 0.025, up) * (0.55 * exp(-max(up, 0.0) * 16.0) + exp(-max(up, 0.0) / tall)) * (0.22 + 1.7 * rays * rays) * pulse * there * fine.y;
        c += mix(mix(vec3(0.10, 1.00, 0.74), vec3(0.03, 0.42, 1.00), smoothstep(0.02, 0.34, up)), vec3(0.22, 0.10, 0.95), smoothstep(0.25, 0.75, up)) * shine * float[4](0.27, 0.23, 0.18, 0.13)[i];
    }
    return c;
}

// Glare falls off with the square of the distance to what dazzles. away2: that square
vec3 moonGlow(float away2) {
    float r = away2 / (MOON_SIZE * MOON_SIZE);
    return mix(vec3(0.36, 0.50, 0.86), vec3(0.74, 0.82, 1.0), 1.0 / (1.0 + 0.25 * r)) * (0.62 / (1.0 + r * sqrt(r)) + 0.050 / (1.0 + 0.06 * r));
}

// Everything behind the clouds
vec3 skyView(vec3 d, float sunDisc) {
    vec3 c = skyRadiance(d);
    if (inNether) return netherAir(d, 1e9).rgb;
    if (!hasSkylight) return c;
    if (inEnd) return endSky(d);
    vec3 sun = sunDir();
    float s = max(dot(d, sun), 0.0), up = smoothstep(-0.02, 0.02, d.y) * smoothstep(-0.06, 0.02, sun.y) * (1.0 - skyRain);
    float high = smoothstep(0.0, 0.35, sun.y);
    vec3 tint = mix(vec3(1.4, 0.42, 0.08), vec3(1.0, 0.88, 0.70), high);
    c += mix(tint, vec3(0.86, 0.93, 1.0), high) * (mix(0.16, 0.08, high) * pow(s, 8.0) + mix(1.10, 0.45, high) * pow(s, 90.0) + 5.0 * pow(s, 900.0)) * (sunDisc > 20.0 && isEyeInWater == 1 ? 0.0 : up);
    float m = max(dot(d, normalize(cross(SKY_AXIS, -sun) * (-0.5 * MOON_SIZE * sin(float(moonPhase) * 0.7853982)) - sun)), 0.0); // from the middle of the part that shines
    float night = smoothstep(0.02, -0.12, sun.y) * smoothstep(-0.02, 0.02, d.y) * (1.0 - skyRain);
    if (night > 0.0) c += (moonGlow(2.0 - 2.0 * m) * mix(0.1, 1.0, moonFull()) + (sunDisc < 20.0 ? moonView(d).rgb : vec3(0.0))) * night; // the sky itself gets its moon in final.fsh
    vec4 veil = cirrus(d);
    c = mix(c, max(veil.rgb, c * 1.15), veil.a) + tint * (sunDisc > 20.0 ? isEyeInWater == 1 ? 0.0 : smoothstep(0.99980, 0.99989, s) : smoothstep(0.99945, 0.99965, s)) * sunDisc * up;
    return c;
}

float viewZ(float depth) { return gbufferProjection[3][2] / (depth * 2.0 - 1.0 + gbufferProjection[2][2]); }

// Smooth full-resolution read of a buffer rendered at the ray scale, without leaking over edges
vec4 readLow(sampler2D low, sampler2D depths, ivec2 px, float depth, int r, bool centered) {
    vec4 sum = vec4(0.0);
    float total = 0.0, z = viewZ(depth);
    ivec2 limit = textureSize(low, 0) - 1;
    for (int y = -r; y <= r; y++) {
        for (int x = -r; x <= r; x++) {
            ivec2 c = clamp(px / RT_STRIDE + ivec2(x, y), ivec2(0), limit), q = centered ? centerPixel(c) : rayPixel(c);
            vec2 d = vec2(q - px) / float(RT_STRIDE);
            float dq = texelFetch(depths, q, 0).r;
            float w = exp(-dot(d, d) * (r > 1 ? 0.35 : 0.9)) * ((dq >= 1.0) == (depth >= 1.0) ? depth >= 1.0 ? 1.0 : exp(-abs(viewZ(dq) - z) / (0.5 + 0.1 * z)) : 0.0) + 1e-5;
            sum += texelFetch(low, c, 0) * w;
            total += w;
        }
    }
    return sum / total;
}

// Waves, caustics and the colour of water. Needs common.glsl and sky.glsl.
const float WATER_F0 = 0.02;
const vec3 WATER_TINT = vec3(0.247, 0.463, 0.894); // the game's default, used when the camera is in the water

bool isWater(vec4 material) { return abs(material.g - WATER_F0) < 0.006; }

// Looking down into water shows its ground, looking along it mostly what it mirrors
bool seesGround(vec4 material, vec3 dir) { return isWater(material) && isEyeInWater == 0 && dir.y < -0.28; }

// Wind waves: many small waves with sharp crests that push each other around. Returns the slope of the surface
vec2 waveSlope(vec2 p, float dist) {
    float k = 0.55, size = 1.0, sum = 0.0;
    vec2 slope = vec2(0.0);
    float gust = 0.55 + 0.9 * noise2(p * 0.035 + frameTimeCounter * 0.06);
    for (int i = 0; i < 18; i++) {
        float angle = 0.5 + 1.5 * sin(float(i) * 12.9898); // mostly downwind
        vec2 dir = vec2(cos(angle), sin(angle));
        float x = dot(dir, p) * k + frameTimeCounter * 0.55 * sqrt(9.8 * k) + float(i) * 2.4;
        float h = exp(sin(x) - 1.0), d = h * cos(x);
        float seen = k * dist * 0.0035; // waves smaller than a pixel only make noise
        slope += dir * d * size / (1.0 + seen * seen);
        p -= dir * d * 0.35 / k * size;
        sum += size;
        k *= 1.25;
        size *= 0.945;
    }
    return slope / sum * gust * WAVES * (0.50 + 0.3 * rainStrength);
}

// Rings from raindrops, as a slope. Five grids turned against each other, one drop at a time in every cell: about seventy rings on a block of water
vec2 rainRings(vec2 p, float dist) {
    vec2 slope = vec2(0.0);
    float strength = falling() * smoothstep(34.0, 9.0, dist) * rainHere;
    if (strength <= 0.0) return slope;
    const float SPEED = 0.26; // blocks per second, as fast as such small waves are
    for (int i = 0; i < 5; i++) {
        float cells = float[5](1.4, 2.2, 3.1, 4.3, 5.9)[i], turn = 0.4 + 1.1 * float(i), room = 0.30 / cells;
        mat2 to = mat2(cos(turn), sin(turn), -sin(turn), cos(turn));
        vec2 q = to * p * cells + float(i) * 7.31;
        ivec2 cell = ivec2(floor(q));
        float clock = frameTimeCounter * SPEED / room + hashCell(ivec3(cell, i)) * 9.0;
        int drop = int(clock);
        vec2 d = (fract(q) - 0.3 - 0.4 * vec2(hashCell(ivec3(cell, drop * 2 + 100)), hashCell(ivec3(cell, drop * 2 + 101)))) / cells;
        float r = length(d), age = fract(clock), x = r - age * room;
        float ring = cos(x * (x > 0.0 ? 170.0 : 120.0)) * exp(-x * x * (x > 0.0 ? 4000.0 : 900.0)) * smoothstep(0.0, 0.12, age) * (1.0 - age) * (1.0 - age); // a steep front, longer waves follow it
        float dent = exp(-r * r * 3000.0) * r * 70.0 * smoothstep(0.18, 0.0, age); // where the drop has just gone in
        slope += d * to / max(r, 1e-4) * (ring + dent) * (0.35 + 0.65 * hashCell(ivec3(cell, drop + 9000)));
    }
    return slope * strength * 0.34;
}

// p in world blocks
vec3 waterNormal(vec2 p, float dist) {
    vec2 s = waveSlope(p, dist) + rainRings(p * 0.5, dist * 0.8) * 3.8; // deep water carries wider rings than a film on the ground
    return normalize(vec3(-s.x, 1.0, -s.y));
}

// Light lines focused by the waves, averages about 1. p in world blocks, level with the surface along the light
float caustic(vec2 p) {
    float t = frameTimeCounter;
    vec2 w = vec2(noise2(p * 0.9 + t * 0.35), noise2(p * 0.9 + 31.0 - t * 0.3)) * 1.3;
    float a = 1.0 - abs(noise2(p * 1.1 + w + t * 0.22) * 2.0 - 1.0);
    float b = 1.0 - abs(noise2(p * 1.7 - w + 9.0 - t * 0.26) * 2.0 - 1.0);
    return 0.35 + 5.5 * pow(a * b, 5.0);
}
// Sunlight inside water, steeper than in air. The same line of light hits every point below it
vec3 lightInWater() {
    vec2 l = lightDir().xz / 1.33;
    return vec3(l.x, sqrt(1.0 - dot(l, l)), l.y);
}
vec2 alongLight(vec3 world) {
    vec3 l = lightInWater();
    return world.xz - l.xz / l.y * world.y;
}

// Water itself has no colour. Light lost per metre as measured in clear sea water: red within a few metres, green and blue
// hardly, so a glass of it is clear and the deep sea is blue. The game's tint only says how much there is in the water:
// peat and algae in swamps swallow the blue as well
vec3 waterAbsorb(vec3 tint) {
    vec3 c = toLinear(tint);
    return (vec3(0.220, 0.048, 0.036) + smoothstep(0.15, 0.90, c.r / max(c.b, 0.001)) * vec3(0.08, 0.10, 0.30) + vec3(0.0, 0.0, 0.05) * smoothstep(1.0, 1.8, c.g / max(c.b, 0.001))) / CLARITY;
}
// Share of the light that very deep water sends back: what gets scattered before it is swallowed
vec3 waterBody(vec3 tint) {
    const vec3 back = vec3(0.0036, 0.0045, 0.0052);
    return 0.66 * back / (waterAbsorb(tint) + back); // twice as much as real, or the sea would be nearly black beside sunlit sand
}
vec3 waterScatter(vec3 tint, float skyLight) {
    float sun = lum(lightRadiance()), sky = lum(skyRadiance(vec3(0.0, 1.0, 0.0)));
    return waterBody(tint) * ((sun * 0.24 + sky * 0.7) * skyLight + 0.004 + nightVision * 0.3);
}

// How much of the light a water surface mirrors, total reflection from below included
float waterFresnel(float c, bool fromBelow) {
    if (!fromBelow) return WATER_F0 + (1.0 - WATER_F0) * pow(1.0 - c, 5.0);
    float sum = 0.0; // ripples too small to see blur the edge of the round window to the sky
    for (int i = -2; i <= 2; i++) {
        float x = clamp(c + float(i) * 0.035, 0.0, 1.0), inAir = sqrt(max(1.0 - (1.0 - x * x) * 1.33 * 1.33, 0.0));
        sum += WATER_F0 + (1.0 - WATER_F0) * pow(1.0 - inAir, 5.0);
    }
    return sum / 5.0;
}
float eyeSkyLight() { return clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0); }
// The way a look goes on below the surface. The waves count less, or every line on the ground would tremble
vec3 intoWater(vec3 v, vec3 n) { return refract(v, normalize(vec3(n.x, n.y * 1.5, n.z)), 1.0 / 1.33); }
// A look through glass: moved aside between where it goes in at pos and where it comes out at the back, len = the way in between. A face
// between two blocks belongs to a whole block of glass, one inside of a block to a pane
// shortcut: as if the glass went on to all sides and was one block thick, a single block seen across its edge would bend more
struct Glass { vec3 side, into, back, way; float len; bool whole; };
Glass lookInto(vec3 pos, vec3 v, vec3 n) {
    Glass g;
    vec3 a = abs(n);
    g.side = a.x > max(a.y, a.z) ? vec3(sign(n.x), 0.0, 0.0) : a.y > a.z ? vec3(0.0, sign(n.y), 0.0) : vec3(0.0, 0.0, sign(n.z));
    float at = dot(toVoxel(pos), abs(g.side));
    g.whole = abs(at - round(at)) < 0.03;
    g.into = refract(v, n, 1.0 / 1.5);
    g.len = (g.whole ? 1.0 : 0.125) / max(-dot(g.into, g.side), 0.2);
    g.back = pos + g.into * g.len;
    g.way = v; // both sides of glass are parallel, so it goes on in the same direction
    return g;
}

// Light that arrives at block faces, remembered in the world. Most rays that hit a face take what earlier rays found out
// there instead of asking the sun, the lamps and a second bounce again. Needs common.glsl and sky.glsl.
struct Memory { uint key, rg, bs, count, idle, r, g, b, s, n; }; // average (rgb light, share of the sun), then the sums of this frame
const uint MEMORIES = 1u << 18;
layout(std430, binding = 5) buffer LightMemory { Memory memory[]; };
const float MEMORY_UNIT = 1024.0;
const uint TRUSTED = 32u, REMEMBERED = 128u; // samples before a face counts as known, and how many its average reaches back

uint aside = 0u; // 32 = the other light that is remembered for the same face, see bouncedAt()
// Place of a face in the table, -1 = full. p and n on the surface in voxel space
int recall(vec3 p, vec3 n, bool sky) {
    ivec3 c = ivec3(floor(p - n * 0.01)) + ivec3(floor(cameraPosition));
    vec3 a = abs(n);
    int axis = a.x > a.y && a.x > a.z ? 0 : a.y > a.z ? 1 : 2;
    uint side = uint(axis * 2 + (n[axis] > 0.0 ? 1 : 0)) + (sky ? 8u : 0u) + (hasSkylight ? 16u : 0u) + aside;
    uint h = hash(uint(c.x) + hash(uint(c.y) + hash(uint(c.z) + hash(side)))), key = hash(uint(c.x) * 73856093u ^ uint(c.y) * 19349663u ^ uint(c.z) * 83492791u ^ side * 2654435761u) | 1u;
    int empty = -1;
    for (uint i = 0u; i < 4u; i++) {
        int slot = int((h + i) & (MEMORIES - 1u));
        uint k = memory[slot].key;
        if (k == key) return slot;
        if (k == 0u && empty < 0) empty = slot;
    }
    if (empty < 0) return -1;
    uint k = atomicCompSwap(memory[empty].key, 0u, key);
    return k == 0u || k == key ? empty : -1;
}
void remember(int slot, vec4 light) {
    if (memory[slot].n > 4096u) return; // plenty, and the sums would overflow
    uvec4 v = uvec4(clamp(light, vec4(0.0), vec4(64.0)) * MEMORY_UNIT + 0.5);
    atomicAdd(memory[slot].r, v.r);
    atomicAdd(memory[slot].g, v.g);
    atomicAdd(memory[slot].b, v.b);
    atomicAdd(memory[slot].s, v.a);
    atomicAdd(memory[slot].n, 1u);
}

// How much the camera is inside a closed room or cave, 0-1, measured by prepare.csh
layout(std430, binding = 0) readonly buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };

// Light that reaches one pixel: indirect + block light, and one shadow ray towards the sun. Used by deferred.fsh and by rt/light.comp


// Sunlit things light up what is next to them, stronger and more colourful than real
vec3 sunTint(uint word, vec3 albedo) {
    vec3 tint = voxelColor(word);
    if (autumn(tint) > 0.0 || ((word >> 31) != 0u && albedo != tint && autumn(albedo) > 0.0)) return vec3(1.0); // red leaves on red grass are red enough
    float most = max(albedo.r, max(albedo.g, albedo.b)), colour = smoothstep(0.55, 0.92, 1.0 - min(albedo.r, min(albedo.g, albedo.b)) / max(most, 1e-3));
    if (((word >> 24) & 15u) == 0u && (word >> 31) == 0u && max(tint.r, max(tint.g, tint.b)) - min(tint.r, min(tint.g, tint.b)) > 0.08) colour = 0.0; // what a biome paints
    return min(max(mix(vec3(lum(albedo)), albedo, 1.35 + 0.35 * colour), 0.0) / max(albedo, vec3(0.004)), vec3(1.8 + 0.8 * colour)) * (1.0 + 2.4 * colour) * mix(1.0, clamp(0.30 / max(most, 0.01), 1.0, 2.4), colour); // green and blue concrete are dark and would hardly show
}

// Light at a point that a ray found: rgb from everywhere else, a = share of the sun. seen = what of it will reach the eye
vec4 lightOn(Hit h, float skyVis, vec3 seen) {
    vec3 radiance = lightRadiance(), through = vec3(1.0);
    int first = h.texel.x >= 0 ? recall(h.pos, h.normal, skyVis > 0.5) : -1; // mobs move on
    if (first >= 0 && memory[first].count >= TRUSTED && rand() > 0.2) return vec4(unpackHalf2x16(memory[first].rg), unpackHalf2x16(memory[first].bs));
    vec4 light = vec4(0.0);
    int bounces = ROUNDS(RT_BOUNCES);
    for (int b = 0; b < bounces; b++) {
        vec3 dye = b == 0 ? vec3(1.0) : sunTint(h.data, hitAlbedo(h));
        if (radiance.x > 0.0) {
            vec3 sun = sampleSun(h.pos, h.normal, skyVis), share = sun / max(radiance, vec3(1e-6));
            if (b == 0) light.a = min(share.r, min(share.g, share.b));
            light.rgb += through * (sun - radiance * (b == 0 ? light.a : 0.0)) * BOUNCE_LIGHT * dye; // of the first only what coloured glass added
        }
        light.rgb += through * sampleLights(h.pos, h.normal, 12u);
        if (b + 1 >= bounces) break;
        // the darker the light has become, the fewer rays follow it, and those count for more
        vec3 left = seen * through;
        float go = clamp(max(left.r, max(left.g, left.b)), 0.12, 0.6);
        if (rand() > go) break;
        vec3 dir = cosineDir(h.normal), from = h.pos;
        h = trace(from, dir, 64.0, ivec3(-1), false);
        through *= tint / go;
        if (!h.hit) {
            light.rgb += through * skyFill(dir) * (dir.y < 0.0 ? 0.45 : 1.3) * skyPast(skyVis, from, dir, 64.0);
            break;
        }
        if (isLava(h.data)) {
            light.rgb += through * emittedLight(h.data) * (1.0 - 0.75 * lavaShare(h.pos));
            break;
        }
        vec3 albedo = hitAlbedo(h);
        through *= albedo;
        int slot = h.texel.x >= 0 ? recall(h.pos, h.normal, skyVis > 0.5) : -1;
        if (slot >= 0 && memory[slot].count >= TRUSTED) { // what is remembered came over all bounces before it, so light goes on for ever
            vec4 known = vec4(unpackHalf2x16(memory[slot].rg), unpackHalf2x16(memory[slot].bs));
            dye = sunTint(h.data, albedo);
            light.rgb += through * (radiance * known.a * BOUNCE_LIGHT * dye + known.rgb * mix(vec3(1.0), dye, 0.4));
            break;
        }
    }
    if (first >= 0 && !any(isnan(light))) remember(first, light);
    return light;
}

// What reaches a point without the lamps and the sun that it sees itself
vec3 bounced(vec3 o, vec3 n, float skyVis, float open, bool hand) {
    vec3 total = vec3(0.0), dir = cosineDir(n);
    Hit h = trace(o, dir, 64.0, ivec3(-1), hand);
    vec3 through = tint;
    if (!h.hit) return through * skyFill(dir) * (dir.y < 0.0 ? 0.45 : 1.3) * skyPast(skyVis, o, dir, 64.0);
    if (isLava(h.data)) return through * emittedLight(h.data) * (1.0 - 0.75 * lavaShare(h.pos));
    // Corners in the open are not as dark as two bounces make them. In a room with a hole in the roof the skylight level is
    // high as well, so a ray has to find the sky from there, or every edge of the room glows. Outside, full skylight is proof enough
    float fill = 0.75 * open * open * smoothstep(6.0, 0.0, length(h.pos - o));
    if (fill > 0.01) {
        vec3 glass = tint; // trace() sets it again
        bool sky = (closedIn <= 0.0 && open > 0.97) || !obstructed(h.pos, normalize(h.normal + vec3(0.0, 1.2, 0.0) + randomSphere() * 0.9), 48.0, ivec3(-1), true);
        total += glass * skyFill(vec3(dir.x, abs(dir.y), dir.z)) * fill * (sky ? 1.0 : 0.35 * (1.0 - closedIn));
    }
    vec3 albedo = hitAlbedo(h), radiance = lightRadiance();
    through *= albedo;
    vec4 light = lightOn(h, skyVis, through);
    vec3 dye = sunTint(h.data, albedo);
    total += through * (radiance * light.a * BOUNCE_LIGHT * dye + light.rgb * mix(vec3(1.0), dye, 0.4));
    return total;
}
vec3 tracePath(vec3 o, vec3 n, float skyVis, float open, bool hand) {
#if !defined RT_CORES && !defined VOXELRT_DLSS // DLSS follows moving shadows by itself
    splitBodies = true;
#endif
    vec3 lamps = sampleLights(o, n, 32u);
#if !defined RT_CORES && !defined VOXELRT_DLSS
    splitBodies = false;
#endif
    return capped(lamps + bounced(o, n, skyVis, open, hand), 12.0);
}
// The same for what a mirror shows, without grain
vec3 bouncedAt(Hit h, float skyVis) {
    if (h.texel.x < 0) return bounced(h.pos, h.normal, skyVis, min(skyVis, 0.96), false); // mobs move on
    aside = 32u;
    vec3 beside = h.pos + (vec3(rand(), rand(), rand()) - 0.5) * (1.0 - abs(h.normal));
    int here = recall(h.pos, h.normal, skyVis > 0.5), there = recall(beside, h.normal, skyVis > 0.5);
    aside = 0u;
    bool known = here >= 0 && memory[here].count >= TRUSTED;
    vec3 light = vec3(0.0);
    if (!known || rand() < 0.2) {
        light = bounced(h.pos, h.normal, skyVis, min(skyVis, 0.96), false);
        if (here >= 0 && !any(isnan(light))) remember(here, vec4(light, 0.0));
    }
    if (known) light = vec3(unpackHalf2x16(memory[here].rg), unpackHalf2x16(memory[here].bs).x);
    if (there >= 0 && memory[there].count >= TRUSTED) light = vec3(unpackHalf2x16(memory[there].rg), unpackHalf2x16(memory[there].bs).x);
    return light;
}


// In first person nobody sees the own body, so the ground it stands on must not be pitch black. Light from around passes
// through it there, its shadows from the sun and from lamps stay
bool underOwnFeet(vec3 pos, vec3 n) {
    return n.y > 0.5 && dot(relativeEyePosition, relativeEyePosition) < 0.25 && pos.y < -0.3 && pos.y > -2.2 && rand() < smoothstep(1.1, 0.5, length(pos.xz));
}

// g = normal and light levels, result a = 0 for sky, else 1 + sun visibility
vec4 lightAt(ivec2 px, float depth, vec4 g, vec4 material) {
    if (depth >= 1.0) return vec4(0.0);
    vec3 n = decodeNormal(g.xy);
    vec2 lm = g.zw;
    vec3 view = viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
    float dist = length(view);
    initRng(px);

    // Outside the volume (or fading towards its edge) fall back to vanilla light levels
    vec3 a = abs(pos) / vec3(VOL / 2);
    float edge = smoothstep(0.85, 0.97, max(a.x, max(a.y, a.z)));
    // Sky seen from places without skylight is just geometry missing from the volume
    float skyVis = hasSkylight ? smoothstep(0.0, 0.2, lm.y) : 1.0;
    vec3 light = vec3(0.0);
    vec3 o = toVoxel(pos * 0.9995) + n * (0.01 + dist * 0.0005);
    float sun = 0.0;
    vec3 stained = vec3(0.0);
    tint = vec3(1.0);
    sun = sunRay(pos, n, lm.y, isLeaf(material), depth < 0.56);
    float least = min(tint.r, min(tint.g, tint.b));
    if (sun > 0.0 && least < 0.99) stained = max(dyed(lightRadiance()) - lightRadiance() * least, vec3(0.0)) * max(dot(n, lightDir()), 0.0) * cloudShadow(pos); // the colour travels with the other light
    if (edge < 1.0) {
        for (int i = 0; i < RT_SPP; i++) light += tracePath(o, n, skyVis, hasSkylight ? lm.y : 0.0, depth < 0.56 || underOwnFeet(pos, n));
        light /= float(RT_SPP);
    }
    vec3 vanilla = (hasSkylight ? (skyFill(vec3(0.0, 1.0, 0.0)) * 1.15 + lightRadiance() * max(lightDir().y, 0.0) * vec3(0.10, 0.11, 0.04) * (1.0 - 0.5 * n.y)) * lm.y * lm.y : skyRadiance(vec3(0.0, 1.0, 0.0)))
        + vec3(1.0, 0.65, 0.35) * pow(lm.x, 4.0) * 1.5;
    light = mix(light, vanilla, edge) + stained;
    if (any(isnan(light)) || any(isinf(light))) light = vec3(0.0);
    return vec4(light, 1.0 + sun);
}

// Rough: mirror off one of its many tiny facets (GGX), the average over time is a blurred mirror
vec3 mirrorDir(vec3 v, vec3 n, float a) {
    if (a <= 0.0025) return reflect(v, n);
    float u = rand() * 0.8, cosT = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), sinT = sqrt(max(1.0 - cosT * cosT, 0.0)), phi = rand() * 6.2831853;
    vec3 t = normalize(cross(abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
    vec3 r = reflect(v, t * cos(phi) * sinT + cross(n, t) * sin(phi) * sinT + n * cosT);
    return r - 2.0 * min(dot(r, n), 0.0) * n;
}
// A ray that water, glass or a mirror sends out: in first person it does not see the own body, just like the player. mirrored = the way back from a mirror
Hit look(vec3 o, vec3 d, float tMax, bool skipEntities, bool mirrored) {
    Hit h;
    vec3 dye = vec3(1.0), on = o;
    bool own = dot(relativeEyePosition, relativeEyePosition) <= 0.25;
#ifdef SELF_REFLECTION
    own = own && !mirrored;
#endif
    for (int i = 0; i < 10; i++) { // through the body, whatever is behind it still counts
        h = trace(on, d, tMax - length(on - o), ivec3(-1), skipEntities || i == 9);
        dye *= tint;
        if (!own || !h.hit || h.texel.x >= 0 || (h.data >> 28) != 9u) break;
        on = h.pos - h.normal * 0.002 + d * 0.003;
    }
    tint = dye;
    return h;
}
// How much sky there is where a mirrored ray ended. The mirror may hang deep inside a room and still show what is out in the open. o, d = the ray
float skyAtEnd(float skyVis, vec3 o, vec3 d, Hit h) {
    if (!hasSkylight || skyVis >= 1.0) return skyVis;
    if (!h.hit) return skyPast(skyVis, o, d, 1e9);
    vec3 dye = tint, end = h.pos + h.normal * 0.01;
    bool roof = trace(end, vec3(0.0, 1.0, 0.0), 1e9, ivec3(-1), true).hit;
    tint = dye;
    return roof ? skyVis : 1.0;
}

// The portals are holes to somewhere else, drawn in the pixels of the game. Needs lib/sky.glsl and lampWord()
const uint NETHER = 0x9e38ffu, END = 0x9e99ffu; // the colours that shadow.gsh gives them, which is how they are told from everything else
bool isPortal(uint word, uint kind) { return (word & 0xffffffu) == kind && ((word >> 24) & 15u) != 0u; }
bool portalAt(ivec3 cell, uint kind) { return all(greaterThanEqual(cell, ivec3(0))) && all(lessThan(cell, VOL)) && isPortal(lampWord(cell), kind); }

struct Opening { vec2 at, size; vec3 across, along; }; // from its middle, half of its size, the axes both are measured in
Opening openingAt(vec3 pos, vec3 n, uint kind) {
    ivec3 side = abs(n.y) > 0.5 || abs(n.z) > 0.5 ? ivec3(1, 0, 0) : ivec3(0, 0, 1), up = abs(n.y) > 0.5 ? ivec3(0, 0, 1) : ivec3(0, 1, 0);
    vec3 o = toVoxel(pos) - n * 0.01;
    ivec3 cell = ivec3(floor(o));
    vec4 ends = vec4(0.0);
    for (int k = 0; k < 4; k++) for (int i = 1, last = 0; i < 22 && i - last < (kind == END ? 3 : 2); i++) // the one in the End has a pillar in its middle
        if (portalAt(cell + (k < 2 ? side : up) * (k % 2 * 2 - 1) * i, kind)) ends[k] = float(last = i);
    vec2 here = vec2(dot(vec3(cell), vec3(side)), dot(vec3(cell), vec3(up))), low = here - ends.xz, high = here + 1.0 + ends.yw, size = (high - low) * 0.5;
    if (kind == END) size = vec2(max(size.x, size.y)); // its corners are missing in the End
    return Opening(vec2(dot(o, vec3(side)), dot(o, vec3(up))) - (low + high) * 0.5, size, vec3(side), vec3(up));
}
vec2 toPixel(vec2 p) { return (floor(p * 16.0) + 0.5) / 16.0; }

// slide = how far the view moves sideways per block of depth. a = how much it hides of what is behind
vec4 netherPortal(vec2 at, vec2 size, vec2 slide) {
    float t = frameTimeCounter, body = 0.0;
    vec3 sum = vec3(0.045, 0.008, 0.11);
    for (int i = 0; i < 5; i++) { // from the front to the back, one whirl behind the other
        float deep = float[5](0.0, 0.35, 0.9, 1.8, 3.2)[i];
        vec2 e = toPixel(at + slide * deep) / size;
        float r = length(e), a = atan(e.y, e.x) + 2.1 / (r + 0.32) + t * (0.32 + 0.07 * float(i)); // the closer to the middle the more it is wound up
        float wave = noise3(vec3(cos(a) * 1.7, sin(a) * 1.7, r * 1.9 + t * 0.22 + float(i) * 7.3)), strand = pow(1.0 - abs(wave * 2.0 - 1.0), 7.0);
        vec3 c = mix(vec3(0.95, 0.10, 1.00), vec3(0.16, 0.03, 1.00), float(i) * 0.25);
        sum += c * (strand * strand * 0.62 + smoothstep(0.55, 0.85, wave) * 0.07) * (1.0 - 0.13 * float(i)) + vec3(0.9, 0.45, 1.0) * pow(strand, 9.0) * 0.30;
        body += strand;
    }
    vec2 far = toPixel(at + slide * 4.5) / size, close = size - abs(toPixel(at));
    float edge = min(close.x, close.y), lick = noise3(vec3(toPixel(at) * 2.6, t * 0.8));
    sum += vec3(1.1, 0.50, 1.6) * exp(-dot(far, far) * 14.0) * (0.75 + 0.15 * sin(t * 1.7)); // the light at the other end
    float rim = exp(-edge * 5.0) * (0.25 + 1.9 * lick * lick);
    sum += vec3(0.62, 0.08, 1.20) * rim * 0.75 + vec3(1.0, 0.60, 1.0) * smoothstep(0.75, 1.25, rim) * 0.6;
    return vec4(sum, clamp(0.86 + body * 0.15 + rim * 0.3, 0.0, 0.98));
}

vec3 endPortal(vec2 at, vec2 size, vec2 slide) {
    float t = frameTimeCounter;
    vec3 sum = vec3(0.004, 0.009, 0.020);
    slide += mix(vec2(-1e-4), vec2(1e-4), greaterThanEqual(slide, vec2(0.0)));
    // A black hole hangs below its middle and draws everything in
    vec2 q = toPixel(at + slide * 0.9) / size.x;
    float r = length(q), a = atan(q.y, q.x) + 2.3 * log(r + 0.06) - t * 0.22, hole = smoothstep(0.235, 0.275, r);
    float arms = pow(0.5 + 0.5 * cos(a * 2.0), 2.5), dust = noise3(vec3(cos(a) * 2.2, sin(a) * 2.2, r * 5.0 - t * 0.06));
    vec3 hue = mix(vec3(0.75, 1.00, 0.90), mix(vec3(0.10, 0.85, 0.70), vec3(0.34, 0.12, 0.95), smoothstep(0.45, 1.05, r)), smoothstep(0.25, 0.50, r));
    sum += hue * (arms * 0.85 + 0.12) * (0.25 + 1.5 * dust * dust) * smoothstep(1.25, 0.25, r) * hole;
    sum += vec3(0.80, 1.25, 1.10) * exp(-pow((r - 0.285) / 0.040, 2.0)) * (1.0 + 0.9 * cos(atan(q.y, q.x) + t * 0.5)); // the ring right around it, brighter on the side that comes towards you
    for (int i = 0; i < 5; i++) { // stars, what lies deeper moves less with the camera
        float deep = float[5](0.5, 1.4, 2.8, 5.0, 9.0)[i], wide = 16.0 / (1.0 + deep * 0.35); // pixels per block, so that they do not get too small down there
        ivec2 cell = ivec2(floor((at + slide * deep + float(i) * 13.7) * wide));
        float r0 = hashCell(ivec3(cell, 400 + i)), r1 = hashCell(ivec3(cell, 420 + i));
        if (r0 < float[5](0.002, 0.005, 0.008, 0.010, 0.012)[i]) sum += mix(vec3(0.45, 1.00, 0.88), vec3(0.75, 0.62, 1.00), step(0.55, r1)) * (0.15 + 2.6 * r1 * r1 * r1 * r1) * (0.75 + 0.25 * sin(t * (0.8 + 1.6 * r1) + r0 * 900.0)) * mix(1.0, hole, float(i > 0)) * (1.0 - 0.1 * float(i));
    }
    // Light runs down the four sides of the shaft
    vec2 w = (sign(slide) * size - at) / slide;
    float down = min(w.x, w.y);
    if (down < 6.0) {
        vec2 on = at + slide * down;
        ivec2 cell = ivec2(floor(vec2(w.x < w.y ? on.y : on.x, down) * 16.0));
        int side = w.x < w.y ? slide.x > 0.0 ? 0 : 1 : slide.y > 0.0 ? 2 : 3;
        float h = hashCell(ivec3(cell.x, side, 440)), y = (float(cell.y) + 0.5) / 16.0, trail = pow(fract(-y * (0.35 + 0.3 * h) + t * (0.10 + 0.16 * h) + h * 17.0), 5.0);
        float fog = noise2(vec2(float(cell.x) / 16.0 * 1.6 + float(side) * 9.0, y * 0.8 - t * 0.18));
        sum += mix(vec3(0.16, 0.95, 0.78), vec3(0.42, 0.20, 1.00), smoothstep(0.1, 2.2, y)) * (fog * fog * 0.55 + trail * step(0.45, hashCell(ivec3(cell.x, side, 441))) * 0.9) * exp(-y * 1.1);
    }
    return sum;
}
// What a ray sees of one that it hit. False: that was something else
bool portalSeen(uint word, vec3 pos, vec3 n, vec3 v, out vec4 seen) {
    bool nether = isPortal(word, NETHER);
    seen = vec4(0.0);
    if (!nether && !isPortal(word, END)) return false;
    Opening o = openingAt(pos, n, nether ? NETHER : END);
    vec2 slide = vec2(dot(v, o.across), dot(v, o.along)) / max(abs(dot(v, n)), 0.16);
    seen = nether ? netherPortal(o.at, o.size, slide) : vec4(endPortal(o.at, o.size, slide), 1.0);
    return true;
}

layout(local_size_x = 8, local_size_y = 8) in;
layout(std430, binding = 10) buffer Mirrored { uvec4 mirrored[]; }; // see lib/mirrored.glsl
layout(push_constant) uniform Push { uint width, height, room, pad; };
const uint EMPTY = 0u, SKY = 2u, DONE = 3u, OPEN = 4u; // OPEN = the sky, and nothing of it is hidden
const int MIRRORS = 8; // one after the other. Metal and polished blocks stop at the third
const int LOOKS = 4;   // rays for the light of what they show. Nothing averages it later, one is far too noisy

// Share of light that it mirrors and roughness, by shine. The same as in lib/gbuffer.fsh
const vec2 SHINE[8] = vec2[8](vec2(0.0), vec2(1.0, 0.26), vec2(1.0, 0.34), vec2(1.0, 0.50), vec2(0.04, 0.36), vec2(0.06, 0.16), vec2(0.06, 0.16), vec2(1.0, 0.0));

int looks = LOOKS;
float sunShare; // of the light that shade() found
vec3 shade(Hit h, vec3 way, float skyVis, vec3 through) {
    sunShare = 0.0;
    vec4 portal;
    if (portalSeen(h.data, fromVoxel(h.pos), h.normal, way, portal)) return portal.rgb;
    vec3 albedo = hitAlbedo(h);
    float clear = cloudShadow(fromVoxel(h.pos));
    vec3 sun = vec3(0.0), rest = vec3(0.0);
    for (int i = 0; i < looks; i++) {
        rest += sampleLights(h.pos, h.normal, 32u);
        sun += sampleSun(h.pos, h.normal, skyVis);
    }
    vec3 light = (rest + sun * clear) / float(looks) + capped(bouncedAt(h, skyVis), 12.0) + mix(0.004, 0.0001, closedIn) + nightVision * 0.4;
    sunShare = min(lum(sun) * clear / float(looks) / max(lum(light), 1e-6), 1.0);
    return albedo * (light + glowSeen(h, albedo));
}

void main() {
    uvec2 low = gl_GlobalInvocationID.xy;
    if (low.x >= width || low.y >= height) return;
    uint i = low.y * width + low.x, slot = width * height + i * 3u;
    uvec4 seen = gathered[i];
    mirrored[slot] = mirrored[slot + 1u] = mirrored[slot + 2u] = uvec4(0u);
    float depth = uintBitsToFloat(seen.x);
    vec4 g = vec4(unpackUnorm2x16(seen.y), unpackUnorm2x16(seen.z)), material = unpackUnorm4x8(seen.w);
    bool water = isWater(material), fromBelow = isEyeInWater == 1 && water;
    if (depth >= 1.0 || material.g <= 0.01 || (isEyeInWater != 0 && !fromBelow)) return;
    ivec2 px = rayPixel(ivec2(low));
    initRng(px);
    rngState = hash(rngState + 1u); // not the numbers of rt/light.comp again
    vec3 n = decodeNormal(g.xy), pos = (gbufferModelViewInverse * vec4(viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth), 1.0)).xyz, v = normalize(pos);
    if (dot(n, v) > 0.0) n = -n;
    float skyVis = hasSkylight ? smoothstep(0.0, 0.2, g.w) : 1.0;
    bool hand = depth < 0.56;

    if (water && !fromBelow && n.y > 0.5) {
        vec3 d = intoWater(v, n), start = toVoxel(pos) - vec3(0.0, 0.01, 0.0);
        Hit h = look(start, d, 64.0, hand, false);
        if (h.hit) {
            float way = length(h.pos - start);
            vec3 dye = tint;
            float deep = hasSkylight ? smoothstep(0.0, 0.2, g.w - (start.y - h.pos.y) / 15.0) : 1.0; // the game's skylight loses a level per block of water, what is on the screen is lit by that
            vec3 c = shade(h, d, deep, vec3(1.0)) * dye;
            mirrored[slot + 2u] = floatBitsToUint(vec4(any(isnan(c)) ? vec3(0.0) : c, h.texel.x < 0 ? -way : way));
            mirrored[slot + 2u].r = (mirrored[slot + 2u].r & ~255u) | uint(sunShare * 255.0 + 0.5); // in digits of red that nobody sees. composite1.fsh knows how the waves bundle the sun
        }
    }

    if (isGlass(material) && !hand) {
        Glass view = lookInto(pos, v, n);
        Hit h;
        h.hit = false;
        float way = 0.0;
        vec3 start = toVoxel(pos) - view.side * 0.002;
        h = look(start, view.into, view.len + 0.01, false, false); // the sides of the frame, and what touches the back
        way = length(h.pos - start);
        if (!h.hit) {
            start = toVoxel(view.back) - view.side * 0.002;
            h = look(start, view.way, 1e9, false, false);
            way = view.len + length(h.pos - start);
        }
        if (h.hit) {
            vec3 dye = tint, c = shade(h, view.way, skyVis, vec3(1.0)) * dye;
            mirrored[slot + 2u] = floatBitsToUint(vec4(any(isnan(c)) ? vec3(0.0) : c, way));
        }
    }

    if (fromBelow && waterFresnel(abs(dot(n, v)), true) < 0.02 + 1e-3) return; // looking straight out, nothing worth a ray
    float a = water ? 0.0 : (1.0 - material.a) * (1.0 - material.a), first = 0.0;
    bool rough = a > 0.0025;
    if (rough) looks = 2; // soft ones are averaged later, over many frames
    vec3 r = mirrorDir(v, n, a), o = toVoxel(pos) + n * 0.01, sum = vec3(0.0), through = vec3(1.0);
    uint left = DONE;
    for (int k = 0; k < MIRRORS; k++) {
        seeWater = isEyeInWater == 0;
        Hit h = look(o, r, 1e9, hand, true);
        seeWater = false;
        uint shiny = shine; // the rays for its light set both again
        through *= tint;
        float skyVis = skyAtEnd(skyVis, o, r, h);
        if (!h.hit) { left = skyVis >= 1.0 ? OPEN : SKY; break; }
        if (k == 0) first = length(h.pos - o) + 0.01;
        if (h.data == WATER_WORD) { // shortcut: seen in a mirror water has no ground
            vec3 p = fromVoxel(h.pos), wave = waterNormal(p.xz + cameraPosition.xz, length(p) + first);
            if (dot(wave, r) > -0.02) wave = vec3(0.0, 1.0, 0.0);
            float f = waterFresnel(min(-dot(wave, r), 1.0), false);
            sum += through * (1.0 - f) * waterScatter(WATER_TINT, skyVis);
            through *= f;
            r = reflect(r, wave);
            r.y = abs(r.y);
        } else {
            bool mirror = shiny == 7u, metal = !mirror && SHINE[shiny].x > 0.5, last = k == MIRRORS - 1 || (k >= 2 && !mirror);
            if (shiny == 0u) {
                float gone = edgeAmount(length(fromVoxel(h.pos))); // as much as the camera sees of it no more
                sum += through * shade(h, r, skyVis, through) * (1.0 - gone);
                through *= gone;
                if (gone > 0.0) left = skyVis >= 1.0 ? OPEN : SKY;
                break;
            }
            vec3 f0 = metal ? hitAlbedo(h) : vec3(SHINE[shiny].x), f = f0 + (max(vec3(1.0 - SHINE[shiny].y), f0) - f0) * pow(1.0 - min(-dot(h.normal, r), 1.0), 5.0);
            if (!mirror || last) sum += through * shade(h, r, skyVis, through) * (metal ? last ? 0.6 : 0.22 : 1.0); // the last metal has nothing to mirror
            if (last) break;
            through *= f;
            if (max(through.r, max(through.g, through.b)) < 0.03) break;
            r = mirrorDir(r, h.normal, SHINE[shiny].y * SHINE[shiny].y);
            if (!mirror) rough = true;
        }
        o = h.pos + h.normal * 0.005;
        hand = false;
        if (k == MIRRORS - 1) { left = SKY; r = normalize(vec3(r.x, abs(r.y) + 0.01, r.z)); } // the last water mirrors the sky, whatever is in between
    }
    if (rough) sum = capped(sum, 5.0); // one lucky ray must not make a spark
    if (any(isnan(sum)) || any(isinf(sum))) sum = vec3(0.0);
    mirrored[slot] = floatBitsToUint(vec4(sum, first));
    mirrored[slot + 1u] = uvec4(packHalf2x16(through.rg), packHalf2x16(vec2(through.b, rough ? 1.0 : 0.0)), packUnorm2x16(encodeNormal(r)), left);
}
