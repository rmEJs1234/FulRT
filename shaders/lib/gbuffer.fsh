#include "/lib/common.glsl"
uniform sampler2D gtexture;
uniform float alphaTestRef;
uniform vec4 entityColor;
uniform int renderStage;
#ifdef LIGHTNING
uniform vec4 lightningBoltPosition;
#endif
#ifdef ENTITY
uniform int entityId;
#endif
in vec2 uv;
in vec2 lm;
in vec4 color;
in vec3 normal;
in vec3 playerPos;
flat in int blockId;
flat in float emission;

#ifdef FORWARD
#include "/lib/trace.glsl"
#endif
#ifdef TERRAIN
flat in vec2 tileMid;
flat in vec2 tileHalf;
in vec2 leafSpeed;
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
uniform float damp; // see lib/weather.glsl
#ifdef WATER
#include "/lib/shore.glsl"
#elif !defined FORWARD
#include "/lib/relief.glsl"
#endif
#endif

#if defined SKY || defined COLOR_ONLY || (defined FORWARD && !defined WATER)
/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 outColor;
#else
/* RENDERTARGETS: 0,1,2 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outNormal;
layout(location = 2) out vec4 outMaterial;
#define HAS_GBUFFER
#endif

void main() {
#ifdef LIGHTNING
    if (lightningBoltPosition.w > 0.5) discard; // lib/weather.glsl draws a better one
#endif
    vec4 c = color;
#ifndef UNTEXTURED
    c *= texture(gtexture, uv);
#endif
#ifdef ENTITY
    c.rgb = mix(c.rgb, entityColor.rgb, entityColor.a);
#endif
#ifdef WATER
    if (blockId == 2 && c.a < 0.12) c = vec4(0.62, 0.76, 0.74, 0.12); // the holes in plain glass
#endif
#ifdef SKY
#ifdef UNTEXTURED
    if (renderStage != MC_RENDER_STAGE_STARS) discard;
#endif
    outColor = vec4(toLinear(c.rgb) * 3.5, c.a);
    return;
#else
#ifndef COLOR_ONLY
    if (c.a < alphaTestRef) discard;
#endif
    vec3 albedo = toLinear(c.rgb);
#if !defined TERRAIN && !defined ENTITY
    if (isEyeInWater == 1 && renderStage == MC_RENDER_STAGE_PARTICLES) albedo = vec3(0.55, 0.75, 0.66) * (0.4 + 0.6 * lum(albedo)); // the game's specks are purple
#endif
    vec3 n = length(normal) > 0.1 ? normalize(normal) : vec3(0.0, 1.0, 0.0);
#endif
#if defined HAS_GBUFFER || defined FORWARD
    vec3 px = dFdx(playerPos), py = dFdy(playerPos);
    vec2 ux = dFdx(uv), uy = dFdy(uv);
#ifdef VOXELRT_DLSS
    if (ivec2(gl_FragCoord.xy) != rayPixel(ivec2(gl_FragCoord.xy) / RT_STRIDE)) { // DLSS only takes the traced pixels, the others need nothing but their depth
        outColor = vec4(0.0);
#ifdef HAS_GBUFFER
        outNormal = vec4(0.0);
#ifdef ENTITY
        outMaterial = vec4(1.0);
#else
        outMaterial = vec4(0.0);
#endif
#endif
        return;
    }
#endif
#endif

#ifdef COLOR_ONLY
    outColor = c;
#endif

#ifdef FORWARD
#ifdef WATER
    if (blockId == 1) {
        albedo = toLinear(color.rgb) * 0.25;
        // composite1 colours the water by its depth. Falling water has no depth to speak of, so it keeps some body here
        c.a = n.y > 0.5 ? 0.04 : 0.45;
        if (abs(n.y) > 0.5) { // seen from below too
            vec2 w = playerPos.xz + cameraPosition.xz, s = surfSlope(w, shoreNear(playerPos));
            n = normalize(waterNormal(w, length(playerPos)) - vec3(s.x, 0.0, s.y)) * sign(n.y);
        }
        else { // ripples running down falling water
            vec3 w = playerPos + cameraPosition;
            bool x = abs(n.x) > abs(n.z);
            vec2 m = vec2(x ? w.z : w.x, w.y * 0.5 + mod(frameTimeCounter, 1000.0) * 1.6) * 3.0, r = vec2(noise2(m), noise2(m + 37.0)) - 0.5;
            n = normalize(n + (x ? vec3(0.0, r.y * 0.5, r.x) : vec3(r.x, r.y * 0.5, 0.0)) * 0.22 * smoothstep(40.0, 10.0, length(playerPos)));
        }
    } else if (blockId == 2 || blockId == 3) { // rounded towards the edges of the block, and never perfectly flat in between
        vec2 q = (uv - tileMid) / max(tileHalf, vec2(1e-6)), rim = smoothstep(0.76, 1.0, abs(q));
        vec3 w = playerPos + cameraPosition;
        vec2 m = abs(n.y) > 0.5 ? w.xz : abs(n.x) > 0.5 ? w.zy : w.xy;
        vec2 bend = sign(q) * rim * 0.28 + (vec2(noise2(m * 1.9), noise2(m * 1.9 + 37.0)) - 0.5) * 0.07;
        float turn = ux.x * uy.y - ux.y * uy.x;
        if (abs(turn) > 0.0) {
            vec3 t = normalize((px * uy.y - py * ux.y) * sign(turn)), b = normalize((py * ux.x - px * uy.x) * sign(turn));
            n = normalize(n + (t * bend.x + b * bend.y) * smoothstep(40.0, 10.0, length(playerPos)));
        }
        c.a = mix(c.a, min(c.a + 0.3, 0.9), max(rim.x, rim.y) * 0.6); // more glass to look through at the edge
    }
#endif
#ifdef WEATHER
    if (c.b > c.r * 1.3) discard; // final.fsh draws the rain, this is only for snow
#endif
    vec3 so = toVoxel(playerPos) + n * 0.02;
    float sunVis = hasSkylight && c.a > 0.05 && !trace(so, lightDir(), 1e9, ivec3(-1), false).hit ? 1.0 : 0.0;
    vec3 light = skyRadiance(vec3(0.0, 1.0, 0.0)) * (hasSkylight ? lm.y * lm.y : 1.0)
        + dyed(lightRadiance()) * max(dot(n, lightDir()), 0.0) * sunVis
        + vec3(1.0, 0.65, 0.35) * pow(lm.x, 4.0) * 1.5 + 0.02 + nightVision * 0.4;
    float dist = length(playerPos);
    outColor = vec4(applyFog(albedo * (light + emission * LIGHT_STRENGTH), playerPos / dist, dist), c.a);
#elif !defined SKY && !defined COLOR_ONLY
#ifdef TERRAIN
    vec2 at = uv;
    vec3 wall = vec3(0.0);
    float turn = ux.x * uy.y - ux.y * uy.x, eyeDist = length(playerPos), carved = smoothstep(26.0, 12.0, eyeDist);
    if (carved > 0.0 && turn != 0.0 && (blockId < 2 || blockId == 5 || (blockId >= 24 && blockId <= 25)) && textureLod(gtexture, tileMid, 4.0).a > 0.99) { // not where a texture has holes
        Relief r = relief(uv, tileMid, tileHalf, (px * uy.y - py * ux.y) / turn, (py * ux.x - px * uy.x) / turn, n, playerPos / eyeDist, lightDir(), carved);
        at = (vec2(r.texel) + 0.5) / vec2(textureSize(gtexture, 0));
        wall = r.wall;
        if (blockId == 5 && abs(n.y) < 0.5) { // the side of a grass block has a raw green under its painted grass, looking in from the side must not uncover it
            vec3 raw = texelFetch(gtexture, r.texel, 0).rgb;
            if (raw.g > raw.r * 1.1) { r.texel = ivec2(uv * vec2(textureSize(gtexture, 0))); at = uv; wall = vec3(0.0); }
        }
        if (r.texel != ivec2(uv * vec2(textureSize(gtexture, 0)))) albedo = toLinear(color.rgb * textureGrad(gtexture, at, ux, uy).rgb);
        albedo *= (1.0 - 0.30 * r.low * carved) * (hasSkylight ? mix(1.0, 0.5, (1.0 - r.lit) * carved * smoothstep(0.8, 0.95, lm.y) * (1.0 - skyRain)) : 1.0); // shortcut: darkens the colour, so shaded blocks have these small sun shadows too
    }
    float puddle = 0.0;
    if (damp > 0.02 && biome_precipitation == 1 && n.y > 0.9 && blockId != 10) {
        vec2 p = playerPos.xz + cameraPosition.xz;
        float dist = length(playerPos), wet = damp * smoothstep(0.88, 0.96, lm.y); // skylight stands in for "rained on"
        puddle = smoothstep(-0.05, 0.05, noise2(p * 0.23) * 0.65 + noise2(p * 0.9) * 0.35 - mix(1.05, 0.55, smoothstep(0.0, 0.85, wet))); // they shrink from the edge
        albedo *= mix(1.0, 0.55, max(smoothstep(0.0, 0.35, wet - 0.50 * noise2(p * 0.55 + 9.0)), puddle * 0.9)); // dries in patches
        if (puddle > 0.5) {
            vec2 s = rainRings(p, dist);
            n = normalize(vec3(-s.x, 1.0, -s.y));
        }
    }
#else
    // Raindrops hitting the ground come as saturated blue pixels, final.fsh draws its own
    if (rainStrength > 0.0 && c.b > 0.6 && c.b > c.g * 1.8 && c.b > c.r * 2.5) discard;
#endif
#ifdef TERRAIN
    if (color.g > max(color.r, color.b) * 1.03) albedo = mix(vec3(lum(albedo)), albedo, 0.84) * vec3(1.09, 1.0, 0.95); // whatever the biome paints green: real leaves and grass are less of a pure green
    if (color.g > max(color.r, color.b) * 1.03 && blockId != 40) { // meadows are lush here and dry there
        vec2 p = playerPos.xz + cameraPosition.xz;
        albedo *= mix(vec3(1.22, 1.04, 0.80), vec3(0.80, 0.93, 0.92), smoothstep(0.25, 0.75, noise2(p * 0.055 + 50.0) * 0.6 + noise2(p * 0.21) * 0.4));
    }
#endif
    outColor = vec4(albedo, c.a);
#endif

#ifdef HAS_GBUFFER
    float glow = emission;
#ifdef TERRAIN
    if (blockId == 24 || blockId == 25) glow = min(sqrt(oreSpeck(blockId, albedo) * (0.045 + 0.25 * emission) / max(smoothstep(0.05, 0.6, lum(albedo)), 0.03)), 1.0); // evened out against what deferred8 does with dark colours
#endif
#ifdef GLOW
    glow = 1.0;
#endif
#ifdef ENTITY
    if (entityId == 50) glow = 1.0; // flames on a burning body
#endif
    float f0 = 0.0, rough = 0.0;
#ifdef WATER
    f0 = blockId == 2 || blockId == 3 ? GLASS_F0 : 0.04;
#else
#if defined TERRAIN && !defined FORWARD
    if (puddle > 0.5) f0 = 0.04;
    else if (blockId == 2) f0 = GLASS_F0;
    else if (blockId != 10 && (blockId < 40 || blockId > 44) && emission < 0.5) {
        bool shiny = blockId >= 30;
        if (shiny) {
        f0 = blockId < 33 ? 1.0 : blockId == 33 ? 0.04 : 0.06;
        // The texture stands in for the height of the surface: its bright parts are worn smooth, its dark lines are dents
        float mean = lum(toLinear(textureLod(gtexture, tileMid, 4.0).rgb * color.rgb));
        rough = float[5](0.26, 0.34, 0.50, 0.36, 0.16)[blockId - 30] * mix(1.45, 0.85, smoothstep(0.5, 1.2, lum(albedo) / max(mean, 0.01)));
        }
        vec2 texel = 1.0 / vec2(textureSize(gtexture, 0)), lo = tileMid - tileHalf + texel * 0.5, hi = tileMid + tileHalf - texel * 0.5;
        vec2 slope = vec2(lum(textureLod(gtexture, clamp(at + vec2(texel.x, 0.0), lo, hi), 0.0).rgb) - lum(textureLod(gtexture, clamp(at - vec2(texel.x, 0.0), lo, hi), 0.0).rgb),
            lum(textureLod(gtexture, clamp(at + vec2(0.0, texel.y), lo, hi), 0.0).rgb) - lum(textureLod(gtexture, clamp(at - vec2(0.0, texel.y), lo, hi), 0.0).rgb));
        if (wall != vec3(0.0)) n = normalize(n + wall * 0.75 * carved); // not all the way round: light rays start on the flat face, and what faces away from the only lamp would be black
        else if (abs(turn) > 0.0) {
            vec3 t = normalize((px * uy.y - py * ux.y) * sign(turn)), b = normalize((py * ux.x - px * uy.x) * sign(turn));
            n = normalize(n - (t * slope.x + b * slope.y) * (shiny ? 0.45 : 0.9) * smoothstep(32.0, 8.0, length(playerPos)));
        }
    }
#endif
#endif
    outNormal = vec4(encodeNormal(n), lm);
#ifdef ENTITY
    outMaterial = vec4(glow, f0, 1.0, 1.0); // b: moves on its own
#else
    outMaterial = vec4(glow, f0, 0.0, 1.0 - min(rough, 0.9));
#ifdef TERRAIN
    if (blockId >= 40 && blockId <= 44) {
        vec2 v = (clamp(leafSpeed / LEAF_SPEED, -1.0, 1.0) * 127.0 + 128.0) / 255.0;
        outMaterial = vec4(v.x, 0.0, 0.25, v.y);
    }
#endif
#ifdef WATER
    if (blockId == 1) outMaterial = vec4(color.r, WATER_F0, color.b, color.g); // rest of the material is the biome tint
#endif
#endif
#endif
}
