layout(std430, binding = 2) readonly buffer Triangles { uint tris[]; };
#ifndef RT_CORES
uniform usampler3D voxelTex;
uniform usampler3D faceTex;
uniform usampler3D headTex;
uniform usampler3D uvSideTex;
uniform usampler3D uvTopTex;
uniform usampler3D brickTex;
uniform usampler3D maskTex;
uniform sampler2D atlasTex;
layout(std430, binding = 1) readonly buffer LightGrid { uint grid[]; };
layout(std430, binding = 3) readonly buffer Nodes { uint nodes[]; };
#endif

#ifdef NO_TINT // where only hit or miss counts. In final.fsh the unused colour even crashes NVIDIA's shader compiler (621.24)
#define DYE(c)
#else
#define DYE(c) tint *= c
#endif
const float EYES_OUT = 0.05;
vec3 lampAt = vec3(0.0); // where lampDark looks for bodies
#define ROUNDS(n) (n + min(frameCounter, 0))
vec3 tint = vec3(1.0); // what coloured glass left of the light, set by every trace()
// Light behind that glass. A lamp has little blue to let through, so part of its other light counts too: blue glass has to shine blue
vec3 dyed(vec3 light) {
    float most = max(tint.r, max(tint.g, tint.b)), least = min(tint.r, min(tint.g, tint.b));
    return mix(light, vec3(lum(light) + max(light.r, max(light.g, light.b))) * 0.5, 0.75 * (1.0 - least / max(most, 1e-4))) * tint;
}

// Pixel of a mob's texture at a place on one of its triangles, see bakeSkin in shadow.gsh. 0 = a hole
uint skinPixel(int t, vec2 b) {
    uint more = tris[t + 8];
    vec4 c = unpackUnorm4x8(tris[t + 7]);
    vec2 st = c.xy * (1.0 - b.x - b.y) + c.zw * b.x + unpackUnorm4x8(more).xy * b.y;
    ivec2 n = ivec2(more >> 16, more >> 21) & 31;
    ivec2 p = clamp(ivec2(st * vec2(n + 1)), ivec2(0), n);
    return tris[tris[t + 6] + uint(p.y * (n.x + 1) + p.x)];
}
uint skinned(uint word, uint pixel) { return (word & 0xff000000u) | (pixel & 0xffffffu); }

struct Hit { bool hit; vec3 pos; vec3 normal; uint data; ivec2 texel; };

#ifdef RT_CORES
#include "/lib/cores.glsl"
#else
// Atlas texel under a point on a full block face
ivec2 cubeTexel(ivec3 cell, vec3 p, int axis) {
    vec3 l = clamp(p - vec3(cell), 0.0, 0.9999);
    uint tile = axis == 1 ? texelFetch(uvTopTex, cell, 0).r : texelFetch(uvSideTex, cell, 0).r;
    if (axis != 1 && ((tile >> 30) & 1u) != 0u && (stoveWay(texelFetch(voxelTex, cell, 0).r) * (l - 0.5))[axis] <= 0.0) tile = texelFetch(uvTopTex, cell, 0).r;
    vec2 st = axis == 0 ? vec2(l.z, 0.9999 - l.y) : axis == 1 ? l.xz : vec2(l.x, 0.9999 - l.y);
    int px = 1 << int((tile >> 26) & 15u);
    return ivec2(tile & 8191u, (tile >> 13) & 8191u) * 2 - px / 2 + ivec2(st * float(px));
}

// For rays to a lamp, back to these after each: up to where bodies count, whether the ray goes on through them and only tells, whether they can hide the lamp from inside its block
float bodiesUntil = 1e9;
bool passBodies = false, metBody = false, bodiesHide = false;

