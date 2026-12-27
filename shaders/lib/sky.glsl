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

uniform float cold; // 1 in snowy biomes, where the air is clearer
uniform float thunderStrength;
float cloudCover(vec2 q) {
    float c = noise2(q * 0.0026) * 0.46 + noise2(q * 0.0070 + 17.0) * 0.34 + noise2(q * 0.0180 + 5.0) * 0.20;
    return c - 0.09 * cold - mix(0.51, 0.04 - 0.12 * thunderStrength, skyRain * skyRain * (3.0 - 2.0 * skyRain));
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
const float MOON_SIZE = 0.052; // radius, five times as big as the real one but smaller than the game's square
#include "/lib/moon.glsl"
vec4 moonView(vec3 d) {
    vec3 m = -sunDir();
    return dot(d, m) < 0.0 ? vec4(0.0) : moonDisc(vec2(dot(d, cross(SKY_AXIS, m)), -dot(d, SKY_AXIS)) / MOON_SIZE, float(moonPhase) * 0.7853982);
}

// Land this far away fades into what is behind it, clouds included, or it would stand in front of them like cut out paper
bool fadesIntoSky(vec3 dir, float dist) { return dist > far * 0.6 && dir.y > 0.0 && max(dir.y * dist, 0.0) + cameraPosition.y < CLOUD_LOW; }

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

// The End: clouds of glowing gas all around, and a galaxy seen from the side
vec3 endSky(vec3 d) {
    vec3 q = d * 2.1, w = vec3(noise3(q * 1.3 + 7.0), noise3(q * 1.3 + 31.0), noise3(q * 1.3 + 57.0)) - 0.5;
    q += w * 1.7;
    float gas = noise3(q) * 0.50 + noise3(q * 2.3 + 11.0) * 0.27 + noise3(q * 5.1 + 3.0) * 0.15 + noise3(q * 11.0 + 5.0) * 0.08;
    float dust = noise3(q * 1.7 + 40.0) * 0.6 + noise3(q * 4.6 + 21.0) * 0.4, hue = noise3(d * 1.6 + 70.0);
    vec3 glow = mix(mix(vec3(0.20, 0.06, 0.52), vec3(0.62, 0.10, 0.48), smoothstep(0.40, 0.70, hue)), vec3(0.05, 0.30, 0.42), smoothstep(0.42, 0.22, hue));
    vec3 c = skyRadiance(d) * 0.55 + glow * pow(smoothstep(0.42, 0.82, gas), 1.6) * (1.0 - 0.75 * smoothstep(0.45, 0.70, dust)) * 0.75;
    float ahead = dot(d, GALAXY);
    if (ahead > 0.3) {
        const vec3 LONG = normalize(cross(GALAXY, vec3(0.45, 0.85, 0.20))), WIDE = cross(LONG, GALAXY);
        vec2 p = vec2(dot(d, LONG), dot(d, WIDE) * 2.7) / ahead;
        float r = length(p), a = atan(p.y, p.x) + log(r + 0.03) * 2.6 - cloudTime() * 0.0015; // arms wound around the middle, turning very slowly
        float arms = 0.5 + 0.5 * cos(a * 2.0), grain = noise3(vec3(p * 9.0, 3.0)) * 0.55 + noise3(vec3(p * 23.0, 9.0)) * 0.30 + noise3(vec3(p * 55.0, 5.0)) * 0.15;
        float disc = exp(-r * 4.6) * mix(0.25, 1.0, arms * arms) * smoothstep(0.15, 0.75, grain + 0.28 * arms);
        c += mix(vec3(1.0, 0.78, 0.95), mix(vec3(0.62, 0.30, 1.05), vec3(0.95, 0.25, 0.70), smoothstep(0.45, 0.65, noise3(vec3(p * 5.0, 12.0)))), smoothstep(0.02, 0.28, r)) * disc * 2.1;
        c += vec3(1.0, 0.86, 1.0) * (2.6 * exp(-r * r * 260.0) + 0.55 * exp(-r * 15.0)) + vec3(0.40, 0.20, 0.72) * 0.16 * exp(-acos(min(ahead, 1.0)) * 4.0);
    }
    return c;
}

// Everything behind the clouds
vec3 skyView(vec3 d, float sunDisc) {
    vec3 c = skyRadiance(d);
    if (!hasSkylight) return c;
    if (inEnd) return endSky(d);
    vec3 sun = sunDir();
    float s = max(dot(d, sun), 0.0), up = smoothstep(-0.02, 0.02, d.y) * smoothstep(-0.06, 0.02, sun.y) * (1.0 - skyRain);
    float high = smoothstep(0.0, 0.35, sun.y);
    vec3 tint = mix(vec3(1.4, 0.42, 0.08), vec3(1.0, 0.88, 0.70), high);
    c += tint * (mix(0.10, 0.06, high) * pow(s, 8.0) + mix(0.80, 0.30, high) * pow(s, 90.0) + 3.0 * pow(s, 1200.0)) * up;
    float m = max(-dot(d, sun), 0.0);
    float night = smoothstep(0.02, -0.12, sun.y) * smoothstep(-0.02, 0.02, d.y) * (1.0 - skyRain);
    if (night > 0.0) c += (vec3(0.30, 0.42, 0.85) * (0.07 * pow(m, 60.0) + 0.16 * pow(m, 700.0)) * mix(0.1, 1.0, moonFull()) + (sunDisc < 20.0 ? moonView(d).rgb : vec3(0.0))) * night; // the sky itself gets its moon in final.fsh
    vec4 veil = cirrus(d);
    c = mix(c, max(veil.rgb, c * 1.15), veil.a) + tint * smoothstep(0.99945, 0.99965, s) * sunDisc * up;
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
