// The moon is a photograph: NASA's Scientific Visualization Studio, CGI Moon Kit, made of pictures from the Lunar Reconnaissance Orbiter.
// textures/moon.png holds the side that faces the earth four times, each half as big as the one before
#ifdef RT_CORES
vec3 moonPicture(vec2 p) { return vec3(0.4); }
#else
uniform sampler2D moonTex;
vec3 moonTexel(ivec2 q, int size, ivec2 at) { return texelFetch(moonTex, at + clamp(q, ivec2(0), ivec2(size - 1)), 0).rgb; }
vec3 moonLevel(vec2 p, int k) {
    int size = 512 >> k;
    ivec2 at = k == 0 ? ivec2(0) : ivec2(512, 512 - (1024 >> k));
    vec2 q = vec2(p.x, -p.y) * 0.5 * float(size) + 0.5 * float(size) - 0.5, f = fract(q);
    ivec2 b = ivec2(floor(q));
    return mix(mix(moonTexel(b, size, at), moonTexel(b + ivec2(1, 0), size, at), f.x), mix(moonTexel(b + ivec2(0, 1), size, at), moonTexel(b + 1, size, at), f.x), f.y);
}
vec3 moonPicture(vec2 p) {
    float fine = clamp(log2(512.0 / (gbufferProjection[1][1] * viewHeight * MOON_SIZE)) - 0.5, 0.0, 2.999); // as many pixels as the screen has for it
    return toLinear(mix(moonLevel(p, int(fine)), moonLevel(p, int(fine) + 1), fract(fine)));
}
#endif
// p from -1 to 1 across the disc, a = 0 full, half a turn = new. rgb light, a = how much it hides
vec4 moonDisc(vec2 p, float a) {
    float r = length(p), soft = max(1.6 / (gbufferProjection[1][1] * viewHeight * 0.5 * MOON_SIZE), 0.03); // the picture is not smoothed after this
    if (r > 1.0 + soft) return vec4(0.0);
    float z = sqrt(max(1.0 - r * r, 0.0)), sun = dot(vec3(p, z), vec3(-sin(a), 0.0, cos(a))), lit = 2.0 * max(sun, 0.0) / (max(sun, 0.0) + z + 0.02); // dust throws light straight back: a full moon is as bright at its edge as in the middle
    vec3 c = moonPicture(p / max(r, 1.0));
    float grey = lum(c);
    c = mix(vec3(grey), c, 0.4) / max(grey, 1e-3) * 2.3 * pow(grey, 1.75) * vec3(0.84, 0.98, 1.28); // what the camera does to bright things would leave it flat and yellow
    c *= mix(0.62, 1.0, smoothstep(0.0, 0.75, z)); // a ball, not a coin
    float dusk = smoothstep(-0.02, 0.55, sun + 0.55 * max(cos(a), 0.0) * step(0.99, cos(a)));
    float cover = smoothstep(1.0 + soft, 1.0 - soft, r);
    return vec4(c * (1.6 * min(lit, 1.3) * dusk + 0.004) * cover * cover, cover * (0.5 + 0.5 * smoothstep(0.0, 0.5, dusk * lit))); // squared: this bright, half a pixel of it would look like a whole one
}