// Closest triangle of one voxel's list
bool hitTriangles(ivec3 cell, vec3 o, vec3 d, float tMax, bool skipEntities, bool onlyEntities, inout Hit h) {
    bool found = false;
    uint node = texelFetch(headTex, cell, 0).r;
    for (int i = 0; i < 1024 && node != 0u; i++) {
        int t = int(nodes[(node - 1u) * 2u]) * 10;
        node = nodes[(node - 1u) * 2u + 1u];
        uint word = tris[t + 9];
        bool entity = (word >> 31) != 0u;
        if (entity ? skipEntities : onlyEntities) continue;
        vec2 h0 = unpackHalf2x16(tris[t + 3]), h1 = unpackHalf2x16(tris[t + 4]), h2 = unpackHalf2x16(tris[t + 5]);
        vec3 e1 = vec3(h0, h1.x), e2 = vec3(h1.y, h2);
        vec3 pv = cross(d, e2);
        float det = dot(e1, pv);
        if (abs(det) < 1e-9) continue;
        vec3 tv = o - vec3(uintBitsToFloat(tris[t]), uintBitsToFloat(tris[t + 1]), uintBitsToFloat(tris[t + 2]));
        float b1 = dot(tv, pv) / det;
        if (b1 < -1e-4 || b1 > 1.0001) continue;
        vec3 qv = cross(tv, e1);
        float b2 = dot(d, qv) / det;
        if (b2 < -1e-4 || b1 + b2 > 1.0001) continue;
        float dist = dot(e2, qv) / det;
        if (dist < 1e-4 || dist > tMax || (entity && dist > bodiesUntil)) continue;
        if (!entity && (word & GLASS) == GLASS) { // a pane: in through one side, out through the other
            DYE(sqrt(voxelColor(word)));
            continue;
        }
        ivec2 texel = ivec2(-1);
        if (entity) {
            uint pixel = skinPixel(t, vec2(b1, b2));
            if (pixel == 0u) continue;
            if (passBodies && !onlyEntities) {
                metBody = true;
                continue;
            }
            word = skinned(word, pixel);
        } else {
            vec2 uv = unpackUnorm2x16(tris[t + 6]) * (1.0 - b1 - b2) + unpackUnorm2x16(tris[t + 7]) * b1 + unpackUnorm2x16(tris[t + 8]) * b2;
            texel = ivec2(uv * vec2(textureSize(atlasTex, 0)));
            if (texelFetch(atlasTex, texel, 0).a < 0.1) continue;
        }
        tMax = dist;
        found = true;
        vec3 n = normalize(cross(e1, e2));
        if (dot(n, d) > 0.0) n = -n;
        h = Hit(true, o + d * dist + n * 0.002, n, word, texel);
    }
    return found;
}

