// Where something is on the shadow map, 0 to 1. p from the camera. Close things get most of the map. z grows by 1 in 512 blocks away from the sun
const float SUN_WIDE = 192.0, SUN_CENTRE = 0.15;
float sunPull(vec2 v) { return SUN_CENTRE + (1.0 - SUN_CENTRE) * length(v); }
vec3 sunMapAt(vec3 p) {
    vec3 l = lightDir(), x = normalize(cross(vec3(0.0, 0.0, 1.0), l)); // of its own, the light of the End does not come from where Iris thinks
    vec2 v = vec2(dot(p, x), dot(p, cross(l, x))) / SUN_WIDE;
    return vec3(v / sunPull(v), -dot(p, l) / 256.0) * 0.5 + 0.5;
}
// Size of one pixel of it, in blocks
float sunTexel(vec3 p) {
    vec3 l = lightDir();
    float pull = sunPull(vec2(length(p - l * dot(p, l)) / SUN_WIDE, 0.0));
    return SUN_WIDE * 2.0 / float(shadowMapResolution) * pull * pull / SUN_CENTRE;
}
