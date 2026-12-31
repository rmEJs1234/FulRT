// The colours of the finished picture, like a colourist would set them for the hour, the weather and the land. Needs common.glsl and room.glsl.
// prepare1.csh puts all of it into one table (LUT), final.fsh only looks colours up there
uniform float landHeat, landWet; // the biome's temperature and rainfall, slowly following the player, see shaders.properties. What is none of the lands below, biomes of mods for example, gets its look from these
uniform float inFall, inDesert, inMesa, inSavanna, inJungle, inSwamp, inDark, inPale, inCherry, inForest, inTaiga, inPlains, inHeights, inSea, inMushroom, inLush, inDripstone, inDeep; // 1 inside, see shaders.properties

struct Look { vec3 dark, bright; float contrast, colour; }; // tint of the shadows and of the lights
Look blend(Look a, Look b, float t) { return Look(mix(a.dark, b.dark, t), mix(a.bright, b.bright, t), mix(a.contrast, b.contrast, t), mix(a.colour, b.colour, t)); }

void land(inout Look l, float here, vec3 dark, vec3 bright, float contrast, float colour) {
    l.dark *= mix(vec3(1.0), dark, here);
    l.bright *= mix(vec3(1.0), bright, here);
    l.contrast += contrast * here;
    l.colour += colour * here;
}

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
    float day = mix(0.35, 1.0, smoothstep(-0.10, 0.20, s)) * (1.0 - 0.5 * skyRain), other = day * max(1.0 - (inFall + inDesert + inMesa + inSavanna + inJungle + inSwamp + inDark + inPale + inCherry + inForest + inTaiga + inPlains + inHeights + inSea + inMushroom + inLush + inDripstone + inDeep), 0.0);
    land(l, smoothstep(1.1, 1.8, landHeat) * smoothstep(0.30, 0.05, landWet) * other, vec3(1.07, 0.99, 0.91), vec3(1.05, 1.00, 0.89), 0.0, 0.0);
    land(l, smoothstep(0.65, 0.90, landWet) * smoothstep(0.60, 0.85, landHeat) * other, vec3(0.97, 1.01, 0.98), vec3(1.02, 1.01, 0.93), 0.08, 0.0);
    land(l, cold, vec3(0.86, 0.99, 1.14), vec3(0.90, 1.00, 1.12), 0.06, -0.42); // winter: hardly any colour, blue shadows, steel in the light
    land(l, inDesert * day, vec3(1.10, 0.98, 0.86), vec3(1.07, 1.00, 0.85), -0.02, -0.04);
    land(l, inMesa * day, vec3(1.12, 0.94, 0.90), vec3(1.09, 0.98, 0.86), 0.08, 0.06);
    land(l, inSavanna * day, vec3(1.05, 1.00, 0.89), vec3(1.06, 1.01, 0.87), 0.02, -0.05);
    land(l, inJungle * day, vec3(0.90, 1.05, 0.94), vec3(1.02, 1.03, 0.93), 0.10, 0.06);
    land(l, inSwamp * day, vec3(0.97, 1.05, 0.89), vec3(1.00, 1.03, 0.91), -0.06, -0.26);
    land(l, inDark * day, vec3(0.87, 1.00, 1.04), vec3(1.00, 1.00, 0.94), 0.12, -0.10);
    land(l, inPale * day, vec3(0.97, 1.00, 1.02), vec3(1.00, 1.00, 1.00), 0.05, -0.48);
    land(l, inCherry * day, vec3(1.05, 0.95, 1.08), vec3(1.05, 0.98, 1.00), -0.06, -0.12);
    land(l, inForest * day, vec3(0.95, 1.02, 0.98), vec3(1.04, 1.01, 0.91), 0.05, 0.02);
    land(l, inFall * day, vec3(0.94, 1.01, 1.05), vec3(1.03, 1.01, 0.93), 0.00, -0.14);
    land(l, inTaiga * day, vec3(0.89, 1.01, 1.07), vec3(1.00, 1.01, 0.97), 0.07, -0.12);
    land(l, inPlains * day, vec3(0.98, 1.00, 1.02), vec3(1.05, 1.01, 0.90), 0.00, 0.04);
    land(l, inHeights * day, vec3(0.91, 0.99, 1.10), vec3(1.00, 1.00, 1.00), 0.08, -0.08);
    land(l, inSea * day, vec3(0.90, 1.02, 1.10), vec3(1.03, 1.01, 0.94), 0.03, 0.06);
    land(l, inMushroom * day, vec3(1.06, 0.94, 1.09), vec3(1.02, 0.98, 1.01), 0.00, 0.06);
    l = blend(l, Look(vec3(0.94, 1.00, 1.06), vec3(0.98, 1.00, 1.02), 0.24, 0.74), skyRain * 0.9);
    l = blend(l, Look(vec3(1.02, 0.99, 0.97), vec3(1.05, 1.00, 0.92), 0.16, 1.04), closedIn); // rooms and caves
    land(l, inLush, vec3(0.92, 1.06, 0.95), vec3(1.05, 1.02, 0.87), 0.00, 0.08);
    land(l, inDripstone, vec3(1.07, 0.99, 0.91), vec3(1.04, 1.00, 0.89), 0.02, -0.06);
    land(l, inDeep, vec3(0.82, 1.00, 1.16), vec3(0.95, 1.02, 1.05), 0.10, -0.24);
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
