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
    float r = length(p);
    if (r > 1.0) return vec4(0.0);
    float z = sqrt(1.0 - r * r), sun = dot(vec3(p, z), vec3(-sin(a), 0.0, cos(a))), lit = sun > 0.0 ? 2.0 * sun / (sun + z + 1e-3) : 0.0; // dust throws light straight back: a full moon is as bright at its edge as in the middle
    return vec4(moonPicture(p) * (1.45 * min(lit, 1.3) * smoothstep(0.0, 0.10, sun) + 0.008), 1.0) * smoothstep(1.0, 0.98, r);
}
