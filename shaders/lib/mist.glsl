// Fog that lies over low ground and water around sunrise and burns off in the morning. Needs common.glsl and sky.glsl.
// shortcut: low means near sea level, valleys up in the mountains get none
uniform int worldTime;
uniform float moist; // little in dry biomes, see shaders.properties
const float MIST_LOW = 63.0, MIST_HIGH = 8.0;
// How much of it there is right now. Every morning has its own share
float morningMist() {
    if (MORNING_FOG <= 0.0 || !hasSkylight || inEnd) return 0.0;
    vec3 s = sunDir();
    float share = hashCell(ivec3(worldDay + (worldTime > 12000 ? 1 : 0), 5, 77));
    return MORNING_FOG * mix(0.45, 1.0, share) * smoothstep(-0.30, 0.0, s.y) * smoothstep(0.55, 0.12, s.y) * smoothstep(0.0, 0.3, s.x) * moist * (1.0 - skyRain)
        * smoothstep(0.1, 0.6, float(eyeBrightnessSmooth.y) / 240.0);
}
float mistAtEye() { return exp(-max(cameraPosition.y - MIST_LOW, 0.0) / MIST_HIGH); }
// What is left of the light from there
float throughMist(vec3 dir, float dist) {
    float much = morningMist();
    if (much <= 0.0) return 1.0;
    dist = min(max(dist - indoors, 0.0), 500.0);
    float rise = dir.y / MIST_HIGH, x = clamp(rise * dist, -max(cameraPosition.y - MIST_LOW, 0.0) / MIST_HIGH - 0.5, 30.0);
    float depth = mistAtEye() * (abs(x) > 1e-3 ? (1.0 - exp(-x)) / x : 1.0) * dist, wisps = 0.0;
    for (int i = 0; i < 4; i++) { // slowly drifting banks
        vec2 p = cameraPosition.xz + dir.xz * min(dist, 140.0) * float[4](0.12, 0.35, 0.65, 1.0)[i];
        wisps += noise2(p * 0.024 + frameTimeCounter * 0.02) * 0.65 + noise2(p * 0.075 - frameTimeCounter * 0.03) * 0.35;
    }
    return exp(-depth * 0.012 * much * (0.25 + 1.5 * wisps * 0.25));
}
vec3 mistColor(vec3 dir) {
    vec3 around = mix(skyRadiance(normalize(vec3(dir.x, 0.02, dir.z))), skyRadiance(vec3(0.0, 1.0, 0.0)), 0.35);
    around = mix(vec3(lum(around)), around, 0.5); // droplets are white
    return around * 0.85 + lightRadiance() * ((5.0 - 5.0 * exp(-phase(dot(dir, lightDir()), 0.65) * 0.2)) * 0.045 + 0.02);
}
