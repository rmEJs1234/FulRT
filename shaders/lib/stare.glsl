// The eyes of mobs shine like torches. What the air shows of that: a glow around the eyes and the beam in front of them. Needs common.glsl.
// shadow.gsh lists the eyes, prepare.csh measures how far each beam gets
struct Stare { vec4 place; vec4 way; }; // place from the camera, w = length of the beam; direction, w = colour
layout(std430, binding = 6) buffer Stares { uint stareCount; uint starePad[3]; Stare stares[]; };
const uint MAX_STARES = 32u;
const float BEAM = 14.0;
vec3 stareColor(uint v) { return toLinear(vec3((v >> 6) & 7u, (v >> 3) & 7u, v & 7u) / 7.0); }

vec3 stareLight(vec3 dir, float len) {
    vec3 sum = vec3(0.0);
    for (uint i = 0u; i < min(stareCount, MAX_STARES); i++) {
        vec3 e = stares[i].place.xyz, way = stares[i].way.xyz;
        float reach = stares[i].place.w, along = dot(dir, e), b = dot(dir, way);
        vec3 c = stareColor(uint(stares[i].way.w));
        if (along > 0.0 && along < len + 0.3) { // around the eyes, only from in front of them
            float h = length(e - dir * along);
            sum += c * smoothstep(0.05, -0.45, b) * (0.55 * exp(-h * 9.0) + 0.10 * exp(-h * 2.6));
        }
        float a = clamp((b * along - dot(way, e)) / max(1.0 - b * b, 1e-3), 0.0, reach), t = clamp(along + b * a, 0.0, len); // where the view passes the middle of the beam
        float w = 0.07 + 0.20 * a, r = length(dir * t - e - way * a);
        if (r < w * 2.0) sum += c * 0.016 * exp(-2.0 * r * r / (w * w)) / ((w + 0.22) * (w + 0.22)) * smoothstep(BEAM, 0.0, a) / max(sqrt(1.0 - b * b), 0.45);
    }
    return sum;
}
