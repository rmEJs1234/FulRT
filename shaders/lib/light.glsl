// Light that reaches one pixel: indirect + block light, and one shadow ray towards the sun. Used by deferred.fsh and by rt/light.comp
uniform vec3 relativeEyePosition; // player to camera, not zero in third person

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
