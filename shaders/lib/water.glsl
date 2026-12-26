// Waves, caustics and the colour of water. Needs common.glsl and sky.glsl.
const float WATER_F0 = 0.02;
const vec3 WATER_TINT = vec3(0.247, 0.463, 0.894); // the game's default, used when the camera is in the water

bool isWater(vec4 material) { return abs(material.g - WATER_F0) < 0.006; }

// Height of the strands in water that falls or flows down a side. They wander and part instead of running straight
float fallingWater(float a, float y) {
    float t = mod(frameTimeCounter, 1000.0);
    a += (noise2(vec2(a * 0.9, y * 0.40 + t * 1.1)) - 0.5) * 0.8;
    return noise2(vec2(a * 2.3, y * 0.45 + t * 1.5)) * 0.50 + noise2(vec2(a * 5.7 + 17.0, y * 0.80 + t * 2.3)) * 0.32 + noise2(vec2(a * 13.0 + 41.0, y * 1.7 + t * 3.9)) * 0.18;
}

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
    return slope / sum * gust * (0.62 + 0.3 * rainStrength);
}

// Rings from raindrops, as a slope. Two overlapping grids, one drop at a time in every cell
vec2 rainRings(vec2 p, float dist) {
    vec2 slope = vec2(0.0);
    float strength = rainStrength * smoothstep(40.0, 12.0, dist) * (biome_precipitation == 1 ? 1.0 : 0.0);
    if (strength <= 0.0) return slope;
    for (int i = 0; i < 3; i++) {
        vec2 q = p * (1.7 + 0.45 * float(i)) + float(i) * 7.31;
        ivec2 cell = ivec2(floor(q));
        float clock = frameTimeCounter * 1.7 + hashCell(ivec3(cell, i));
        int drop = int(floor(clock));
        vec2 centre = 0.3 + 0.4 * vec2(hashCell(ivec3(cell, drop * 2 + 100)), hashCell(ivec3(cell, drop * 2 + 101)));
        vec2 d = fract(q) - centre;
        float r = length(d), age = fract(clock), x = (r - age * 0.32) * 42.0;
        slope += d / max(r, 1e-3) * sin(x) * exp(-x * x * 0.09) * (1.0 - age) * (1.0 - age);
    }
    return slope * strength * 0.5;
}

// p in world blocks
vec3 waterNormal(vec2 p, float dist) {
    vec2 s = waveSlope(p, dist) + rainRings(p, dist);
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
    return vec3(0.220, 0.048, 0.036) + smoothstep(0.15, 0.90, c.r / max(c.b, 0.001)) * vec3(0.08, 0.10, 0.30) + vec3(0.0, 0.0, 0.05) * smoothstep(1.0, 1.8, c.g / max(c.b, 0.001));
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
// The way a look goes on below the surface. The waves count half, or every line on the ground would tremble
vec3 intoWater(vec3 v, vec3 n) { return refract(v, normalize(vec3(n.x, n.y * 2.0, n.z)), 1.0 / 1.33); }
// A look through glass: bent where it goes in at pos and again where it comes out at the flat back, len = the way in between. A face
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
    g.way = refract(g.into, g.side, 1.5);
    if (dot(g.way, g.way) < 0.5) g.way = v; // no way out there
    return g;
}
