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
#ifdef HAND
uniform int heldItemId;
uniform int heldItemId2;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform bool isRightHanded;
#include "/lib/held.glsl"
float heldGlow(vec3 albedo) { // softer than a placed one, it is right before the eyes
    // Iris names the item only if it has a number as a block, so the side of the screen tells whose it is. A swinging hand reaches beyond the middle
    bool right = gl_FragCoord.x > viewWidth * 0.5;
    int held1 = heldLevel(heldItemId, heldBlockLightValue), held2 = heldLevel(heldItemId2, heldBlockLightValue2), side = right == isRightHanded ? held1 : held2, level = side, item = right == isRightHanded ? heldItemId : heldItemId2;
    if (side == 0 && abs(gl_FragCoord.x / viewWidth - 0.5) < 0.15) { level = max(held1, held2); item = level == held1 ? heldItemId : heldItemId2; }
    if (item == 30) return 0.75 * smoothstep(0.08, 0.20, albedo.b) * smoothstep(1.3, 1.8, albedo.b / max(albedo.g, 0.001)); // tears and crystals, not the black stone
    if (item == 32) return 0.80 * smoothstep(0.55, 0.80, 1.0 - albedo.b / max(albedo.r, 0.001)) * smoothstep(0.05, 0.15, albedo.r); // the lava, not the bucket
    return level < 2 ? 0.0 : item == 25 ? 0.75 : 0.75 * min(float(level) / 10.0, 1.0); // magma hardly lights anything but shines itself
}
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
#include "/lib/room.glsl"
#endif
#ifdef BLOCK_ENTITY
uniform int blockEntityId;
uniform usampler3D voxelTex;
uint lampWord(ivec3 cell) { return texelFetch(voxelTex, cell, 0).r; }
#include "/lib/sky.glsl"
#include "/lib/portal.glsl"
#endif
#ifdef TERRAIN
flat in vec2 tileMid;
flat in vec2 tileHalf;
in vec2 leafSpeed;
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
uniform float damp; // see lib/weather.glsl
#ifdef WATER
#include "/lib/portal.glsl"
#endif
#ifndef FORWARD
uniform usampler3D faceTex;
#endif
#include "/lib/shore.glsl"
#include "/lib/frozen.glsl"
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
#ifdef FORWARD
    airFrom = mix(10.0, 44.0, closedIn);
#endif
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
    bool paint = blockId == 2 && c.a > 0.5;
    if (blockId == 2 && c.a < 0.12) c = vec4(0.62, 0.76, 0.74, 0.12); // the holes in plain glass
#endif
#ifdef SKY
#ifdef UNTEXTURED
    if (renderStage != MC_RENDER_STAGE_STARS) discard;
#endif
    if (inEnd) discard; // lib/sky.glsl draws all of it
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
    float iceRough = 0.0;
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

#ifdef BLOCK_ENTITY
    if (blockEntityId == 60) {
        n = normalize(cross(px, py)); // the game gives it none
        if (dot(n, playerPos) > 0.0) n = -n;
        vec4 seen;
        portalSeen((1u << 24) | END, playerPos, n, normalize(playerPos), seen);
        outColor = vec4(seen.rgb / LIGHT_STRENGTH, 1.0);
        outNormal = vec4(encodeNormal(n), lm);
        outMaterial = vec4(1.0, 0.0, 1.0, 0.5); // see isEyes
        return;
    }
#endif
#ifdef COLOR_ONLY
    outColor = c;
#endif