#if defined RASTER && !defined KEEP_RAYS
#include "/lib/raster.glsl"
#else
// Voxel DDA: full faces are tested on entry, triangle lists inside each voxel.
// `stopCell` ends the ray early without a hit (used for shadow rays towards a light).
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) {
    Hit h = Hit(false, o, vec3(0.0), 0u, ivec2(-1));
    tint = vec3(1.0);
    uint glass = 0u;
    ivec3 cell = ivec3(floor(o));
    if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) return h;
    ivec3 stepDir = ivec3(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1, d.z < 0.0 ? -1 : 1);
    vec3 inv = vec3(stepDir) / max(abs(d), vec3(1e-6));
    ivec3 ahead = max(stepDir, ivec3(0));
    uint faces = texelFetch(faceTex, cell, 0).r;
    int top = d.y > 0.0 ? int(texelFetch(brickTex, ivec3(0, 16, 0), 0).r) : 99;
    ivec3 brick = cell >> 3;
    if (brick.y >= top) return h;
    ivec3 small = cell >> ivec3(2, 1, 2), room = ivec3(3); // room = size of the empty box around the ray, as powers of two
    uint mask = 0u;
    if (texelFetch(brickTex, brick, 0).r != 0u) {
        mask = texelFetch(maskTex, small, 0).r;
        room = mask == 0u ? ivec3(2, 1, 2) : ivec3(0);
    }
    for (int i = 0; i < 384; i++) {
        bool last = cell == stopCell;
        if (last && (!bodiesHide || (faces & 0x3f3fu) != 0u)) return h;
        vec3 side = (vec3(((cell >> room) + ahead) << room) - o) * inv;
        float t = min(side.x, min(side.y, side.z));
        if ((faces & HAS_TRIS) != 0u && hitTriangles(cell, o, last ? normalize(lampAt) : d, last ? length(lampAt) : min(t + 0.001, tMax), skipEntities, last, h)) return h;
        if (last || t > tMax) return h;
        int axis = side.x < side.y && side.x < side.z ? 0 : side.y < side.z ? 1 : 2;
        if (room.x != 0) {
            ivec3 low = (cell >> room) << room, high = low + (ivec3(1) << room) - 1, next = clamp(ivec3(floor(o + d * t)), low, high);
            next[axis] = stepDir[axis] > 0 ? high[axis] : low[axis];
            // The light's own voxel is never in an empty box, so the jump cannot miss stopCell
            cell = next;
        }
        cell[axis] += stepDir[axis];
        if (cell[axis] < 0 || cell[axis] >= VOL[axis]) return h;
        if (small != cell >> ivec3(2, 1, 2)) {
            small = cell >> ivec3(2, 1, 2);
            if (brick != cell >> 3) {
                brick = cell >> 3;
                if (brick.y >= top) return h;
                room = texelFetch(brickTex, brick, 0).r == 0u ? ivec3(3) : ivec3(0);
            }
            if (room.x != 3) {
                mask = texelFetch(maskTex, small, 0).r;
                room = mask == 0u ? ivec3(2, 1, 2) : ivec3(0);
            }
        }
        if (room.x != 0 || (mask >> ((cell.x & 3) | ((cell.z & 3) << 2) | ((cell.y & 1) << 4)) & 1u) == 0u) { // nothing in there to look at
            faces = glass = 0u;
            continue;
        }
        faces = texelFetch(faceTex, cell, 0).r;
        if (cell == stopCell) continue; // a lamp is not in its own way
        if ((faces & TINTED) != 0u) { // blocks of one colour in a row dye only once, like one thick piece
            uint word = texelFetch(voxelTex, cell, 0).r;
            if (word != glass) { DYE(voxelColor(word)); }
            glass = word;
        } else glass = 0u;
        int face = axis * 2 + (stepDir[axis] < 0 ? 1 : 0);
        if ((faces & (257u << face)) != 0u) {
            ivec2 texel = cubeTexel(cell, o + d * t, axis);
            if ((faces & (1u << face)) != 0u || texelFetch(atlasTex, texel, 0).a >= 0.1) {
                vec3 n = vec3(0.0);
                n[axis] = -float(stepDir[axis]);
                return Hit(true, o + d * t + n * 0.002, n, texelFetch(voxelTex, cell, 0).r, texel);
            }
        }
    }
    return h;
}
#endif
bool obstructed(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) { return trace(o, d, tMax, stopCell, skipEntities).hit; }
vec3 atlasColor(ivec2 texel) { return texelFetch(atlasTex, texel, 0).rgb; }
uint lampWord(ivec3 cell) { return texelFetch(voxelTex, cell, 0).r; }
uint lampAim(ivec3 cell) { return texelFetch(uvSideTex, cell, 0).r; }
uint lampSlide(ivec3 cell) { return texelFetch(uvTopTex, cell, 0).r; }
#endif

bool isLeafBlock(Hit h) { return h.texel.x >= 0 && (h.data >> 31) != 0u; }
vec3 hitAlbedo(Hit h) {
    if (h.texel.x < 0) return voxelColor(h.data);
    vec3 c = toLinear(atlasColor(h.texel));
    if (((h.data >> 24) & 15u) != 0u) return c;
    vec3 tint = voxelColor(h.data);
    c *= tint;
    return faded(c, isLeafBlock(h) ? autumn(c) : autumn(tint));
}
vec3 randomSphere() {
    float z = rand() * 2.0 - 1.0;
    float a = rand() * 6.2831853;
    return vec3(sqrt(max(1.0 - z * z, 0.0)) * vec2(cos(a), sin(a)), z);
}
vec3 cosineDir(vec3 n) { return normalize(n * 1.001 + randomSphere()); }

