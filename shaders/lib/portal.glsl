// What is behind the portal to the End. p = place on it in the world, v = direction of view, n = its normal
vec3 insidePortal(vec3 p, vec3 v, vec3 n) {
    vec3 across = abs(n.y) > 0.5 ? vec3(1.0, 0.0, 0.0) : abs(n.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), along = abs(n.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0), sum = vec3(0.0);
    float steep = max(abs(dot(v, n)), 0.12), t = frameTimeCounter;
    for (int i = 0; i < 7; i++) { // from the front to the back
        float deep = float[7](0.25, 0.6, 1.2, 2.2, 3.8, 6.5, 11.0)[i], wide = 16.0 / (1.0 + deep * 0.45); // pixels per block, so that they do not get too small down there
        vec3 q = p + v * deep / steep;
        vec2 at = vec2(dot(q, across), dot(q, along)) + vec2(0.021, 0.013) * t * float(i % 2 * 2 - 1) + float(i) * 13.7;
        ivec2 cell = ivec2(floor(at * wide));
        vec2 c = (vec2(cell) + 0.5) / wide;
        float r = hashCell(ivec3(cell, 400 + i)), r1 = hashCell(ivec3(cell, 420 + i)), left = 1.0 - 0.09 * float(i);
        float fog = noise2(c * 0.85 + t * 0.03) * 0.55 + noise2(c * 2.3 - t * 0.05 + 9.0) * 0.45, hue = noise2(c * 0.55 + 30.0);
        sum += mix(mix(vec3(0.03, 0.30, 0.34), vec3(0.16, 0.10, 0.62), smoothstep(0.30, 0.55, hue)), vec3(0.62, 0.08, 0.55), smoothstep(0.55, 0.80, hue)) * pow(smoothstep(0.40, 0.85, fog), 2.0) * 0.30 * left;
        if (r < float[7](0.0012, 0.0025, 0.004, 0.006, 0.008, 0.010, 0.013)[i]) sum += mix(vec3(0.35, 1.00, 0.85), mix(vec3(0.60, 0.70, 1.00), vec3(1.00, 0.55, 0.95), step(0.6, r1)), step(0.3, r1)) * (0.16 + 2.4 * r1 * r1 * r1 * r1) * (0.72 + 0.28 * sin(t * (0.8 + 1.6 * r1) + r * 900.0)) * left;
    }
    return sum + vec3(0.006, 0.010, 0.026);
}
