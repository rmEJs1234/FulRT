// The colours of the finished picture, like a colourist would set them for the hour, the weather and the land. Needs common.glsl and room.glsl.
// prepare1.csh puts all of it into one table (LUT), final.fsh only looks colours up there
uniform float landHeat, landWet; // the biome's temperature and rainfall, slowly following the player, see shaders.properties. Works for biomes of mods as well

struct Look { vec3 dark, bright; float contrast, colour; }; // tint of the shadows and of the lights
Look blend(Look a, Look b, float t) { return Look(mix(a.dark, b.dark, t), mix(a.bright, b.bright, t), mix(a.contrast, b.contrast, t), mix(a.colour, b.colour, t)); }

Look lookNow() {
    if (inNether) return Look(ofLand(vec3(1.10, 0.97, 0.90), vec3(1.16, 0.90, 0.95), vec3(0.88, 1.01, 1.12), vec3(0.86, 1.00, 1.16), vec3(0.98, 0.99, 1.05)),
        ofLand(vec3(1.06, 1.00, 0.89), vec3(1.07, 0.98, 0.91), vec3(1.02, 1.02, 0.95), vec3(0.98, 1.01, 1.00), vec3(1.05, 1.00, 0.92)),
        ofLand(vec3(0.34), vec3(0.36), vec3(0.32), vec3(0.34), vec3(0.42)).x, ofLand(vec3(1.02), vec3(1.10), vec3(1.14), vec3(0.94), vec3(0.84)).x);
    if (!hasSkylight) { // Nether and End: shadows take the colour of the air there
        vec3 air = fogColor / max(lum(fogColor), 0.02);
        return Look(pow(clamp(air, 0.3, 2.5), vec3(0.22)), vec3(1.05, 1.00, 0.93), 0.30, 1.10);
    }
    if (inEnd) return Look(vec3(0.93, 0.95, 1.15), vec3(1.01, 1.00, 1.02), 0.32, 1.08);
    float s = sunDir().y;
    Look l = Look(vec3(0.95, 0.99, 1.07), vec3(1.03, 1.00, 0.95), 0.22, 1.12); // day
    l = blend(l, Look(vec3(0.93, 0.96, 1.08), mix(vec3(1.11, 0.98, 0.79), vec3(1.05, 1.00, 0.90), smoothstep(0.04, 0.15, s)), 0.44, 1.12), smoothstep(0.42, 0.20, s) * smoothstep(-0.10, 0.00, s)); // golden hour
    l = blend(l, Look(vec3(0.90, 0.95, 1.15), vec3(1.08, 0.97, 0.96), 0.32, 1.08), smoothstep(0.02, -0.08, s)); // blue hour
    l = blend(l, Look(vec3(0.90, 0.97, 1.13), vec3(1.07, 1.00, 0.88), 0.20, 0.98), smoothstep(-0.12, -0.26, s)); // night: blue against the gold of lamps
    float dry = smoothstep(1.1, 1.8, landHeat) * smoothstep(0.30, 0.05, landWet), lush = smoothstep(0.65, 0.90, landWet) * smoothstep(0.60, 0.85, landHeat), north = smoothstep(0.45, 0.05, landHeat);
    float day = smoothstep(-0.10, 0.20, s) * (1.0 - 0.6 * skyRain);
    l.dark *= mix(vec3(1.0), vec3(1.07, 0.99, 0.91), dry * day) * mix(vec3(1.0), vec3(0.97, 1.01, 0.98), lush * day) * mix(vec3(1.0), vec3(0.93, 0.99, 1.09), north);
    l.bright *= mix(vec3(1.0), vec3(1.05, 1.00, 0.89), dry * day) * mix(vec3(1.0), vec3(1.02, 1.01, 0.93), lush * day) * mix(vec3(1.0), vec3(0.97, 1.00, 1.04), north);
    l.contrast += 0.08 * lush - 0.04 * north;
    l.colour -= 0.10 * north;
    l = blend(l, Look(vec3(0.94, 1.00, 1.06), vec3(0.98, 1.00, 1.02), 0.24, 0.74), skyRain * 0.9);
    l = blend(l, Look(vec3(1.02, 0.99, 0.97), vec3(1.05, 1.00, 0.92), 0.16, 1.04), closedIn); // rooms and caves
    if (isEyeInWater != 0) l = Look(vec3(0.94, 1.01, 1.04), vec3(1.0), 0.12, 1.08);
    return l;
}

vec3 graded(vec3 c, Look k) {
    float l = lum(c), green = clamp((c.g - max(c.r, c.b)) * 2.2, 0.0, 1.0);
    green += 1.0 * smoothstep(0.25, 0.80, (c.g - max(c.r, c.b)) / max(c.g, 0.02)) * smoothstep(0.50, 0.15, c.g); // and in the shade like ink
    c = max(mix(vec3(l), c, k.colour - 0.52 * green), 0.0); // leaves in the sun would turn neon
    c = min(c, 1.0);
    c = mix(c, c * c * (3.0 - 2.0 * c), k.contrast * mix(0.30, 1.0, smoothstep(0.02, 0.30, l))); // the darkest parts stay readable
    vec3 tint = mix(k.dark / lum(k.dark), k.bright / lum(k.bright), smoothstep(0.05, 0.75, l) * (1.0 - 0.8 * smoothstep(-0.05, 0.20, c.b - c.r))); // blue and violet sky keeps its colour
    c = mix(c, vec3(lum(c)), 0.55 * smoothstep(0.66, 0.96, lum(c)) * step(c.b, c.r) * smoothstep(0.12, 0.40, sunDir().y)); // sand in full sun goes white, the evening keeps its gold
    return clamp(c * mix(tint, vec3(1.0), 0.8 * smoothstep(0.88, 1.0, l)), 0.0, 1.0);
}
