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
uniform float skyRain; // follows rainStrength slowly, see shaders.properties: the game changes the weather within 5 seconds
uniform float cold; // 1 in snowy lands, follows slowly
uniform float rainHere; // 1 where it rains, 0 in dry and in snowy biomes, follows slowly
uniform int biome_precipitation; // where the camera is: 0 dry, 1 rain, 2 snow
uniform float viewWidth;
uniform float viewHeight;
uniform float far;
uniform float frameTimeCounter;
uniform float frameTime;
uniform float nightVision;
uniform float blindness;
uniform float darknessFactor;
uniform int frameCounter;
uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;
uniform bool hasSkylight;
uniform bool inEnd; // The End, see shaders.properties
uniform bool inNether;
uniform float inCrimson; // see shaders.properties
uniform float inWarped;
uniform float inSoul;
uniform float inBasalt;
uniform int worldDay;
uniform int moonPhase; // 0 full, 4 new, 6 half and growing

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