// Something in the way of a light that a body carries. own = how close to it bodies do not count: one that burns is all around its light, eyes lie on the outside
bool blockedToBody(vec3 o, vec3 d, float len, float own) {
#ifndef RT_CORES
    bodiesUntil = len - own;
    bool dark = trace(o, d, len, ivec3(-1), false).hit;
    bodiesUntil = 1e9;
    return dark;
#else
    float far = max(len - own, 0.0);
    vec3 dye = vec3(1.0);
    if (far > 0.0) {
        if (obstructed(o, d, far, ivec3(-1), false)) return true;
        dye = tint;
    }
    bool hit = obstructed(o + d * far, d, len - far, ivec3(-1), true);
    tint *= dye;
    return hit;
#endif
}

vec3 lightPlace(ivec3 cell, uint word) {
    if (word < BURNING) return vec3(cell) + 0.5;
    return vec3(cell) + ((word & AFLAME) != 0u ? vec3((word >> 16) & 255u, (word >> 8) & 255u, word & 255u) / 255.0 : vec3((word >> 19) & 31u, (word >> 14) & 31u, (word >> 9) & 31u) / 31.0);
}
// Share of an eye light that goes towards v, seen from the eyes
float eyeShape(ivec3 cell, vec3 v) {
    uint side = lampAim(cell), top = lampSlide(cell);
    vec3 aim = unpackAim(side), right = normalize(cross(vec3(0.0, 1.0, 0.0), aim) + vec3(1e-5, 0.0, 0.0)), up = cross(aim, right);
    float ahead = dot(v, aim);
    if (ahead <= 0.0) return 0.0;
    vec2 q = vec2(dot(v, right), -dot(v, up)) / ((ahead + 0.05) * 0.125) + vec2(4.0, float(side >> 28 & 7u) * 0.5) - 0.5, f = smoothstep(0.22, 0.78, fract(q)); // one pixel is an eighth of the distance wide
    vec4 on = vec4(0.0);
    for (int i = 0; i < 4; i++) {
        ivec2 p = ivec2(floor(q)) + ivec2(i & 1, i >> 1);
        if (p.x >= 0 && p.x < 8 && p.y >= 0 && p.y < 5) on[i] = float((p.y < 4 ? top >> (p.y * 8 + p.x) : side >> (20 + p.x)) & 1u);
    }
    return mix(mix(on.x, on.y, f.x), mix(on.z, on.w, f.x), f.y);
}
// A lantern shines through its four windows, the frame between them and the lid stay dark. v = away from its flame
float lanternShape(vec3 v) {
    vec2 a = abs(v.xz);
    float side = max(max(a.x, a.y), 1e-3), across = min(a.x, a.y) / side, rise = v.y / side;
    return 0.17 + 1.20 * smoothstep(0.84, 0.60, across) * smoothstep(1.00, 0.66, rise) * smoothstep(-1.25, -0.85, rise);
}
// The middle of a lamp in the ground is below the ground, so for what is above it the light comes from over it
float lightLift(uint l, ivec3 cell, vec3 p, vec3 n) {
    float above = p.y - float(cell.y);
    if (above < 0.55 || (l >> 27) != 0u || isLantern(l) || lightLevel(l) <= ORE_LEVEL || cell == ivec3(floor(p - n * 0.5))) return 0.0;
    return (n.y > 0.5 ? 1.0 : 0.65) * smoothstep(0.55, 0.98, above);
}
float lightWeight(uint l, vec3 p, vec3 n, out ivec3 cell) {
    cell = ivec3(l & 255u, (l >> 8) & 127u, (l >> 15) & 255u);
    bool moves = (l & MOVES) != 0u;
    float level = lightLevel(l) / 15.0;
    uint word = moves ? lampWord(cell) : 0u;
    vec3 d = lightPlace(cell, word) - p;
    bool stove = isStove(l, word);
    if (stove) d += stovePlace(word);
    if (isLantern(l)) d.y -= 0.25;
    float lift = lightLift(l, cell, p, n);
    d.y += lift;
    float d2 = dot(d, d);
    float reach = lightReach(l), window = max(1.0 - d2 / (reach * reach), 0.0);
    if (word >= BURNING && (word & AFLAME) == 0u) window *= mix(0.03, 0.80, eyeShape(cell, -d)) * sqrt(EYE_LIGHT); // and a little light beside it
    if (isLantern(l)) window *= sqrt(lanternShape(-d)); // it counts twice below
    if (stove) window *= sqrt(stoveShape(word, -d));
    if (lift > 0.0) window *= mix(1.0, n.y > 0.5 ? hasSkylight ? 0.65 : 0.45 : 0.8, min(lift * 1.55, 1.0)); // only its top shines there, and the Nether is red enough
    if (isLavaLight(l)) window *= sqrt((hasSkylight ? 0.35 : 0.2) * lavaShare(vec3(cell) + 0.5)); // there is mostly a lot of it
    return max(dot(n, d) / sqrt(d2 + 1e-4), moves && !stove && d2 < 1.2 ? 0.25 : 0.0) * level * level * window * window * LIGHT_STRENGTH / (d2 + 0.6) * flicker(l);
}

