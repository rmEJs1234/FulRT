// Rough: mirror off one of its many tiny facets (GGX), the average over time is a blurred mirror
vec3 mirrorDir(vec3 v, vec3 n, float a) {
    if (a <= 0.0025) return reflect(v, n);
    float u = rand(), cosT = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), sinT = sqrt(max(1.0 - cosT * cosT, 0.0)), phi = rand() * 6.2831853;
    vec3 t = normalize(cross(abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
    vec3 r = reflect(v, t * cos(phi) * sinT + cross(n, t) * sin(phi) * sinT + n * cosT);
    return r - 2.0 * min(dot(r, n), 0.0) * n;
}
// A ray that water, glass or a mirror sends out: in first person it does not see the own body, just like the player. mirrored = the way back from a mirror
Hit look(vec3 o, vec3 d, float tMax, bool skipEntities, bool mirrored) {
    Hit h = trace(o, d, tMax, ivec3(-1), skipEntities);
    if (dot(relativeEyePosition, relativeEyePosition) > 0.25) return h;
#ifdef SELF_REFLECTION
    if (mirrored) return h;
#endif
    vec3 dye = tint;
    for (int i = 0; i < 9 && h.hit && h.texel.x < 0 && (h.data >> 28) == 9u; i++) { // through the body, whatever is behind it still counts
        vec3 on = h.pos - h.normal * 0.002 + d * 0.003;
        h = trace(on, d, tMax - length(on - o), ivec3(-1), i == 8);
        dye *= tint;
    }
    tint = dye;
    return h;
}
