// The real moon as seen without a telescope: its dark seas where they are, and the bright rays of its young craters.
// x to the right, y to the north, z the size of each sea
const vec3 SEAS[12] = vec3[12](vec3(-0.24, 0.50, 0.31), vec3(0.27, 0.46, 0.18), vec3(0.45, 0.15, 0.22), vec3(0.82, 0.29, 0.10), vec3(0.75, -0.10, 0.16), vec3(0.53, -0.27, 0.09),
    vec3(-0.70, 0.27, 0.26), vec3(-0.60, 0.00, 0.24), vec3(-0.33, 0.10, 0.18), vec3(-0.25, -0.35, 0.18), vec3(-0.58, -0.41, 0.11), vec3(0.06, 0.22, 0.08));
float moonHeight(vec2 p) { // craters, they only show where the light comes in low
    float h = 0.0;
    for (int i = 0; i < 3; i++) {
        float s = float[3](3.2, 6.5, 12.0)[i];
        vec2 q = p * s + float(i) * 5.73 + 40.3;
        for (int k = 0; k < 4; k++) {
            ivec3 cell = ivec3(ivec2(floor(q - 0.5)) + ivec2(k & 1, k >> 1), 7 + i);
            float have = hashCell(cell), r = 0.18 + 0.30 * hashCell(cell + ivec3(0, 0, 20));
            if (have > 0.38) continue;
            float a = length(q - vec2(cell.xy) - vec2(hashCell(cell + ivec3(0, 0, 40)), hashCell(cell + ivec3(0, 0, 60)))) / r;
            h += (exp(-(a - 1.0) * (a - 1.0) * 14.0) * 0.35 - smoothstep(1.0, 0.2, a) * 0.6) * r / s;
        }
    }
    return h;
}
// p from -1 to 1 across the disc, a = 0 full, half a turn = new. rgb light, a = how much it hides
vec4 moonDisc(vec2 p, float a) {
    float r = length(p);
    if (r > 1.0) return vec4(0.0);
    float z = sqrt(1.0 - r * r), fine = noise2(p * 9.0 + 5.0) * 0.5 + noise2(p * 21.0) * 0.3 + noise2(p * 47.0) * 0.2;
    vec2 w = p + 0.13 * (vec2(noise2(p * 4.0 + 1.0), noise2(p * 4.0 + 9.0)) - 0.5) + 0.07 * (vec2(noise2(p * 11.0 + 3.0), noise2(p * 11.0 + 13.0)) - 0.5);
    float dry = 1.0 - 0.6 * exp(-pow(length((w - vec2(0.02, 0.80)) / vec2(0.42, 0.045)), 2.0)); // what is left of the bright ground
    for (int i = 0; i < 12; i++) dry *= 1.0 - smoothstep(1.35, 0.62, length((w - SEAS[i].xy) / vec2(SEAS[i].z * mix(1.0, 0.72, smoothstep(0.5, 0.9, abs(SEAS[i].x))), SEAS[i].z))) * (0.72 + 0.2 * hashCell(ivec3(i, 3, 3)));
    float sea = smoothstep(0.05, 0.85, (1.0 - dry) * (0.75 + 0.5 * fine)), albedo = mix(0.74 + 0.36 * fine, 0.40 + 0.22 * fine, sea);
    for (int i = 0; i < 3; i++) { // Tycho, Copernicus, Kepler
        vec2 d = p - vec2[3](vec2(-0.13, -0.68), vec2(-0.33, 0.17), vec2(-0.61, 0.14))[i];
        float l = length(d), size = float[3](1.0, 0.5, 0.35)[i], ang = atan(d.y, d.x);
        float ray = pow(noise2(vec2(ang * 3.5 + 30.0, float(i) * 7.0)) * 0.6 + noise2(vec2(ang * 9.0 + 60.0, float(i) * 7.0 + 3.0)) * 0.4, 3.0) * 2.6;
        albedo += (ray * exp(-l / (0.36 * size)) * smoothstep(0.02, 0.16 * size, l) * 0.34 * size + exp(-l * l / (0.0035 * size)) * 0.26);
    }
    float h = moonHeight(p);
    vec3 n = normalize(vec3(p - vec2(moonHeight(p + vec2(0.008, 0.0)) - h, moonHeight(p + vec2(0.0, 0.008)) - h) / 0.008 * 0.13, z));
    float lit = smoothstep(-0.03, 0.55, dot(n, vec3(-sin(a), 0.0, cos(a)))) * smoothstep(-0.10, 0.06, dot(vec3(p, z), vec3(-sin(a), 0.0, cos(a))));
    vec3 tone = mix(vec3(1.0, 0.95, 0.87), vec3(0.88, 0.92, 1.0), sea * 0.7);
    return vec4(tone * albedo * albedo * (0.95 * lit * (0.80 + 0.20 * z) + 0.008), 1.0) * smoothstep(1.0, 0.965, r);
}
