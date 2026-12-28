// The eyes of mobs shine like torches. What the air shows of that: a glow around the eyes and the beam in front of them. Needs common.glsl.
// shadow.gsh lists the eyes, prepare.csh measures how far each beam gets
struct Stare { vec4 place; vec4 way; }; // place from the camera, w = length of the beam; direction, w = colour and how wide the eye is
const uint MAX_STARES = 64u, MAX_HEARTS = 4u;
layout(std430, binding = 6) buffer Stares { uint stareCount; float roomSeen, roomSoft; uint heartCount; Stare stares[MAX_STARES]; Stare hearts[MAX_HEARTS]; }; // hearts of wardens: w = how hard it beats right now
const vec3 HEART = vec3(0.07, 0.80, 0.95);
const float BEAM = 7.0;
// half the width of an eye in steps of 1/64 block above the 9 bits of its colour
float packStare(uint tone, float wide) { return float(tone | (min(uint(wide * 64.0 + 0.5), 63u) << 9)); }
vec3 stareColor(uint v) { return toLinear(vec3((v >> 6) & 7u, (v >> 3) & 7u, v & 7u) / 7.0); }

vec3 stareLight(vec3 dir, float len) {
    vec3 sum = vec3(0.0);
    for (uint i = 0u; i < min(stareCount, MAX_STARES); i++) {
        vec3 e = stares[i].place.xyz, way = stares[i].way.xyz;
        float reach = stares[i].place.w, along = dot(dir, e), b = dot(dir, way);
        uint look = uint(stares[i].way.w);
        vec3 c = stareColor(look);
        if (along > 0.0 && along < len + 0.3) { // around the eyes, only from in front of them
            vec3 off = dir * along - e, side = normalize(vec3(-way.z, 0.0, way.x) + vec3(1e-5, 0.0, 0.0));
            float wide = float(look >> 9) / 64.0, h = length(off - side * clamp(dot(off, side), -wide, wide)); // as wide as the eye is
            sum += c * smoothstep(0.05, -0.45, b) * (0.13 * exp(-h * 15.0) + 0.016 * exp(-h * 3.2));
        }
        float a = clamp((b * along - dot(way, e)) / max(1.0 - b * b, 1e-3), 0.0, reach), t = clamp(along + b * a, 0.0, len); // where the view passes the middle of the beam
        float w = 0.12 + 0.42 * a, r = length(dir * t - e - way * a);
        if (r < w * 2.0) sum += c * 0.0018 * exp(-2.0 * r * r / (w * w)) / ((w + 0.22) * (w + 0.22)) * smoothstep(BEAM, 0.0, a) / max(sqrt(1.0 - b * b), 0.45);
    }
    for (uint i = 0u; i < min(heartCount, MAX_HEARTS); i++) { // a glow in the air in front of the chest
        vec3 e = hearts[i].place.xyz;
        float along = clamp(dot(dir, e), 0.0, len), h = length(dir * along - e);
        sum += HEART * hearts[i].place.w * smoothstep(0.35, -0.35, dot(dir, hearts[i].way.xyz)) * (0.20 * exp(-h * 7.0) + 0.05 * exp(-h * 1.8)) * smoothstep(-0.6, 0.2, len - dot(dir, e));
    }
    return sum;
}
