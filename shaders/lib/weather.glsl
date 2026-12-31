// Lightning and northern lights. Needs common.glsl and sky.glsl.
layout(std430, binding = 4) buffer Eyes { vec4 eyes, eyesNext; float inWater, splash, boltHere, boltAge; vec4 bolt; uint cleared, fresh; float focusNear; vec4 plants[1280]; float lit, gaze, glare; }; // begin.csh follows the bolt
uniform float damp; // 1 in the rain, dries slowly afterwards

const vec3 FLASH = vec3(0.80, 0.88, 1.15);
// One stroke rises within a few frames and fades softly, with a weaker one after it: the game's own flicker hurts the eyes
float stroke(float age) {
    float again = (age - 0.30) / 0.07;
    return age <= 0.0 || age > 2.0 ? 0.0 : smoothstep(0.0, 0.05, age) * exp(-age * 4.5) + 0.22 * exp(-again * again);
}
float flashNow() { return hasSkylight ? stroke(boltAge) * LIGHTNING_FLASH : 0.0; }
// In a thunderstorm most lightning stays inside the clouds. xyz where, w how bright
vec4 sheetNow() {
    if (thunderStrength <= 0.0 || !hasSkylight) return vec4(0.0);
    const float EVERY = 8.0;
    int slot = int(frameTimeCounter / EVERY);
    if (hashCell(ivec3(slot, 21, 77)) > 0.55) return vec4(0.0);
    float a = hashCell(ivec3(slot, 22, 77)) * 6.2831853;
    return vec4(vec3(cos(a), 0.25 + 0.5 * hashCell(ivec3(slot, 23, 77)), sin(a)) * 260.0, 0.6 * LIGHTNING_FLASH * thunderStrength * stroke(mod(frameTimeCounter, EVERY) - 6.0 * hashCell(ivec3(slot, 24, 77))));
}
vec3 litCloud(vec3 dir, vec3 from, float f) {
    if (f < 0.002) return vec3(0.0);
    float len = length(from);
    vec2 q = dir.xz / (abs(dir.y) + 0.15);
    float lumps = 0.25 + 1.2 * noise2(q * 1.9 + 7.0) * (0.4 + noise2(q * 5.3 + 3.0));
    return FLASH * f * (0.20 + 3.2 * exp((dot(dir, from / len) - 1.0) * 9.0)) * lumps / (1.0 + len / 200.0) * smoothstep(-0.02, 0.10, dir.y);
}
// Clouds lit from inside
vec3 flashInClouds(vec3 dir) {
    vec4 sheet = sheetNow();
    return litCloud(dir, vec3(bolt.x, max(CLOUD_LOW + 30.0 - cameraPosition.y, 40.0), bolt.z), flashNow()) + litCloud(dir, sheet.xyz, sheet.w);
}

// A jagged line: straight pieces between random points, in several sizes
float jag(float x, int id) { return mix(hashCell(ivec3(int(floor(x)), id, int(bolt.w))), hashCell(ivec3(int(floor(x)) + 1, id, int(bolt.w))), fract(x)) - 0.5; }
float mainPath(float h) { return jag(h / 37.0, 1) * 30.0 + jag(h / 11.0, 2) * 6.5 + jag(h / 3.7, 3) * 2.6 + jag(h / 1.3, 4) * 1.2 + jag(h / 0.45, 5) * 0.35; }
float sidePath(float q, int id) { return jag(q / 8.0, id) * 6.0 + jag(q / 2.6, id + 20) * 2.2 + jag(q / 0.9, id + 40) * 0.7; }
float some(int i, int what) { return hashCell(ivec3(i, what, int(bolt.w))); }
float sideways(int i) { return (i % 2 == 0 ? -1.0 : 1.0) * (0.25 + 1.1 * some(i, 63)); } // to both sides in turn

