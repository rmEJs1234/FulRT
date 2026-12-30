// Sunlight on the ground below waves. Every spot of the surface sends its light somewhere else, bent by the slope of the wave there, and this
// adds up all that arrives at one place. prepare2.csh keeps the slopes around the camera. Needs water.glsl and stare.glsl
const float CELL = 0.125;
const int CELLS = 512;
int slopeSlot(ivec2 c) { c &= CELLS - 1; return c.y * CELLS + c.x; }
// world = the ground, down = how far below the surface. Averages 1
float asSet(float c) { return max(mix(1.0, c, CAUSTICS), 0.0); }
float focused(vec3 world, float down) {
    vec3 l = lightInWater();
    vec2 at = world.xz + l.xz / l.y * down, away = abs(at - cameraPosition.xz);
    float known = smoothstep(31.0, 24.0, max(away.x, away.y));
    if (known <= 0.0) return asSet(caustic(alongLight(world)));
    float bend = 7.5 * (1.0 - exp(-down / 2.2)); // more than real where it is shallow, or only deep water would show any
    vec2 q = at / CELL;
    ivec2 base = ivec2(floor(q));
    float sum = 0.0;
    for (int y = -4; y <= 5; y++) for (int x = -4; x <= 5; x++) {
        ivec2 c = base + ivec2(x, y);
        vec2 off = unpackHalf2x16(slopes[slopeSlot(c)]) * bend;
        off = (vec2(c) - q) * CELL + off * min(1.0, 0.42 / max(length(off), 1e-4));
        float w = max(1.0 - dot(off, off) * 16.0, 0.0);
        sum += w * w;
    }
    sum = min(sum / 4.189, 4.5);
    return asSet(known >= 1.0 ? sum : mix(caustic(alongLight(world)), sum, known));
}
