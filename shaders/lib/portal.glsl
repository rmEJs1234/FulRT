// The portals are holes to somewhere else, drawn in the pixels of the game. Needs lib/sky.glsl and lampWord()
const uint NETHER = 0x9e38ffu, END = 0x9e99ffu; // the colours that shadow.gsh gives them, which is how they are told from everything else
bool isPortal(uint word, uint kind) { return (word & 0xffffffu) == kind && ((word >> 24) & 15u) != 0u; }
bool portalAt(ivec3 cell, uint kind) { return all(greaterThanEqual(cell, ivec3(0))) && all(lessThan(cell, VOL)) && isPortal(lampWord(cell), kind); }

struct Opening { vec2 at, size; vec3 across, along; }; // from its middle, half of its size, the axes both are measured in
Opening openingAt(vec3 pos, vec3 n, uint kind) {
    ivec3 side = abs(n.y) > 0.5 || abs(n.z) > 0.5 ? ivec3(1, 0, 0) : ivec3(0, 0, 1), up = abs(n.y) > 0.5 ? ivec3(0, 0, 1) : ivec3(0, 1, 0);
    vec3 o = toVoxel(pos) - n * 0.01;
    ivec3 cell = ivec3(floor(o));
    vec4 ends = vec4(0.0);
    for (int k = 0; k < 4; k++) for (int i = 1, last = 0; i < 22 && i - last < (kind == END ? 3 : 2); i++) // the one in the End has a pillar in its middle
        if (portalAt(cell + (k < 2 ? side : up) * (k % 2 * 2 - 1) * i, kind)) ends[k] = float(last = i);
    vec2 here = vec2(dot(vec3(cell), vec3(side)), dot(vec3(cell), vec3(up))), low = here - ends.xz, high = here + 1.0 + ends.yw, size = (high - low) * 0.5;
    if (kind == END) size = vec2(max(size.x, size.y)); // its corners are missing in the End
    return Opening(vec2(dot(o, vec3(side)), dot(o, vec3(up))) - (low + high) * 0.5, size, vec3(side), vec3(up));
}
vec2 toPixel(vec2 p) { return (floor(p * 16.0) + 0.5) / 16.0; }

// slide = how far the view moves sideways per block of depth. a = how much it hides of what is behind
vec4 netherPortal(vec2 at, vec2 size, vec2 slide) {
    float t = frameTimeCounter, body = 0.0;
    vec3 sum = vec3(0.045, 0.008, 0.11);
    for (int i = 0; i < 5; i++) { // from the front to the back, one whirl behind the other
        float deep = float[5](0.0, 0.35, 0.9, 1.8, 3.2)[i];
        vec2 e = toPixel(at + slide * deep) / size;
        float r = length(e), a = atan(e.y, e.x) + 2.1 / (r + 0.32) + t * (0.32 + 0.07 * float(i)); // the closer to the middle the more it is wound up
        float wave = noise3(vec3(cos(a) * 1.7, sin(a) * 1.7, r * 1.9 + t * 0.22 + float(i) * 7.3)), strand = pow(1.0 - abs(wave * 2.0 - 1.0), 7.0);
        vec3 c = mix(vec3(0.95, 0.10, 1.00), vec3(0.16, 0.03, 1.00), float(i) * 0.25);
        sum += c * (strand * strand * 0.62 + smoothstep(0.55, 0.85, wave) * 0.07) * (1.0 - 0.13 * float(i)) + vec3(0.9, 0.45, 1.0) * pow(strand, 9.0) * 0.30;
        body += strand;
    }
    vec2 far = toPixel(at + slide * 4.5) / size, close = size - abs(toPixel(at));
    float edge = min(close.x, close.y), lick = noise3(vec3(toPixel(at) * 2.6, t * 0.8));
    sum += vec3(1.1, 0.50, 1.6) * exp(-dot(far, far) * 14.0) * (0.75 + 0.15 * sin(t * 1.7)); // the light at the other end
    float rim = exp(-edge * 5.0) * (0.25 + 1.9 * lick * lick);
    sum += vec3(0.62, 0.08, 1.20) * rim * 0.75 + vec3(1.0, 0.60, 1.0) * smoothstep(0.75, 1.25, rim) * 0.6;
    return vec4(sum, clamp(0.86 + body * 0.15 + rim * 0.3, 0.0, 0.98));
}