// Drawn here and not by the game, whose bolt is a few thick beams. It stands in the upright plane that faces the viewer
vec3 boltView(vec3 from, vec3 dir, float dist) {
    if (boltAge <= 0.0 || boltAge > 0.8) return vec3(0.0);
    vec2 c = bolt.xz - from.xz;
    float away = max(length(c), 0.1), towards = dot(dir.xz, c / away);
    if (towards < 0.02) return vec3(0.0);
    float t = away / towards, u = dot(dir.xz, vec2(-c.y, c.x) / away) * t, h = from.y + dir.y * t - bolt.y;
    float top = max(CLOUD_LOW + 25.0 - bolt.y - cameraPosition.y, 40.0);
    if (t > dist || h < 0.0 || h > top) return vec3(0.0);
    float pixel = 2.0 / (gbufferProjection[1][1] * viewHeight) * t, start = mainPath(0.0), x = mainPath(h) - start;
    float lean = (mainPath(h + 0.12) - mainPath(h - 0.12)) / 0.24, d = abs(u - x) / sqrt(1.0 + lean * lean), wide = max(0.11, pixel * 0.8);
    float core = exp(-d * d / (wide * wide)), glow = exp(-d / 0.9) * 0.30 + exp(-d / 6.0) * 0.07, late = exp(-boltAge * 5.0);
    for (int i = 0; i < 14; i++) { // branches run down and outwards and get weaker, the last six split off from the first ones
        int from = i < 8 ? i : i - 8;
        float at = top * (0.16 + 0.78 * (float(from) + some(from, 61)) / 8.0), len = top * (0.10 + 0.28 * some(from, 62)), side = sideways(from), root = mainPath(at) - start;
        if (i >= 8) {
            float gone = len * (0.15 + 0.35 * some(i, 61));
            root += side * gone + sidePath(gone, 100 + from) - sidePath(0.0, 100 + from);
            at -= gone;
            len *= 0.45;
            side = -sign(side) * (0.2 + 0.6 * some(i, 63));
        }
        float q = at - h;
        if (q < 0.0 || q > len) continue;
        float bx = root + side * q + sidePath(q, 100 + i) - sidePath(0.0, 100 + i), bl = side + (sidePath(q + 0.12, 100 + i) - sidePath(q - 0.12, 100 + i)) / 0.24;
        float bd = abs(u - bx) / sqrt(1.0 + bl * bl), left = 1.0 - q / len, bw = max(0.09 * left, pixel * 0.65);
        core += exp(-bd * bd / (bw * bw)) * (i < 8 ? 0.55 : 0.30) * left * late;
        glow += exp(-bd / 0.6) * 0.09 * left * late;
    }
    float bright = max(stroke(boltAge), 0.45 * exp(-boltAge * 2.0)) * smoothstep(0.8, 0.5, boltAge) * smoothstep(top, top - 30.0, h);
    return (vec3(5.0, 5.4, 7.0) * core + vec3(0.42, 0.50, 1.10) * glow) * bright;
}

// Rain comes in squalls that drift over the land, 0-1. p in world blocks
float rainGust(vec2 p) { return smoothstep(0.25, 0.75, noise2(p * 0.028 - vec2(0.20, 0.07) * frameTimeCounter) * 0.65 + noise2(p * 0.09 - vec2(0.5, 0.2) * frameTimeCounter) * 0.35); }

// Some nights in the north
float auroraNow() {
    if (cold <= 0.0 || !hasSkylight) return 0.0;
    return cold * mix(1.0, 0.62, moonFull()) * smoothstep(0.30, 0.75, hashCell(ivec3(worldDay, 11, 77))) * smoothstep(-0.12, -0.30, sunDir().y) * (1.0 - skyRain);
}
// Light in curtains high above the clouds
vec3 aurora(vec3 d, float jitter, int steps) {
    float much = auroraNow() * smoothstep(0.03, 0.20, d.y);
    if (much <= 0.0) return vec3(0.0);
    vec3 sum = vec3(0.0);
    float t = cloudTime() * 0.012;
    for (int i = 0; i < steps; i++) {
        float h = (float(i) + jitter) / float(steps);
        vec2 q = (cameraPosition.xz + d.xz / d.y * (520.0 + 420.0 * h)) * 0.0011;
        q += (vec2(noise2(q * 0.9 + t), noise2(q * 0.9 + 19.0 - t)) - 0.5) * 1.5;
        float fold = 1.0 - abs(noise2(vec2(q.x * 0.45 + t * 0.5, q.y * 1.5)) * 2.0 - 1.0); // long from west to east
        float rays = 0.45 + 0.9 * noise2(vec2(q.x * 26.0 + t * 6.0, q.y * 5.0)), where = smoothstep(0.25, 0.70, noise2(q * 0.55 + 40.0 + t * 0.7));
        float dens = pow(fold, 11.0) * rays * where * smoothstep(0.0, 0.10, h) * exp(-h * 3.2);
        sum += dens * mix(mix(vec3(0.10, 1.00, 0.42), vec3(0.12, 0.50, 0.85), smoothstep(0.10, 0.45, h)), vec3(0.75, 0.16, 0.80), smoothstep(0.30, 0.80, h));
    }
    return sum / float(steps) * much * 4.0 * AURORA;
}

// For whatever fadesIntoSky. cloud: what is behind it
vec3 intoSky(vec3 c, vec3 dir, float dist, vec4 cloud) {
    c = goldenHaze(mix(c, skyRadiance(dir) * (1.0 - 0.45 * skyRain), airAmount(dist)), dir, dist);
    return mix(c, skyView(dir, 40.0) * cloud.a + cloud.rgb + flashInClouds(dir) * (1.0 - cloud.a), edgeAmount(dist));
}
