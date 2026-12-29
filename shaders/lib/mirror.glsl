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
    Hit h;
    vec3 dye = vec3(1.0), on = o;
    bool own = dot(relativeEyePosition, relativeEyePosition) <= 0.25;
#ifdef SELF_REFLECTION
    own = own && !mirrored;
#endif
    for (int i = 0; i < 10; i++) { // through the body, whatever is behind it still counts
        h = trace(on, d, tMax - length(on - o), ivec3(-1), skipEntities || i == 9);
        dye *= tint;
        if (!own || !h.hit || h.texel.x >= 0 || (h.data >> 28) != 9u) break;
        on = h.pos - h.normal * 0.002 + d * 0.003;
    }
    tint = dye;
    return h;
}
// How much sky there is where a mirrored ray ended. The mirror may hang deep inside a room and still show what is out in the open. o, d = the ray
float skyAtEnd(float skyVis, vec3 o, vec3 d, Hit h) {
    if (!hasSkylight || skyVis >= 1.0) return skyVis;
    vec3 dye = tint, on = mix(d, vec3(1e-6), lessThan(abs(d), vec3(1e-6))), out3 = (vec3(greaterThan(on, vec3(0.0))) * vec3(VOL) - o) / on; // to the end of the known world
    vec3 end = h.hit ? h.pos + h.normal * 0.01 : o + d * max(min(out3.x, min(out3.y, out3.z)) - 0.5, 0.0);
    bool roof = trace(end, vec3(0.0, 1.0, 0.0), 1e9, ivec3(-1), true).hit;
    tint = dye;
    return roof ? skyVis : 1.0;
}
