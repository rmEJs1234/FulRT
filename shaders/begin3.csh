#version 430 compatibility
// Plants are springs: whoever walks through pushes them aside, and once let go they swing back and forth until they are
// still again. One spring per column of blocks, for 32x32 columns around the player. lib/wind.glsl bends the plants by it
// shortcut: only the player pushes, mobs walk through without a trace
layout(local_size_x = 32, local_size_y = 32) in;
const ivec3 workGroups = ivec3(1, 1, 1);
#include "/lib/common.glsl"
layout(std430, binding = 4) buffer Plants { uint others[20]; vec4 spring[1024]; float ground[1024]; }; // others: see begin.csh, 17 = fresh. spring: lean and its speed
uniform vec3 relativeEyePosition; // player to camera, not zero in third person

void main() {
    ivec2 slot = ivec2(gl_GlobalInvocationID.xy);
    int i = slot.y * 32 + slot.x;
    vec3 eye = cameraPosition - relativeEyePosition;
    ivec2 from = ivec2(floor(eye.xz)) - 16, cell = from + ((slot - from) & 31);
    vec2 off = vec2(cell) + 0.5 - eye.xz;
    float away = length(off), feet = eye.y - 1.62;
    vec4 s = spring[i];
    if (others[17] == 1u || max(abs(off.x), abs(off.y)) > 15.0 || !(dot(s, s) < 1e6)) s = vec4(0.0); // another column takes this place soon
    if (dot(s, s) < 1e-4 || feet < ground[i]) ground[i] = feet; // the plant stands where the feet were, a jump lets go of it
    vec2 dir = off / max(away, 0.2), x = s.xy, v = s.zw;
    float press = smoothstep(1.3, 0.3, away) * smoothstep(1.6, 1.0, feet - ground[i]);
    float w = 8.0 * (0.93 + 0.14 * fract(sin(dot(vec2(cell & 1023), vec2(12.9898, 78.233))) * 43758.5453)); // neighbours do not swing in step
    float time = min(frameTime, 0.1);
    int steps = max(int(ceil(time * 200.0)), 1);
    float h = time / float(steps);
    for (int k = 0; k < steps; k++) {
        vec2 a = -w * w * x - 0.2 * w * v;
        float lack = press * 2.1 - dot(x, dir);
        if (press > 0.0 && lack > 0.0) a += dir * lack * 400.0 - v * 26.0; // legs push, they never pull
        v += a * h;
        x += v * h;
    }
    spring[i] = vec4(x, v);
}