int gridBase(vec3 p) {
    ivec3 g = ivec3(floor(p)) >> 4;
    if (any(lessThan(g, ivec3(0))) || any(greaterThanEqual(g, GRID))) return -1;
    return (g.x + GRID.x * (g.y + GRID.y * g.z)) * GRID_STRIDE;
}

// To somewhere in the flame of a lamp
vec3 towardsLamp(ivec3 chosen, uint picked, uint word, vec3 p, vec3 n) {
    bool burning = word >= BURNING;
    vec3 off = (vec3(rand(), rand(), rand()) - 0.5) * (!burning ? 0.2 : (word & AFLAME) != 0u ? 0.4 : 0.1), d = lightPlace(chosen, word) + off - p; // the size of a flame: a bigger light has softer shadows
    if (isStove(picked, word)) d += stovePlace(word);
    if (isLantern(picked)) d.y -= 0.25;
    float lift = lightLift(picked, chosen, p, n);
    if (((word >> 28) & 1u) != 0u) { // its top is only drawn when no block is on it
        d.y += lift;
        if (isLavaLight(picked)) d.xz += (vec2(lampAim(chosen) & 255u, (lampAim(chosen) >> 8) & 255u) - 128.0) / 16.0 * min(lift * 2.0, 1.0); // see shadowcomp.csh
    }
    if ((picked >> 28) != 0u && !burning) d += flameSway(flamePhase(chosen + ivec3(floor(cameraPosition)))); // and the shadows move with it
    lampAt = d - off * 0.7;
    return d;
}