vec3 endPortal(vec2 at, vec2 size, vec2 slide) {
    float t = frameTimeCounter;
    vec3 sum = vec3(0.004, 0.009, 0.020);
    slide += mix(vec2(-1e-4), vec2(1e-4), greaterThanEqual(slide, vec2(0.0)));
    // A black hole hangs below its middle and draws everything in
    vec2 q = toPixel(at + slide * 0.9) / size.x;
    float r = length(q), a = atan(q.y, q.x) + 2.3 * log(r + 0.06) - t * 0.22, hole = smoothstep(0.235, 0.275, r);
    float arms = pow(0.5 + 0.5 * cos(a * 2.0), 2.5), dust = noise3(vec3(cos(a) * 2.2, sin(a) * 2.2, r * 5.0 - t * 0.06));
    vec3 hue = mix(vec3(0.75, 1.00, 0.90), mix(vec3(0.10, 0.85, 0.70), vec3(0.34, 0.12, 0.95), smoothstep(0.45, 1.05, r)), smoothstep(0.25, 0.50, r));
    sum += hue * (arms * 0.85 + 0.12) * (0.25 + 1.5 * dust * dust) * smoothstep(1.25, 0.25, r) * hole;
    sum += vec3(0.80, 1.25, 1.10) * exp(-pow((r - 0.285) / 0.040, 2.0)) * (1.0 + 0.9 * cos(atan(q.y, q.x) + t * 0.5)); // the ring right around it, brighter on the side that comes towards you
    for (int i = 0; i < 5; i++) { // stars, what lies deeper moves less with the camera
        float deep = float[5](0.5, 1.4, 2.8, 5.0, 9.0)[i], wide = 16.0 / (1.0 + deep * 0.35); // pixels per block, so that they do not get too small down there
        ivec2 cell = ivec2(floor((at + slide * deep + float(i) * 13.7) * wide));
        float r0 = hashCell(ivec3(cell, 400 + i)), r1 = hashCell(ivec3(cell, 420 + i));
        if (r0 < float[5](0.002, 0.005, 0.008, 0.010, 0.012)[i]) sum += mix(vec3(0.45, 1.00, 0.88), vec3(0.75, 0.62, 1.00), step(0.55, r1)) * (0.15 + 2.6 * r1 * r1 * r1 * r1) * (0.75 + 0.25 * sin(t * (0.8 + 1.6 * r1) + r0 * 900.0)) * mix(1.0, hole, float(i > 0)) * (1.0 - 0.1 * float(i));
    }
    // Light runs down the four sides of the shaft
    vec2 w = (sign(slide) * size - at) / slide;
    float down = min(w.x, w.y);
    if (down < 6.0) {
        vec2 on = at + slide * down;
        ivec2 cell = ivec2(floor(vec2(w.x < w.y ? on.y : on.x, down) * 16.0));
        int side = w.x < w.y ? slide.x > 0.0 ? 0 : 1 : slide.y > 0.0 ? 2 : 3;
        float h = hashCell(ivec3(cell.x, side, 440)), y = (float(cell.y) + 0.5) / 16.0, trail = pow(fract(-y * (0.35 + 0.3 * h) + t * (0.10 + 0.16 * h) + h * 17.0), 5.0);
        float fog = noise2(vec2(float(cell.x) / 16.0 * 1.6 + float(side) * 9.0, y * 0.8 - t * 0.18));
        sum += mix(vec3(0.16, 0.95, 0.78), vec3(0.42, 0.20, 1.00), smoothstep(0.1, 2.2, y)) * (fog * fog * 0.55 + trail * step(0.45, hashCell(ivec3(cell.x, side, 441))) * 0.9) * exp(-y * 1.1);
    }
    return sum;
}
// What a ray sees of one that it hit. False: that was something else
bool portalSeen(uint word, vec3 pos, vec3 n, vec3 v, out vec4 seen) {
    bool nether = isPortal(word, NETHER);
    seen = vec4(0.0);
    if (!nether && !isPortal(word, END)) return false;
    Opening o = openingAt(pos, n, nether ? NETHER : END);
    vec2 slide = vec2(dot(v, o.across), dot(v, o.along)) / max(abs(dot(v, n)), 0.16);
    seen = nether ? netherPortal(o.at, o.size, slide) : vec4(endPortal(o.at, o.size, slide), 1.0);
    return true;
}
