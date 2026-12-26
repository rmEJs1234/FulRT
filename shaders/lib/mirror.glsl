// Rough: mirror off one of its many tiny facets (GGX), the average over time is a blurred mirror
vec3 mirrorDir(vec3 v, vec3 n, float a) {
    if (a <= 0.0025) return reflect(v, n);
    float u = rand(), cosT = sqrt((1.0 - u) / (1.0 + (a * a - 1.0) * u)), sinT = sqrt(max(1.0 - cosT * cosT, 0.0)), phi = rand() * 6.2831853;
    vec3 t = normalize(cross(abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
    vec3 r = reflect(v, t * cos(phi) * sinT + cross(n, t) * sin(phi) * sinT + n * cosT);
    return r - 2.0 * min(dot(r, n), 0.0) * n;
}