// A pool of lava is bigger than a body, only a single block of it can be covered. The portal in the End is a body itself
bool canHide(uint l, ivec3 cell, uint word) { return isLavaLight(l) ? (lampAim(cell) & 0xffffu) == 0x8080u : (word & 0xffffffu) != 0x9e99ffu; }
#ifdef RT_CORES
bool lampDark(vec3 p, vec3 way, float len, ivec3 cell, uint l, uint word) { return obstructed(p, way, len, cell, false) || (canHide(l, cell, word) && (bodyBefore(p, way, max(len - 0.9, 0.01)) || bodyBefore(p, normalize(lampAt), length(lampAt)))); }
#else
bool lampDark(vec3 p, vec3 way, float len, ivec3 cell, uint l, uint word) {
    bodiesHide = canHide(l, cell, word);
    bool dark = trace(p, way, len, cell, false).hit;
    bodiesHide = false;
    return dark;
}
bool splitBodies = false, bodyInWay = false; // sampleLights: leave bodies out and only tell that one is there, see bodyShade
// Light of the lamps around that only a body keeps away. Always the same few lamps, so it hardly has noise
vec3 bodyShade(vec3 p, vec3 n) {
    int base = gridBase(p);
    if (base < 0) return vec3(0.0);
    uint count = min(grid[base] & 255u, 64u), picked[3] = uint[3](0u, 0u, 0u);
    vec3 most = vec3(0.0), sum = vec3(0.0); // shortcut: the three strongest lamps, a shadow from a fourth one is too faint to miss
    ivec3 cells[3];
    for (uint i = 0u; i < count; i++) {
        ivec3 cell;
        uint l = grid[base + 1 + int(i)];
        float w = lightWeight(l, p, n, cell);
        int at = w > most.x ? 0 : w > most.y ? 1 : w > most.z ? 2 : 3;
        for (int k = 2; k > at; k--) { most[k] = most[k - 1]; picked[k] = picked[k - 1]; cells[k] = cells[k - 1]; }
        if (at < 3) { most[at] = w; picked[at] = l; cells[at] = cell; }
    }
    for (int k = 0; k < 3; k++) {
        if (most[k] <= most.x * 0.05) break;
        uint word = lampWord(cells[k]);
        if (word >= BURNING) continue;
        vec3 d = towardsLamp(cells[k], picked[k], word, p, n);
        float len = length(d);
        passBodies = true;
        metBody = false;
        bool dark = lampDark(p, d / len, len, cells[k], picked[k], word);
        passBodies = false;
        if (metBody && !dark) sum += dyed(lampColor(word)) * most[k];
    }
    return sum * float(grid[base] >> 8) / 256.0;
}
#endif

// Resampled importance sampling over nearby light blocks, then one shadow ray to the winner
vec3 sampleLights(vec3 p, vec3 n, uint most) {
    int base = gridBase(p);
    if (base < 0) return vec3(0.0);
    uint count = grid[base] & 255u;
    if (count == 0u) return vec3(0.0);
    uint tries = min(count, most);
    float sum = 0.0;
    ivec3 chosen = ivec3(-1);
    uint picked = 0u;
    for (uint i = 0u; i < tries; i++) {
        uint k = count <= most ? i : min(uint((float(i) + rand()) * float(count) / float(tries)), count - 1u);
        ivec3 cell;
        uint l = grid[base + 1 + int(k)];
        float w = lightWeight(l, p, n, cell);
        sum += w;
        if (w > 0.0 && rand() * sum <= w) {
            chosen = cell;
            picked = l;
        }
    }
    if (chosen.x < 0) return vec3(0.0);
    uint word = lampWord(chosen);
    bool burning = word >= BURNING;
    vec3 d = towardsLamp(chosen, picked, word, p, n);
    float len = length(d);
#ifndef RT_CORES
    bodiesUntil = burning ? len - ((word & AFLAME) != 0u ? 1.0 : EYES_OUT) : 1e9;
    passBodies = splitBodies && !burning;
    metBody = false;
    bool dark = lampDark(p, d / len, len, burning ? ivec3(-1) : chosen, picked, word);
    bodiesUntil = 1e9;
    passBodies = false;
    if (dark) return vec3(0.0);
    bodyInWay = bodyInWay || metBody;
#else
    if (burning ? blockedToBody(p, d / len, len, (word & AFLAME) != 0u ? 1.0 : EYES_OUT) : lampDark(p, d / len, len, chosen, picked, word)) return vec3(0.0);
#endif
    return dyed(lampColor(word)) * sum * float(count) / float(tries) * float(grid[base] >> 8) / 256.0;
}

