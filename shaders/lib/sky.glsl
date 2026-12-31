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

uniform float thunderStrength;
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
#include "/lib/moon.glsl"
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
