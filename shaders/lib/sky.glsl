// Sun, ray-marched clouds and their shadows. Needs common.glsl.
const float CLOUD_LOW = 192.0, CLOUD_HIGH = 300.0;
const vec2 CLOUD_WIND = vec2(2.2, 0.7); // blocks per second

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

float cloudCover(vec2 q) {
    float c = noise2(q * 0.0021) * 0.55 + noise2(q * 0.0057 + 17.0) * 0.30 + noise2(q * 0.0150 + 5.0) * 0.15;
    return c - mix(0.50, 0.10, rainStrength);
}
// p in world blocks
float cloudDensity(vec3 p, bool fine) {
    float h = (p.y - CLOUD_LOW) / (CLOUD_HIGH - CLOUD_LOW);
    if (h <= 0.0 || h >= 1.0) return 0.0;
    vec3 q = vec3(p.x + frameTimeCounter * CLOUD_WIND.x, p.y, p.z + frameTimeCounter * CLOUD_WIND.y);
    float d = cloudCover(q.xz) * 5.0;
    d = min(d, 1.0) - h * h * 0.9;
    if (d <= 0.0) return 0.0;
    float n = noise3(q * 0.026) * 0.55;
    n += fine ? noise3(q * 0.067) * 0.28 + noise3(q * 0.17) * 0.12 + noise3(q * 0.41) * 0.05 : 0.225;
    d = (d - n * 0.75) * smoothstep(0.0, 0.10, h);
    return clamp(d * 2.5, 0.0, 1.0);
}

// rgb light scattered towards the camera, a = how much of the background is left
vec4 marchClouds(vec3 dir, float maxDist, float jitter, int steps) {
#ifdef CLOUDS
    if (!hasSkylight) return vec4(0.0, 0.0, 0.0, 1.0);
    float inv = 1.0 / (abs(dir.y) < 1e-4 ? 1e-4 : dir.y);
    float ta = (CLOUD_LOW - cameraPosition.y) * inv, tb = (CLOUD_HIGH - cameraPosition.y) * inv;
    float t0 = max(min(ta, tb), 0.0), t1 = min(max(ta, tb), maxDist);
    if (t1 <= t0 || t0 > 5000.0) return vec4(0.0, 0.0, 0.0, 1.0);
    t1 = min(t1, t0 + 500.0);
    float dt = (t1 - t0) / float(steps);
    vec3 l = lightDir(), sun = lightRadiance(), ambient = skyRadiance(vec3(0.0, 1.0, 0.0)) * (1.1 + 1.6 * rainStrength);
    float c = dot(dir, l), forward = min(phase(c, 0.75), 6.0) * 0.5 + 0.45;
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
        vec3 light = sun * (exp(-depth * 0.10) * forward + exp(-depth * 0.022) * 0.30) + ambient * mix(0.45, 1.0, h);
        float pass = exp(-d * dt * 0.09);
        sum += light * left * (1.0 - pass);
        left *= pass;
    }
    float haze = exp(-t0 * t0 / mix(6.0e6, 4.0e5, rainStrength));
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
    if (up <= 0.0 || l.y < 0.02) return 1.0;
    w += l * up / l.y;
    float d = cloudCover(w.xz + frameTimeCounter * CLOUD_WIND) * 5.0 - 0.25;
    return mix(1.0, 0.25, smoothstep(0.0, 0.8, d));
#else
    return 1.0;
#endif
}

// Where a cloud seen in this direction was one frame ago, relative to the previous camera
vec3 previousCloud(vec3 dir) {
    float t = ((CLOUD_LOW + CLOUD_HIGH) * 0.5 - cameraPosition.y) / dir.y;
    vec3 p = dir * (t > 0.0 ? min(t, 5000.0) : 5000.0) + cameraPosition - previousCameraPosition;
    p.xz += CLOUD_WIND * frameTime;
    return p;
}

// Everything behind the clouds
vec3 skyView(vec3 d, float sunDisc) {
    vec3 c = skyRadiance(d);
    if (!hasSkylight) return c;
    vec3 sun = sunDir();
    float s = max(dot(d, sun), 0.0), up = smoothstep(-0.02, 0.02, d.y) * smoothstep(-0.06, 0.02, sun.y) * (1.0 - rainStrength);
    float high = smoothstep(0.0, 0.35, sun.y);
    vec3 tint = mix(vec3(1.0, 0.50, 0.16), vec3(1.0, 0.88, 0.70), high);
    c += tint * (mix(0.03, 0.10, high) * pow(s, 8.0) + mix(0.45, 0.30, high) * pow(s, 90.0) + 1.6 * pow(s, 1500.0)) * up;
    c += tint * smoothstep(0.99945, 0.99965, s) * sunDisc * up;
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