vec3 emittedLight(uint v) {
    float level = float((v >> 24) & 15u) / 15.0;
    return lampColor(v) * level * level * LIGHT_STRENGTH;
}
bool isLava(uint v) { return ((v >> 29) & 1u) != 0u; }
// Which part of a block that glows is its fire. c = the pixel of it that a mirror shows
float shineOf(Hit h, vec3 c) {
    vec3 lamp = voxelColor(h.data);
    uint level = (h.data >> 24) & 15u;
    if (h.texel.x < 0 || level < 13u || isLava(h.data) || lamp.b > 0.12 * lamp.r) return 1.0;
    return level == 13u && dot(h.normal, stoveWay(h.data)) < 0.5 ? 0.0 : fireShare(c);
}
vec3 glowSeen(Hit h, vec3 c) {
    if (((h.data >> 24) & 15u) == 0u) return vec3(0.0);
    uint word = h.data;
#ifdef RT_CORES
    if (h.texel.x >= 0 && (word >> 30) == 1u) { // there the blocks are only written down when they change, the list of lamps knows how high the fire is now
        uint now = lampWord(ivec3(floor(h.pos - h.normal * 0.01)));
        if ((now >> 30) == 1u) word = now;
    }
#endif
    return emittedLight(word) * shineOf(h, c);
}

// A ray that hit nothing: did it get out into the open, or only to where the known world ends inside of a cave? skyVis = what the game's skylight says where it started
// shortcut: below this height nothing is asked and only skyVis counts, worlds that lie deeper keep the hard line
const float ROCK = 50.0;
#ifndef RT_CORES
#include "/lib/land.glsl"
#endif
float skyPast(float skyVis, vec3 o, vec3 d, float reach) {
    if (!hasSkylight || skyVis >= 1.0) return skyVis;
    vec3 on = mix(d, vec3(1e-6), lessThan(abs(d), vec3(1e-6))), leave = (vec3(greaterThan(on, vec3(0.0))) * vec3(VOL) - o) / on, end = o + d * min(reach, max(min(leave.x, min(leave.y, leave.z)) - 0.5, 0.0));
    if (fromVoxel(end).y + cameraPosition.y < ROCK) return skyVis;
#ifdef RT_CORES
    vec3 dye = tint;
    bool roof = trace(end, vec3(0.0, 1.0, 0.0), 1e9, ivec3(-1), true).hit;
    tint = dye;
#else
    vec3 at = fromVoxel(end) + cameraPosition;
    bool roof = at.y < float(landHeight(landAt(ivec2(floor(at.xz)))));
#endif
    return roof ? skyVis : 1.0;
}

// One ray towards the sun from what a pixel shows. tint = what glass on the way does to it
float sunRay(vec3 pos, vec3 n, float skylight, bool leaf, bool hand) {
    bool behind = dot(n, lightDir()) <= 0.0;
    if (!hasSkylight || (behind && !leaf)) return 0.0;
    vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS), a = abs(pos) / vec3(VOL / 2);
    // Past the traced volume skylight is the only hint left
    if (max(a.x, max(a.y, a.z)) > 0.97) return smoothstep(0.85, 0.95, skylight);
#if defined RASTER && !defined KEEP_RAYS
    if (!behind) pos += n * sunTexel(pos) * 1.5; // or the ground would throw shadows on itself
#endif
    if (obstructed(toVoxel(pos * 0.9995) + (behind ? l * 1.1 : n * (0.01 + length(pos) * 0.0005)), l, 1e9, ivec3(-1), hand)) return 0.0;
    if (skylight <= 0.01 && skyPast(0.0, toVoxel(pos), l, 1e9) <= 0.0) return 0.0; // a chunk that is not loaded yet must not let it into a cave
    return min(tint.r, min(tint.g, tint.b)); // only one number per pixel is kept for the sun
}
vec3 sampleSun(vec3 p, vec3 n, float skyVis) {
    vec3 radiance = lightRadiance();
    vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS);
    float ndl = dot(n, l);
    if (ndl <= 0.0 || radiance.x <= 0.0) return vec3(0.0);
    if (obstructed(p, l, 1e9, ivec3(-1), false)) return vec3(0.0);
    return dyed(radiance) * ndl * skyPast(skyVis, p, l, 1e9);
}
