// Moon, stars, the Milky Way and now and then a shooting star. Needs common.glsl and sky.glsl.
// Drawn by final.fsh at full resolution: DLSS takes faint stars for noise and wipes them out.
const float METEOR_EVERY = 75.0, METEOR_CHANCE = 0.30; // seconds, and how likely one falls in that time: one or two in a night

vec3 meteor(vec3 d) {
    int slot = int(frameTimeCounter / METEOR_EVERY);
    if (hashCell(ivec3(slot, 1, 77)) > METEOR_CHANCE) return vec3(0.0);
    float age = (mod(frameTimeCounter, METEOR_EVERY) - hashCell(ivec3(slot, 2, 77)) * (METEOR_EVERY - 1.5)) / 0.9;
    if (age < 0.0 || age > 1.0) return vec3(0.0);
    float a = hashCell(ivec3(slot, 3, 77)) * 6.2831853, b = hashCell(ivec3(slot, 4, 77)) * 6.2831853;
    vec3 from = normalize(vec3(cos(a), 0.7 + 0.8 * hashCell(ivec3(slot, 5, 77)), sin(a)));
    vec3 to = normalize(cross(from, vec3(cos(b), 0.0, sin(b))));
    if (to.y > 0.0) to = -to; // always down
    float behind = age * 0.42 - atan(dot(d, to), dot(d, from)), off = asin(clamp(dot(d, cross(from, to)), -1.0, 1.0));
    if (behind < -0.004) return vec3(0.0);
    float wide = 0.0014 * exp(-behind * 5.0) + 0.0006;
    return mix(vec3(1.0, 0.98, 0.90), vec3(0.45, 0.75, 1.0), smoothstep(0.0, 0.08, behind)) * exp(-off * off / (2.0 * wide * wide) - max(behind, 0.0) * 13.0) * smoothstep(-0.004, 0.0, behind) * sin(age * 3.1415927) * 3.0;
}

// q = direction in the sky, band = how many of the faint ones there are, shimmer = how much they flicker
vec3 starField(vec3 q, float band, float shimmer) {
    vec3 a = abs(q), sum = vec3(0.0);
    int f = a.x > max(a.y, a.z) ? 0 : a.y > a.z ? 1 : 2;
    vec2 p = vec2(q[(f + 1) % 3], q[(f + 2) % 3]) / a[f];
    float pixel = 2.0 / (gbufferProjection[1][1] * viewHeight);
    float size = max(0.0005, pixel * 0.50), flat_ = 1.0 / sqrt(1.0 + dot(p, p));
    for (int i = 0; i < 3; i++) { // few bright ones, many faint ones
        float cells = float[3](9.0, 26.0, 64.0)[i];
        ivec2 cell = ivec2(floor(p * cells));
        ivec3 id = ivec3(cell, i * 6 + f * 2 + (q[f] > 0.0 ? 1 : 0) + 200);
        float r = hashCell(id), r1 = hashCell(id + ivec3(0, 0, 100)), r2 = hashCell(id + ivec3(0, 0, 200)), r3 = hashCell(id + ivec3(0, 0, 300));
        if (r > (i == 0 ? 0.13 : i == 1 ? 0.16 : 0.16 + 0.70 * band)) continue;
        float away = length(p * cells - vec2(cell) - 0.1 - 0.8 * vec2(r1, r2)) / cells * flat_;
        float power = float[3](0.90, 0.28, 0.085)[i] * (0.30 + 2.6 * r3 * r3 * r3 * r3), warm = fract(r3 * 37.0);
        vec3 tone = warm < 0.18 ? vec3(1.0, 0.70, 0.45) : warm < 0.45 ? vec3(1.0, 0.92, 0.78) : vec3(0.72, 0.84, 1.0);
        power *= 1.0 + shimmer * sin(frameTimeCounter * (2.0 + 5.0 * r1) + r2 * 40.0); // the air makes low stars flicker
        sum += tone * power * (exp(-away * away / (2.0 * size * size)) + (i == 0 ? 0.03 * exp(-away / (size * 2.5)) : 0.0));
    }
    return sum;
}

// a = how much of the sky behind it stays hidden: the photograph of the moon was not taken through blue air
vec4 starView(vec3 d) {
    if (inEnd) return vec4(starField(d, 0.55, 0.06) * 0.9 * STARS + 1e-6, 0.0);
    float sun = sunDir().y, dark = smoothstep(-0.03, -0.22, sun) * smoothstep(0.0, 0.22, d.y);
    if (!hasSkylight || sun > 0.02 || d.y < -0.02 || skyRain > 0.99) return vec4(0.0);
    vec4 moon = moonView(d);
    float up = smoothstep(0.02, -0.12, sun) * smoothstep(-0.02, 0.02, d.y), hides = max(moon.a * 2.0 - 1.0, 0.0) * up * 0.95 * (1.0 - skyRain);
    moon.rgb *= up;
    if (moon.a > 0.499 || dark <= 0.0) return vec4(moon.rgb * (1.0 - skyRain), hides);
    vec3 u = sunDir(), q = vec3(dot(d, u), dot(d, cross(SKY_AXIS, u)), dot(d, SKY_AXIS)); // turns with the sky
    // The Milky Way: a band of faint light, brighter towards its middle, with dark dust in it
    float lat = dot(q, vec3(0.40, 0.75, -0.53)), band = exp(-lat * lat * 26.0);
    vec3 sum = vec3(0.0);
    if (band > 0.02) {
        float wisps = noise3(q * 5.0) * 0.5 + noise3(q * 11.0) * 0.28 + noise3(q * 24.0) * 0.15 + noise3(q * 52.0) * 0.07;
        float dust = smoothstep(0.42, 0.62, noise3(q * 7.0 + 20.0) * 0.55 + noise3(q * 17.0) * 0.30 + noise3(q * 40.0) * 0.15) * exp(-lat * lat * 160.0);
        band *= smoothstep(0.25, 0.75, wisps) * (1.0 - 0.8 * dust);
        sum += mix(vec3(0.45, 0.62, 1.0), vec3(0.80, 0.80, 1.0), band) * band * 0.055 * mix(1.0, 0.45, moonFull());
    } else band = 0.0;
    sum += starField(q, band, mix(0.45, 0.10, d.y));
    sum *= 1.0 - 0.9 * moonFull() * exp(-max(1.0 + dot(d, u), 0.0) * 2.0 / 0.05); // its light drowns the stars around it
    return vec4(((sum * STARS + meteor(d)) * dark * (1.0 - moon.a * 2.0) + moon.rgb) * (1.0 - skyRain), hides);
}