#ifdef FORWARD
#ifdef WATER
    if (blockId == 37) {
        vec4 seen;
        portalSeen((1u << 24) | NETHER, playerPos, n, normalize(playerPos), seen);
        outColor = vec4(applyFog(seen.rgb, normalize(playerPos), length(playerPos)), seen.a);
        outNormal = vec4(encodeNormal(n), lm);
        outMaterial = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    if (blockId == 1) {
        albedo = waterBody(color.rgb);
        // composite1 colours the water by its depth. Falling water has no depth to speak of, so it keeps some body here
        c.a = 0.04;
        if (abs(n.y) > 0.5) { // seen from below too
            vec2 w = playerPos.xz + cameraPosition.xz, s = surfSlope(w, shoreNear(playerPos));
            n = normalize(waterNormal(w, length(playerPos)) - vec3(s.x, 0.0, s.y)) * sign(n.y);
        } // falling water is as smooth as a sheet of glass
    } else if (blockId == 4 || blockId == 6) {
        Frozen ice = frozen(blockId, floor((playerPos + cameraPosition - n * 0.01) * 16.0) / 16.0, n, 1.0, length(playerPos), vec4(albedo, c.a));
        albedo = ice.albedo;
        c.a = ice.cover;
        iceRough = ice.rough;
    } else if (blockId == 2 || blockId == 3) { // rounded towards the edges of the block but flat again right at them, or what is behind would jump from block to block, and never perfectly flat in between
        // A pane is drawn in several strips, so the edges are those of the block and not of the piece
        vec3 w = playerPos + cameraPosition, t = abs(n.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), b = abs(n.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
        vec2 m = vec2(dot(w, t), dot(w, b)), q = fract(m) * 2.0 - 1.0, rim = smoothstep(0.76, 1.0, abs(q));
        vec2 bend = sign(q) * smoothstep(0.70, 0.87, abs(q)) * smoothstep(1.0, 0.87, abs(q)) * 0.012 + (vec2(noise2(m * 1.9), noise2(m * 1.9 + 37.0)) - 0.5) * 0.004;
        n = normalize(n + (t * bend.x + b * bend.y) * smoothstep(40.0, 10.0, length(playerPos)));
        c.a = mix(c.a, min(c.a + 0.3, 0.9), max(rim.x, rim.y) * 0.6); // more glass to look through at the edge
        if (blockId == 3) c.a *= 0.35; // its colour is in the light that comes through, see throughGlass, not painted on
    }
#endif
#ifdef WEATHER
    if (c.b > c.r * 1.3) discard; // final.fsh draws the rain, this is only for snow
#endif
    vec3 so = toVoxel(playerPos) + n * 0.02;
    float sunVis = hasSkylight && c.a > 0.05 && !trace(so, lightDir(), 1e9, ivec3(-1), false).hit ? 1.0 : 0.0;
    vec3 sky = skyRadiance(vec3(0.0, 1.0, 0.0));
#ifdef WATER
    sky = mix(vec3(lum(sky)), sky, blockId == 1 ? 0.35 : 0.10); // white strands of water look white in the shade too, and glass keeps its own colour
#endif
    vec3 light = sky * (hasSkylight ? lm.y * lm.y : 1.0)
        + dyed(lightRadiance()) * max(dot(n, lightDir()), 0.0) * sunVis
        + vec3(1.0, 0.65, 0.35) * pow(lm.x, 4.0) * 1.5 + 0.02 + nightVision * 0.4;
#ifdef HAND
    light += heldGlow(albedo) * heldGlow(albedo) * glowOf(albedo) * LIGHT_STRENGTH;
#endif
    float dist = length(playerPos);
    outColor = vec4(applyFog(albedo * (light + emission * LIGHT_STRENGTH), playerPos / dist, dist), c.a);
#elif !defined SKY && !defined COLOR_ONLY
#ifdef TERRAIN
    vec2 at = uv;
    vec3 grain = floor((playerPos + cameraPosition - n * 0.01) * 16.0) / 16.0; // the pixel of the texture, in the world
    if (blockId == 29) { // what glows below the crust creeps along, one pixel at a time
        vec2 size = vec2(textureSize(gtexture, 0)), texel = floor(uv * size), low = round((tileMid - tileHalf) * size), wide = max(round(tileHalf * 2.0 * size), vec2(1.0));
        vec3 q = grain * 2.6 + frameTimeCounter * vec3(0.04, -0.055, 0.03);
        texel += round((vec2(noise3(q), noise3(q + 31.0)) - 0.5) * 2.4);
        at = (low + mod(texel - low, wide) + 0.5) / size;
        albedo = toLinear(color.rgb * textureGrad(gtexture, at, ux, uy).rgb);
    }
    if (blockId == 10 && abs(tileHalf.x * float(textureSize(gtexture, 0).x) - tileHalf.y * float(textureSize(gtexture, 0).y)) < 0.1) { // not where its picture is turned the way it flows
        vec2 size = vec2(textureSize(gtexture, 0)), texel = floor(uv * size), low = round((tileMid - tileHalf) * size), wide = max(round(tileHalf * 2.0 * size), vec2(1.0));
        vec2 q = abs(n.y) > 0.5 ? grain.xz : vec2(grain.x + grain.z, grain.y);
        texel += round((vec2(noise2(q * 0.13), noise2(q * 0.13 + 57.0)) - 0.5) * 60.0 + (vec2(noise2(q * 0.55 + 11.0), noise2(q * 0.55 + 83.0)) - 0.5) * 11.0);
        at = (low + mod(texel - low, wide) + 0.5) / size;
        albedo = mix(toLinear(color.rgb * textureGrad(gtexture, at, ux, uy).rgb), toLinear(color.rgb * textureLod(gtexture, tileMid, 4.0).rgb), mix(0.50, 0.90, smoothstep(6.0, 50.0, length(playerPos))));
        vec2 s = (floor(q * 16.0) + 0.5) / 16.0; // brighter streams a few blocks wide, in the same pixels as the picture
        vec2 w = vec2(noise2(s * 0.35 + frameTimeCounter * 0.020), noise2(s * 0.35 + 41.0 - frameTimeCounter * 0.017)) - 0.5;
        float flow = noise2(s * 0.42 + w * 2.6) * 0.55 + noise2(s * 1.15 + w * 4.0 + frameTimeCounter * 0.03) * 0.30 + noise2(s * 3.1 - w * 5.0) * 0.15;
        albedo *= mix(vec3(0.82, 0.55, 0.40), vec3(1.08, 1.32, 1.20), smoothstep(0.30, 0.70, flow));
    }
    if (blockId == 10) { // hotter and cooler currents drift through it
        float t = frameTimeCounter, heat;
        if (abs(n.y) > 0.5) {
            vec2 q = grain.xz * 0.045 + t * vec2(0.006, 0.004);
            q += (vec2(noise2(q * 1.7 + 3.0), noise2(q * 1.7 + 29.0)) - 0.5) * 1.6; // they wind around each other
            heat = noise2(q) * 0.50 + noise3(vec3(q * 3.1, t * 0.03)) * 0.30 + noise3(vec3(q * 8.3, t * 0.05)) * 0.20;
        } else heat = 0.25 + 0.75 * noise3(vec3(grain.x * 1.1, grain.y * 0.20 + t * 0.6, grain.z * 1.1));
        albedo *= mix(vec3(0.72, 0.42, 0.26), vec3(1.18, 1.22, 1.00), smoothstep(0.26, 0.70, heat));
    }
    float turn = ux.x * uy.y - ux.y * uy.x;
    if (blockId == 38 || blockId == 39) {
        Frozen ice = frozen(blockId, grain, n, lum(albedo) / max(lum(toLinear(textureLod(gtexture, tileMid, 4.0).rgb * color.rgb)), 0.01), length(playerPos), vec4(albedo, 1.0));
        albedo = ice.albedo;
        iceRough = ice.rough;
    }
    bool snow = blockId == 5 || (blockId == 7 && lum(albedo) > (albedo.b > albedo.r * 1.08 ? 0.25 : 0.45)); // the white pixels of grass under snow
    if (snow) { // wind has pressed it into low waves. Fresh snow is less white than its texture, or the sun would leave nothing of it to see
        vec2 q = abs(n.y) > 0.5 ? grain.xz : vec2(grain.x + grain.z, grain.y);
        float wave = noise2(vec2(q.x * 0.9 + q.y * 0.5, q.y * 2.6 - q.x * 1.2)) * 0.6 + noise2(q * 0.35 + 20.0) * 0.4, speck = hashCell(ivec3(floor(q * 16.0 + 0.51), 311));
        albedo = mix(vec3(0.53, 0.59, 0.67), vec3(0.73, 0.76, 0.79), smoothstep(0.20, 0.75, wave)) * (0.95 + 0.10 * speck) * pow(max(lum(albedo), 0.01), 1.6);
    }
    float film = 0.0, puddle = 0.0, washed = n.y > -0.5 && blockId != 10 && lm.y > 0.8 ? shoreWet(grain, n.y > 0.9 ? vec3(0.0) : n) : 0.0;
    albedo *= 1.0 - 0.45 * washed;
    if (damp * rainHere > 0.02 && n.y > 0.9 && blockId != 10) {
        vec2 p = playerPos.xz + cameraPosition.xz;
        float dist = length(playerPos), wet = damp * rainHere * smoothstep(0.88, 0.96, lm.y); // skylight stands in for "rained on"
        puddle = smoothstep(-0.30, 0.16, noise2(p * 0.23) * 0.65 + noise2(p * 0.9) * 0.35 - mix(1.05, 1.05 - 0.56 * PUDDLES, smoothstep(0.25, 0.95, wet))); // they shrink from the edge
        albedo *= mix(1.0, 0.55, max(smoothstep(0.0, 0.35, wet - 0.50 * noise2(p * 0.55 + 9.0)), puddle * 0.9)); // dries in patches
        if (color.g <= max(color.r, color.b) * 1.03 && emission < 0.5 && blockId != 2 && blockId != 36 && (blockId < 40 || blockId > 44)) film = smoothstep(0.02, 0.35, wet - 0.12 * noise2(p * 0.55 + 9.0)); // grass swallows it. All of the ground is wet before there are puddles
        if (puddle > 0.5) {
            vec2 s = rainRings(p, dist) * 1.05 * smoothstep(0.5, 0.8, puddle);
            n = normalize(vec3(-s.x, 1.0, -s.y));
        }
    }
#else
    // Raindrops hitting the ground come as saturated blue pixels, final.fsh draws its own
    if (rainStrength > 0.0 && c.b > 0.6 && c.b > c.g * 1.8 && c.b > c.r * 2.5) discard;
#endif
#ifdef TERRAIN
    albedo = faded(albedo, max(blockId == 40 ? autumn(albedo) : 0.0, autumn(toLinear(color.rgb))));
    if (color.g > max(color.r, color.b) * 1.03) albedo = mix(vec3(lum(albedo)), albedo, 0.84) * vec3(1.09, 1.0, 0.95); // whatever the biome paints green: real leaves and grass are less of a pure green
    if (color.g > max(color.r, color.b) * 1.03 && blockId != 40) { // meadows are lush here and dry there
        vec2 p = playerPos.xz + cameraPosition.xz;
        albedo *= mix(vec3(1.22, 1.04, 0.80), vec3(0.80, 0.93, 0.92), smoothstep(0.25, 0.75, noise2(p * 0.055 + 50.0) * 0.6 + noise2(p * 0.21) * 0.4));
    }
#endif
    outColor = vec4(albedo, c.a);
#endif

#ifdef HAS_GBUFFER
    float glow = blockId == 12 ? emission * 0.6 : isFire(blockId) ? emission * sqrt(fireShare(albedo)) : emission;
#ifdef TERRAIN
    if (blockId == 24 || blockId == 25) glow = min(sqrt(oreSpeck(blockId, albedo) * (0.045 + 0.25 * emission) / max(glowOf(albedo), 0.03)), 1.0); // evened out against what deferred8 does with dark colours
#endif
#if defined TERRAIN && !defined FORWARD
    if (blockId == 29 || blockId == 35) { // brighter and darker waves run through the cracks of magma, and slowly down crying obsidian
        float t = frameTimeCounter, wave = blockId == 29 ? noise3(grain * 1.5 + t * vec3(0.12, -0.18, 0.10)) : noise3(grain * vec3(3.0, 1.2, 3.0) + vec3(0.0, t * 0.55, 0.0));
        float lit = blockId == 29 ? smoothstep(0.20, 0.50, albedo.r) * mix(1.2, 2.6, smoothstep(0.25, 0.75, wave)) : smoothstep(0.10, 0.18, albedo.b) * mix(0.35, 1.0, smoothstep(0.30, 0.70, wave));
        if (blockId == 35) { outColor.rgb = mix(albedo, albedo * vec3(2.0, 3.0, 1.1), lit); lit *= 1.8; } // tears, a warmer violet than the texture
        glow = min(sqrt(lit * 0.55 / max(glowOf(albedo), 0.03)), 1.0);
    }
#endif
#ifdef HAND
    glow = heldGlow(albedo);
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
    rough = iceRough;
#else
#if defined TERRAIN && !defined FORWARD
    if (blockId == 36) f0 = 1.0;
    else if (puddle > 0.5 || washed > 0.5) f0 = 0.04;
    else if (blockId == 2) f0 = GLASS_F0;
    else if (blockId != 10 && (blockId < 40 || blockId > 44) && (emission < 0.5 || blockId == 35)) {
        bool shiny = blockId >= 30, ice = blockId >= 38;
        if (shiny) {
        f0 = blockId < 33 ? 1.0 : blockId == 33 || blockId == 38 ? 0.04 : 0.06;
        // The texture stands in for the height of the surface: its bright parts are worn smooth, its dark lines are dents
        float mean = lum(toLinear(textureLod(gtexture, tileMid, 4.0).rgb * color.rgb));
        rough = float[6](0.26, 0.34, 0.50, 0.36, 0.16, 0.16)[min(blockId - 30, 5)] * mix(1.45, 0.85, smoothstep(0.5, 1.2, lum(albedo) / max(mean, 0.01)));
        if (ice) rough = iceRough;
        }
        vec2 texel = 1.0 / vec2(textureSize(gtexture, 0)), lo = tileMid - tileHalf + texel * 0.5, hi = tileMid + tileHalf - texel * 0.5;
        vec2 slope = vec2(lum(textureLod(gtexture, clamp(at + vec2(texel.x, 0.0), lo, hi), 0.0).rgb) - lum(textureLod(gtexture, clamp(at - vec2(texel.x, 0.0), lo, hi), 0.0).rgb),
            lum(textureLod(gtexture, clamp(at + vec2(0.0, texel.y), lo, hi), 0.0).rgb) - lum(textureLod(gtexture, clamp(at - vec2(0.0, texel.y), lo, hi), 0.0).rgb));
        if (abs(turn) > 0.0) {
            vec3 t = normalize((px * uy.y - py * ux.y) * sign(turn)), b = normalize((py * ux.x - px * uy.x) * sign(turn));
            n = normalize(n - (t * slope.x + b * slope.y) * (ice ? 0.16 : shiny ? 0.45 : 0.9) * (1.0 - 0.4 * film) * max(1.0 - puddle * 2.0, 0.0) * smoothstep(32.0, 8.0, length(playerPos)));
        }
    }
    if (snow && f0 == 0.0) rough = 1.0 - SNOW_MARK;
    if (film > 0.01 && f0 < 0.5) {
        rough = mix(f0 > 0.0 && puddle <= 0.5 ? rough : 1.0, 0.26, film) * sqrt(max(1.0 - puddle * 1.02, 0.0)); // a puddle gets clearer the deeper it is
        if (rough < 0.05) rough = 0.0;
        f0 = max(f0, film < 0.2 ? 0.012 : mix(0.0275, 0.04, smoothstep(0.2, 0.5, film))); // sets in softly, but never between the two: that is water, see isWater
    }
#endif
#endif
    outNormal = vec4(encodeNormal(n), lm);
#ifdef ENTITY
#ifdef EYES
    outColor.rgb *= albedo / max(max(albedo.r, albedo.g), max(albedo.b, 0.001)); // bright light fades to white, stronger colours stay
    outMaterial = vec4(sqrt(c.a), 0.0, 1.0, 0.5); // see isEyes
#else
    outMaterial = vec4(glow, f0, 1.0, 1.0); // b: moves on its own
    if (entityId == 53 && isEmber(c.rgb)) {
        outColor.rgb *= albedo / max(albedo.r, 0.001);
        outMaterial = vec4(1.0, 0.0, 1.0, 0.5);
    }
#endif
#else
    outMaterial = vec4(glow, f0, 0.0, 1.0 - min(rough, 0.9));
#ifdef TERRAIN
    if (blockId >= 40 && blockId <= 44) {
        vec2 v = (clamp(leafSpeed / LEAF_SPEED, -1.0, 1.0) * 127.0 + 128.0) / 255.0;
        outMaterial = vec4(v.x, 0.0, 0.25, v.y);
    }
#endif
#ifdef WATER
    if (blockId == 2 || blockId == 3) outMaterial.rb = packDye(blockId == 3 ? glassDye(albedo) : vec3(1.0)) + vec2(0.0, paint ? 16.0 / 255.0 : 0.0); // see isPaint
    if (blockId == 1) outMaterial = vec4(color.r, WATER_F0, color.b, color.g); // rest of the material is the biome tint
#endif
#endif
#endif
}
