// The eyes of mobs shine like torches. What the air shows of that: a glow around the eyes and the beam in front of them. Needs common.glsl.
// shadow.gsh lists the eyes, prepare.csh measures how far each beam gets
struct Stare { vec4 place; vec4 way; }; // place from the camera, w = length of the beam; direction, w = colour and how wide the eye is
struct Glow { vec3 place; float spare; vec3 light; uint lamp; }; // from the camera, how bright it is right now, its entry in the list of lamps
const uint MAX_STARES = 64u, MAX_HEARTS = 4u, MAX_GLOWS = 48u;
layout(std430, binding = 6) buffer Stares { uint stareCount; float roomSeen, roomSoft; uint heartCount; Stare stares[MAX_STARES]; Stare hearts[MAX_HEARTS]; uvec4 veins[MAX_HEARTS]; uint glowCount; float glowReach, waterTop, spare; Glow glows[MAX_GLOWS]; uint slopes[]; }; // hearts of wardens: w = how hard it beats right now. veins: 12 rows of 8 pixels, w = rows in use
const vec3 HEART = vec3(0.07, 0.80, 0.95);
const float BEAM = 7.0;
// half the width of an eye in steps of 1/64 block above the 9 bits of its colour
float packStare(uint tone, float wide) { return float(tone | (min(uint(wide * 64.0 + 0.5), 63u) << 9)); }
vec3 stareColor(uint v) { return toLinear(vec3((v >> 6) & 7u, (v >> 3) & 7u, v & 7u) / 7.0); }

// Share of the pixels around q that shine, q in pixels from the middle of the heart
float veinsAt(uint i, vec2 q, float sharp, int around) {
    q += vec2(4.0, float(veins[i].w) * 0.5);
    ivec2 c = ivec2(floor(q));
    vec2 sum = vec2(0.0);
    for (int y = c.y - around; y <= c.y + around; y++) for (int x = c.x - around; x <= c.x + around; x++) {
        vec2 off = vec2(x, y) + 0.5 - q;
        float w = exp(-dot(off, off) * sharp);
        sum += vec2(x >= 0 && x < 8 && y >= 0 && y < 12 ? float((veins[i][y >> 2] >> ((y & 3) * 8 + x)) & 1u) : 0.0, 1.0) * w;
    }
    return sum.x / sum.y;
}
void heartSides(vec3 way, out vec3 right, out vec3 up) {
    right = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(1e-5, 0.0, 0.0));
    up = cross(way, right);
}
// Light of a heart at pos, d = from there to the heart
vec3 heartLight(uint i, vec3 pos, vec3 n, out vec3 d) {
    d = hearts[i].place.xyz - pos;
    float d2 = dot(d, d), len = sqrt(d2 + 1e-4), window = max(1.0 - d2 / (18.0 * 18.0), 0.0), ahead = smoothstep(-0.25, 0.55, -dot(d, hearts[i].way.xyz) / len);
    vec3 aim = normalize(hearts[i].way.xyz - vec3(0.0, 0.75, 0.0)), right, up; // down, so that it falls on the ground close by
    heartSides(aim, right, up);
    float away = -dot(d, aim), shape = away > 0.0 ? veinsAt(i, vec2(-dot(d, right), dot(d, up)) / ((away + 0.1) * 0.13), 1.6, 2) : 0.0;
    return HEART * hearts[i].place.w * (max(dot(n, d) / len, 0.0) * 0.8 + 0.2) * ahead * window * window * LIGHT_STRENGTH * 0.9 / (d2 + 1.2) * mix(0.05, 3.0, shape);
}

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
        float across = dot(dir, hearts[i].way.xyz), glow = 0.0;
        if (h < 0.8 && across < -0.05) { // where the view meets the chest, in pixels
            vec3 right, up, on = dir * (dot(e, hearts[i].way.xyz) / across) - e;
            heartSides(hearts[i].way.xyz, right, up);
            glow = 0.55 * veinsAt(i, vec2(dot(on, right), -dot(on, up)) * 16.0, 0.16, 4);
        }
        sum += HEART * hearts[i].place.w * smoothstep(0.35, -0.35, dot(dir, hearts[i].way.xyz)) * (glow + 0.04 * exp(-h * 1.8)) * smoothstep(-0.6, 0.2, len - dot(dir, e));
    }
    return sum;
}
