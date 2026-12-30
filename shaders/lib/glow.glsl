// The air around lamps glows, and whoever stands before one throws a shadow into it. How much light there would be with nothing in the way is
// worked out exactly here, so it has no noise. composite.fsh only finds out with rays which share of it is left. Needs stare.glsl, prepare.csh fills the list
const float GLOW_WIDE = 12.0;
// Of one lamp, on the way up to len. b = where the view passes it, span = from which to which angle it is seen on that way, a = how far off
float airOf(vec3 place, vec3 dir, float len, out float b, out vec2 span, out float a) {
    b = dot(dir, place);
    a = sqrt(max(dot(place, place) - b * b, 0.0) + 1.0);
    span = vec2(atan(-b, a), atan(len - b, a));
    vec3 off = dir * clamp(b, 0.0, len) - place;
    float window = max(1.0 - dot(off, off) / (GLOW_WIDE * GLOW_WIDE), 0.0);
    return (span.y - span.x) / a * window * window;
}
vec3 lampAir(vec3 dir, float len) {
    vec3 sum = vec3(0.0);
    float b, a;
    vec2 span;
    for (uint i = 0u; i < min(glowCount, MAX_GLOWS); i++) sum += glows[i].light * airOf(glows[i].place, dir, min(len, 64.0), b, span, a);
    sum *= LIGHT_STRENGTH * 0.0055 * LAMP_HAZE;
    return sum / (1.0 + 3.0 * lum(sum)); // a ceiling full of lamps must not hide the room
}
