// Wind in plants and leaves. Needs common.glsl and sky.glsl.
// Gusts roll over the land: plants lie down one after another as the front passes, spring back a little too far behind
// it and hardly move in between. Whoever walks through them pushes them aside, begin3.csh lets them swing back.
uniform vec3 relativeEyePosition; // player to camera, not zero in third person
layout(std430, binding = 4) readonly buffer Plants { uint others[20]; vec4 spring[1024]; float ground[1024]; }; // see begin3.csh
const vec2 WIND_DIR = vec2(0.953, 0.303);

float gust(float along, float across, float t) {
    return smoothstep(0.42, 0.80, noise2(vec2((along - t * 8.0) * 0.075, across * 0.03))) * (1.0 + 0.5 * rainStrength) + 0.25 * rainStrength;
}

// How far a corner is moved. id: 40 leaves, 41 plant, 42 and 43 lower and upper half of a tall one.
// world: position in the world, rel: from the camera, toMid: to the middle of its block, sky: skylight, no wind without, ago: seconds back in time
vec3 sway(int id, vec3 world, vec3 rel, vec3 toMid, float sky, float ago) {
    if (WIND <= 0.0 || id < 40 || id > 43) return vec3(0.0);
    vec3 cell = floor(world + toMid);
    float t = frameTimeCounter - ago;
    vec2 p = id == 40 ? world.xz : cell.xz + 0.5, side = vec2(-WIND_DIR.y, WIND_DIR.x);
    float along = dot(p, WIND_DIR), across = dot(p, side), now = gust(along, across, t), bend = 1.3 * now - 0.45 * gust(along, across, t - 0.5);
    if (id == 40) { // only by position, so that neighbouring blocks stay together
        float q = dot(world, vec3(1.7, 2.3, 1.3));
        vec3 flutter = vec3(sin(q + t * 2.1), 0.6 * sin(q * 1.3 + t * 2.7), cos(q * 0.9 + t * 1.9)) * 0.022 * (0.5 + 1.5 * now);
        return (vec3(WIND_DIR.x, 0.0, WIND_DIR.y) * bend * 0.07 + flutter) * WIND;
    }
    float r = hashCell(ivec3(cell.x, id == 43 ? cell.y - 1.0 : cell.y, cell.z)) * 6.2831853;
    float height = clamp(0.5 - toMid.y, 0.0, 1.0) + (id == 43 ? 1.0 : 0.0);
    float calm = 0.12 * sin(t * 1.7 + r), tremble = (id == 41 ? 0.10 : 0.05) * now * sin(t * 11.0 + r * 5.0);
    vec2 lean = (WIND_DIR * (bend * (0.85 + 0.05 * r) + calm + tremble) + side * (0.10 * sin(t * 1.3 + r * 3.0) + 0.5 * tremble)) * WIND * mix(0.1, 1.0, smoothstep(0.3, 0.9, sky));
    if (id != 41) lean *= 0.42; // tall ones are stiffer, their tips would swing by a whole block
    vec3 eye = rel + toMid + relativeEyePosition;
    if (max(abs(eye.x), abs(eye.z)) < 15.0) {
        ivec2 slot = ivec2(cell.xz) & 31;
        int i = slot.y * 32 + slot.x;
        lean += (spring[i].xy - spring[i].zw * ago) * (id == 41 ? 1.0 : 0.7) * smoothstep(1.6, 1.0, abs(world.y + toMid.y - 0.5 - ground[i]));
    }
    vec2 d = lean * height * height * (id == 41 ? 0.32 : 0.16);
    d *= min(1.0, 0.8 * height / max(length(d), 1e-4));
    return vec3(d.x, sqrt(max(height * height - dot(d, d), 0.0)) - height, d.y); // bends, does not stretch
}
