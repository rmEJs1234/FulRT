#version 430 compatibility
// Turns the shadow pass into a scene builder: full block faces go into the voxel volume, every other
// triangle (plants, stairs, fences, mobs, players) into per-voxel triangle lists.
#include "/lib/common.glsl"
layout(triangles) in;
#ifdef RASTER // draws the shadow map as well
#include "/lib/sunmap.glsl"
layout(triangle_strip, max_vertices = 3) out;
out vec2 at;
flat out vec4 dye; // a = 0: coloured glass, else what to multiply the texture with
#else
layout(points, max_vertices = 1) out; // never emits any
#endif
layout(r32ui) uniform uimage3D voxelImg;
layout(r32ui) uniform uimage3D faceImg;
layout(r32ui) uniform uimage3D headImg;
layout(r32ui) uniform uimage3D uvSideImg;
layout(r32ui) uniform uimage3D uvTopImg;
layout(r32ui) uniform uimage3D brickImg;
layout(rgba32f) writeonly uniform image3D lutImg;
layout(r32ui) uniform uimage3D maskImg;
layout(std430, binding = 0) buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
layout(std430, binding = 2) writeonly buffer Triangles { uint tris[]; };
layout(std430, binding = 3) buffer Nodes { uint nodes[]; };
#include "/lib/land.glsl"
#include "/lib/stare.glsl"
uniform sampler2D gtexture;
uniform int renderStage;
uniform int entityId, blockEntityId;
in vec3 place[];
flat in uvec3 marks[];
flat in uvec4 details[];
vec2 vUv[3], vMidUv[1];
vec4 vColor[1], vMidBlock[3];
vec3 vPos[3], vRest[3]; // rest = before the wind
int vId[1];

bool inVolume(ivec3 c) { return all(greaterThanEqual(c, ivec3(0))) && all(lessThan(c, VOL)); }

// Tells the rays that this block has something in it
void mark(ivec3 c) {
    imageAtomicOr(maskImg, c >> ivec3(2, 1, 2), 1u << ((c.x & 3) | ((c.z & 3) << 2) | ((c.y & 1) << 4)));
    imageStore(brickImg, c >> 3, uvec4(1u));
}

uint skin[3];
void addTriangle(uint word) {
    vec3 a = toVoxel(vPos[0]), b = toVoxel(vPos[1]), c = toVoxel(vPos[2]);
    vec3 lo = min(a, min(b, c)), hi = max(a, max(b, c));
    if ((word >> 31) == 0u) { vec3 inwards = normalize(cross(b - a, c - a)) * 0.002; lo -= inwards; hi -= inwards; }
    vec3 mid = (lo + hi) * 0.5;
    ivec3 from = max(ivec3(floor(min(lo + 0.001, mid))), ivec3(0));
    ivec3 to = min(ivec3(floor(max(hi - 0.001, mid))), VOL - 1);
    if (any(greaterThan(from, to))) return;
    to = min(to, from + 5);
    uint slot = (word >> 31) != 0u ? atomicAdd(lights[4091], 1u) : MOB_TRIS;
    if (slot >= MOB_TRIS) slot = atomicAdd(triCount, 1u);
    if (slot >= MAX_TRIS) return;
    int t = int(slot) * 10;
    vec3 e1 = b - a, e2 = c - a;
    tris[t] = floatBitsToUint(a.x);
    tris[t + 1] = floatBitsToUint(a.y);
    tris[t + 2] = floatBitsToUint(a.z);
    tris[t + 3] = packHalf2x16(e1.xy);
    tris[t + 4] = packHalf2x16(vec2(e1.z, e2.x));
    tris[t + 5] = packHalf2x16(e2.yz);
    bool mob = (word >> 31) != 0u;
    for (int i = 0; i < 3; i++) tris[t + 6 + i] = mob ? (i == 0 && skin[0] == 0u ? uint(t + 9) : skin[i]) : // no room left: one pixel, its mean colour
         packUnorm2x16(vUv[i]);
    tris[t + 9] = word;
    for (int z = from.z; z <= to.z; z++) {
        for (int y = from.y; y <= to.y; y++) {
            for (int x = from.x; x <= to.x; x++) {
                uint node = atomicAdd(nodeCount, 1u);
                if (node >= MAX_NODES) return;
                nodes[node * 2u] = slot;
                nodes[node * 2u + 1u] = imageAtomicExchange(headImg, ivec3(x, y, z), node + 1u);
                if ((imageAtomicOr(faceImg, ivec3(x, y, z), HAS_TRIS) & ~WATER_TOP) == 0u) mark(ivec3(x, y, z)); // the first one here says so
            }
        }
    }
}

// Air above this place is hot, see heatHaze in final.fsh
void addHeat(vec3 v) {
    ivec3 c = (ivec3(floor(v)) - VOL / 2 + 32 + (ivec3(floor(cameraPosition)) & 1)) >> 1;
    if (all(greaterThanEqual(c, ivec3(0))) && all(lessThan(c, ivec3(32)))) {
        imageStore(lutImg, c + ivec3(0, 0, 32), vec4(1.0)); // behind the colour table
        imageStore(brickImg, ivec3(1, 16, 0), uvec4(1u));
    }
}

// A light that a body carries
void addCarried(vec3 at, uint word, uint level, uint flame) {
    ivec3 cell = ivec3(floor(at));
    if (!inVolume(cell)) return;
    uint prev = imageAtomicMax(voxelImg, cell, BURNING | (level << 24) | word);
    imageStore(brickImg, cell >> 3, uvec4(1u));
    if (((prev >> 30) & 1u) == 0u) {
        uint slot = atomicAdd(lightCount, 1u);
        if (slot < MAX_LIGHTS) lights[slot] = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | (level << 23) | MOVES | (flame << 28);
    }
}

uint eyeTone(vec3 c) {
    uvec3 q = uvec3(c / max(max(c.r, max(c.g, c.b)), 1e-4) * 7.0 + 0.5);
    return (q.r << 6) | (q.g << 3) | q.b;
}

// Eyes are a layer of their own over the body, a texture with next to nothing in it. The side of the head with most of them becomes a light.
// inSkin: a creaking, whose skin has them as well. There they are what is orange
void glow(bool inSkin) {
    vec2 lo = min(vUv[0], min(vUv[1], vUv[2])), hi = max(vUv[0], max(vUv[1], vUv[2]));
    ivec2 n = clamp(ivec2(round((hi - lo) * vec2(textureSize(gtexture, 0)))), ivec2(1), ivec2(8, 12)), rows = ivec2(99, -1);
    vec4 dye[2] = vec4[2](vec4(0.0), vec4(0.0)); // of the left and the right eye: colour and number of its pixels
    vec2 mid[2] = vec2[2](vec2(0.0), vec2(0.0)), ends[2] = vec2[2](vec2(9.0, -9.0), vec2(9.0, -9.0));
    uint shines[12];
    for (int y = 0; y < n.y; y++) {
        shines[y] = 0u;
        for (int x = 0; x < n.x; x++) {
            vec2 st = (vec2(x, y) + 0.5) / vec2(n);
            vec4 s = textureLod(gtexture, mix(lo, hi, st), 0.0);
            if (s.a <= 0.5 || (inSkin && !isEmber(s.rgb))) continue;
            int side = x * 2 / n.x;
            dye[side] += vec4(s.rgb, 1.0);
            mid[side] += st;
            ends[side] = vec2(min(ends[side].x, st.x - 0.5 / float(n.x)), max(ends[side].y, st.x + 0.5 / float(n.x)));
            shines[y] |= 1u << x;
            rows = ivec2(min(rows.x, y), max(rows.y, y));
        }
    }
    vec4 sum = dye[0] + dye[1];
    if (sum.a < 2.5) return;
    vec3 a = vRest[1] - vRest[0], b = vRest[2] - vRest[0];
    vec2 ua = vUv[1] - vUv[0], ub = vUv[2] - vUv[0];
    float det = ua.x * ub.y - ua.y * ub.x;
    if (abs(det) < 1e-9) return;
    vec3 across = (a * ub.y - b * ua.y) / det * (hi.x - lo.x), down = (b * ua.x - a * ub.x) / det * (hi.y - lo.y); // sides of the picture in the world
    vec2 first = (vUv[0] - lo) / (hi - lo);
    vec3 corner = vRest[0] - across * first.x - down * first.y, way = normalize(normalize(cross(a, b)) - vec3(0.0, entityId == 55 ? 0.65 : 0.16, 0.0)); // a little down, or the beam would hardly touch the ground
    vec2 middle = (mid[0] + mid[1]) / sum.a;
    vec3 at = toVoxel(corner + across * middle.x + down * middle.y + way * 0.08); // just in front of the face, or it would be in its way
    uvec3 place = uvec3(fract(at) * 31.0 + 0.5);
    addCarried(at, (place.x << 19) | (place.y << 14) | (place.z << 9) | eyeTone(sum.rgb), 14u, 0u); // both eyes are one light for what is around
    if (inVolume(ivec3(floor(at)))) {
        int high = min(rows.y - rows.x + 1, 5);
        bool turned = dot(across, vec3(way.z, 0.0, -way.x)) < 0.0;
        uint slide[5] = uint[5](0u, 0u, 0u, 0u, 0u);
        for (int y = rows.x; y <= rows.y; y++) for (int x = 0; x < n.x; x++)
            if ((shines[y] >> x & 1u) != 0u) slide[(y - rows.x) * high / (rows.y - rows.x + 1)] |= 1u << ((turned ? n.x - 1 - x : x) + (8 - n.x) / 2);
        imageAtomicMax(uvSideImg, ivec3(floor(at)), packAim(way) | (slide[4] << 20) | (uint(high) << 28));
        imageAtomicMax(uvTopImg, ivec3(floor(at)), slide[0] | (slide[1] << 8) | (slide[2] << 16) | (slide[3] << 24));
    }
    if ((gl_PrimitiveIDIn & 1) == 1 || dot(corner, corner) > 64.0 * 64.0) return; // once for both triangles
    for (int i = 0; i < 2; i++) {
        if (dye[i].a < 0.5) continue;
        uint slot = atomicAdd(stareCount, 1u);
        if (slot < MAX_STARES) stares[slot] = Stare(vec4(corner + across * mid[i].x / dye[i].a + down * mid[i].y / dye[i].a, BEAM), vec4(way, packStare(eyeTone(dye[i].rgb), length(across) * (ends[i].y - ends[i].x) * 0.5)));
    }
}
bool addEyes(bool inSkin) {
    int filled = 0;
    for (int i = 0; i < 64; i++) if (textureLod(gtexture, (vec2(i & 7, i >> 3) + 0.5) / 8.0, 0.0).a > 0.5) filled++;
    if ((filled > 6) != inSkin) return false; // the body itself, the emptiest one has 13
    glow(inSkin);
    return !inSkin;
}

// The heart of a warden is a picture of its own over the chest, the only one with just a few pixels there. The game fades it with every beat
bool addHeart() {
    vec2 size = vec2(textureSize(gtexture, 0)), lo = min(vUv[0], min(vUv[1], vUv[2])), hi = max(vUv[0], max(vUv[1], vUv[2]));
    if (distance(lo * 128.0, vec2(11.0)) > 1.0 || distance(hi * 128.0, vec2(29.0, 32.0)) > 1.0) return false;
    int filled = 0;
    ivec2 low = ivec2(99), high = ivec2(-1);
    uint rows[21];
    for (int y = 0; y < 21; y++) {
        rows[y] = 0u;
        for (int x = 0; x < 18; x++) if (textureLod(gtexture, lo + (hi - lo) * (vec2(x, y) + 0.5) / vec2(18.0, 21.0), 0.0).a > 0.5) {
            filled++;
            rows[y] |= 1u << x;
            low = min(low, ivec2(x, y));
            high = max(high, ivec2(x, y));
        }
    }
    if (filled == 0 || filled > 150) return false;
    if ((gl_PrimitiveIDIn & 1) == 1 || vColor[0].a < 0.02 || dot(vRest[0], vRest[0]) > 64.0 * 64.0) return true;
    uint slot = atomicAdd(heartCount, 1u);
    if (slot >= MAX_HEARTS) return true;
    vec3 a = vRest[1] - vRest[0], b = vRest[2] - vRest[0], way = normalize(cross(a, b));
    vec2 ua = vUv[1] - vUv[0], ub = vUv[2] - vUv[0], span = hi - lo;
    float det = ua.x * ub.y - ua.y * ub.x;
    vec3 across = (a * ub.y - b * ua.y) / det * span.x, down = (b * ua.x - a * ub.x) / det * span.y; // sides of the picture in the world
    vec2 middle = (vec2(low + high) * 0.5 + 0.5) / vec2(18.0, 21.0) - (vUv[0] - lo) / span;
    hearts[slot] = Stare(vec4(vRest[0] + across * middle.x + down * middle.y + way * 0.10, vColor[0].a), vec4(way, 0.0));
    ivec2 n = high - low + 1, size8 = min(n, ivec2(8, 12));
    bool turned = dot(across, vec3(way.z, 0.0, -way.x)) < 0.0;
    uvec4 bits = uvec4(0u, 0u, 0u, uint(size8.y));
    for (int y = 0; y < n.y; y++) for (int x = 0; x < n.x; x++) if ((rows[low.y + y] >> (low.x + x) & 1u) != 0u) {
        ivec2 p = ivec2(x, y) * size8 / n;
        p.x = (turned ? size8.x - 1 - p.x : p.x) + (8 - size8.x) / 2;
        bits[p.y >> 2] |= 1u << ((p.y & 3) * 8 + p.x);
    }
    veins[slot] = bits;
    return true;
}

uint packWord(vec3 c) {
    uvec3 q = uvec3(clamp(c, 0.0, 1.0) * 255.0 + 0.5);
    return (q.r << 16) | (q.g << 8) | q.b;
}

// The texture around a triangle, pixel by pixel, see skinPixel in lib/trace.glsl. Hats, sleeves and swords are mostly holes. False: nothing but holes
// shortcut: 32 pixels a side at most, finer textures lose some of theirs. A layer that light shines through (slime) counts as solid
bool bakeSkin(out vec3 mean) {
    vec2 lo = min(vUv[0], min(vUv[1], vUv[2])), size = max(max(vUv[0], max(vUv[1], vUv[2])) - lo, 1e-6);
    ivec2 n = clamp(ivec2(round(size * vec2(textureSize(gtexture, 0)))), ivec2(1), ivec2(32));
    uint all = uint(n.x * n.y), at = atomicAdd(lights[MAX_LIGHTS], all), holes = 0u;
    bool room = at + all <= SKIN_ROOM;
    vec4 sum = vec4(0.0);
    for (int y = 0; y < n.y; y++) for (int x = 0; x < n.x; x++) {
        vec4 s = textureLod(gtexture, lo + size * (vec2(x, y) + 0.5) / vec2(n), 0.0) * vColor[0];
        bool there = s.a > 0.25;
        if (there) sum += vec4(s.rgb, 1.0);
        else holes = 1u;
        if (room) tris[SKINS + at + uint(y * n.x + x)] = there ? (1u << 31) | packWord(s.rgb) : 0u;
    }
    mean = sum.rgb / max(sum.a, 1.0);
    vec2 a = (vUv[0] - lo) / size, b = (vUv[1] - lo) / size, c = (vUv[2] - lo) / size;
    skin = uint[3](SKINS + at, packUnorm4x8(vec4(a, b)), packUnorm4x8(vec4(c, 0.0, 0.0)) | (uint(n.x - 1) << 16) | (uint(n.y - 1) << 21) | (holes << 31));
    if (!room) { skin[0] = 0u; skin[2] = 0u; }
    return sum.a > 0.0;
}

void main() {
    for (int i = 0; i < 3; i++) {
        vUv[i] = unpackUnorm2x16(marks[i].x);
        uint m = details[i].x;
        vMidBlock[i] = vec4(vec3(ivec3(int(m << 24), int(m << 16), int(m << 8)) >> 24) / 64.0, float(m >> 24));
        vRest[i] = place[i];
        vPos[i] = place[i] + vec3(unpackHalf2x16(details[i].z), unpackHalf2x16(details[i].w).x);
    }
    vMidUv[0] = unpackUnorm2x16(marks[0].y);
    vColor[0] = unpackUnorm4x8(marks[0].z);
    vId[0] = int(details[0].y);
#ifdef RASTER
    if (hasSkylight && vId[0] != 1 && vId[0] != 2 && entityId != 50 && dot(vPos[0], vPos[0]) < 200.0 * 200.0) {
        for (int i = 0; i < 3; i++) {
            at = vUv[i];
            dye = vId[0] == 3 ? vec4(pow(glassDye(toLinear(textureLod(gtexture, vMidUv[0], 4.0).rgb)), vec3(1.0 / 2.2)), 0.0) : vColor[0];
            gl_Position = vec4(sunMapAt(vPos[i]) * 2.0 - 1.0, 1.0);
            EmitVertex();
        }
        EndPrimitive();
    }
#endif
    bool ground = renderStage == MC_RENDER_STAGE_TERRAIN_SOLID || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED;
    vec3 up = cross(vRest[1] - vRest[0], vRest[2] - vRest[0]);
    bool close = max(abs(vRest[0].x), abs(vRest[0].z)) < float(VOL.x / 2) && abs(vRest[0].y) < float(VOL.y / 2);
    if (ground && hasSkylight && up.y > 0.4 && up.y > 0.9 * length(up) && (vId[0] < 1 || vId[0] > 3) && (vId[0] <= 40 || isStoveId(vId[0]))) {
        ivec2 block = ivec2(floor((vRest[0].xz + vRest[1].xz + vRest[2].xz) / 3.0 + fract(cameraPosition.xz))) + ivec2(floor(cameraPosition.xz));
        if (landTurn(block) == (frameCounter & 15)) { // all of a column in the same frame, or its low parts would be newer than its high ones
            uint word = (landAge(block) << 12) | uint(clamp(ceil(max(vRest[0].y, max(vRest[1].y, vRest[2].y)) + cameraPosition.y - 0.02) + 2048.0, 1.0, 4095.0));
            atomicMax(nodes[landAt(block)], word);
            atomicMax(nodes[landChunkAt(block)], word);
        }
    }
    if (!close && max(abs(vRest[0].x), abs(vRest[0].z)) > float(VOL.x / 2 + 6)) return;
    if (abs(vPos[0].y) > float(VOL.y / 2 + 4)) return;
    if (vId[0] > 40 && vId[0] <= 44 && dot(vPos[0], vPos[0]) > 72.0 * 72.0) return; // grass that far away has no shadow worth the space
    bool terrain = renderStage == MC_RENDER_STAGE_TERRAIN_SOLID || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT
        || renderStage == MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED || renderStage == MC_RENDER_STAGE_TERRAIN_TRANSLUCENT;
    vec3 n = cross(vRest[1] - vRest[0], vRest[2] - vRest[0]);
    float area = length(n);
    if (area < 1e-7) return;
    n /= area;

    if (!terrain && entityId == 50) { // flames on a burning body: a stack of pictures, each narrower than the one below. The lowest becomes a light
        vec3 a = vRest[1] - vRest[0], b = vRest[2] - vRest[1], c = vRest[0] - vRest[2];
        float la = length(a), lb = length(b), lc = length(c), most = max(la, max(lb, lc)), least = min(la, min(lb, lc)), high = la + lb + lc - most - least;
        if (least < high * 0.68) return;
        vec3 at = toVoxel((most == la ? vRest[0] + vRest[1] : most == lb ? vRest[1] + vRest[2] : vRest[2] + vRest[0]) * 0.5 + vec3(0.0, high * 0.25, 0.0));
        addHeat(at);
        addCarried(at, AFLAME | packWord(fract(at)), 14u, flameNow(0.0));
        return;
    }
    if (!terrain && (entityId == 51 || entityId == 53 || entityId == 55) && addEyes(entityId == 53)) return; // that layer lies right on the skin, which shows the eyes as well
    if (!terrain && entityId == 54 && addHeart()) return;
    if (!terrain && blockEntityId == 60 && renderStage == MC_RENDER_STAGE_BLOCK_ENTITIES) { // shortcut: in a mirror it has no stars
        ivec3 cell = ivec3(floor(toVoxel((vRest[0] + vRest[1] + vRest[2]) / 3.0 - vec3(0.0, 0.05, 0.0))));
        uint word = packWord(vec3(0.62, 0.60, 1.00));
        skin = uint[3](0u, 0u, 0u);
        addTriangle((1u << 31) | (2u << 24) | word);
        if (!inVolume(cell)) return;
        uint prev = imageAtomicMax(voxelImg, cell, (1u << 30) | (6u << 24) | word);
        imageStore(brickImg, cell >> 3, uvec4(1u));
        if (((prev >> 30) & 1u) == 0u) {
            uint slot = atomicAdd(lightCount, 1u);
            if (slot < MAX_LIGHTS) lights[slot] = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | (6u << 23);
        }
        return;
    }
    if (!terrain && area < (textureSize(gtexture, 0) == ivec2(256) && dot(vRest[0], vRest[0]) < 20.0 * 20.0 ? 0.0025 : 0.0042)) return; // letters on signs are small as well and come from a picture of this size, nobody can read them from afar. // mods build skins out of thousands of single pixels, every ray close by would have to test them all. The body below them stays
    if (!terrain) {
#ifdef RASTER
        return; // no ray looks for them
#endif
        vec3 mean;
        if (!bakeSkin(mean)) return;
        addTriangle((1u << 31) | (entityId == 52 ? OWN : 0u) | packWord(mean));
        return;
    }

    int id = vId[0];
    if (id == 1 && n.y > 0.7) {
        ivec3 c = ivec3(floor(toVoxel((vRest[0] + vRest[1] + vRest[2]) / 3.0 - vec3(0.0, 0.05, 0.0))));
        if (inVolume(c)) {
            imageAtomicOr(faceImg, c, WATER_TOP);
            imageStore(brickImg, c >> 3, uvec4(1u)); // or begin1.csh would not clear it
            imageStore(brickImg, ivec3(2, 16, 0), uvec4(1u));
        }
    }
    if (id == 1 || id == 2) return;
    bool lava = id == 10;
    float level = lava ? 15.0 : vMidBlock[0].w;
    bool ore = (id == 24 || id == 25) && dot(vRest[0], vRest[0]) < 48.0 * 48.0; // further away their little light is out of sight and only fills the list
    if (ore) level = max(level, ORE_LEVEL);
    if (id == 12) level = ORE_LEVEL; // caves are full of it, with its own 7 it lights them up like lamps
    if (id == 37) level = 6.0;
    if (id == 29) level = 8.0; // the game gives magma hardly any light
    ivec3 cell = ivec3(floor(toVoxel(vRest[0] + vMidBlock[0].xyz)));

    if (id == 37) for (int i = 0; i < 9; i++) { // the columns of bricks that its picture can fall into
        ivec2 b = (cell.xz >> 3) + ivec2(i % 3, i / 3) - 1;
        if (all(greaterThanEqual(b, ivec2(0))) && all(lessThan(b, ivec2(32)))) imageAtomicOr(brickImg, ivec3(b.x, 17, b.y), 1u);
    }

    // A triangle whose corners are all block corners is half of a full block face
    vec3 corner = min(abs(vMidBlock[0].xyz), min(abs(vMidBlock[1].xyz), abs(vMidBlock[2].xyz)));
    vec3 an = abs(n);
    bool full = min(corner.x, min(corner.y, corner.z)) > 0.49 && max(an.x, max(an.y, an.z)) > 0.99;
    if (full && (gl_PrimitiveIDIn & 1) == 1) return; // the other half of the face says the same

    if (id == 3) { // stops no light, only dyes it
        vec3 c = toLinear(textureLod(gtexture, vMidUv[0], 4.0).rgb);
        uint word = GLASS | packWord(pow(glassDye(c), vec3(1.0 / 2.2)));
        if (!full) addTriangle(word);
        else if (inVolume(cell)) {
            imageAtomicMax(voxelImg, cell, word);
            if ((imageAtomicOr(faceImg, cell, TINTED) & ~WATER_TOP) == 0u) mark(cell);
        }
        return;
    }

    vec4 tex = vec4(0.0);
    for (int i = 0; i < 3 && (full || level > 0.5); i++) {
        vec4 s = textureLod(gtexture, mix(vMidUv[0], vUv[i], 0.5), 2.0);
        tex += vec4(s.rgb * s.a, s.a);
    }
    vec3 col = vColor[0].rgb;
    bool dark = false; // the obsidian under a beacon: any other part tells the colour better, see the atomic max below
    if (level > 0.5) {
        // Fire is drawn nearly white, so these have their colours here. All others tell it themselves
        vec3 fire = lava ? vec3(1.0, 0.45, 0.14) : id == 20 || id == 18 || id == 27 ? vec3(1.0, 0.60, 0.30) : id == 29 ? vec3(1.0, 0.46, 0.18) : id == 35 ? vec3(0.68, 0.22, 1.0) : id == 37 ? vec3(0.62, 0.22, 1.0)
            : id == 21 || id == 19 || id == 28 ? vec3(0.35, 0.85, 1.0) : id == 22 ? vec3(1.0, 0.18, 0.09) : id == 23 || id == 17 ? vec3(0.50, 1.0, 0.55) : vec3(0.0);
        if (isStoveId(id)) fire = vec3(1.0, 0.60, 0.30);
        if (isFire(id)) fire *= pow(vec3(blaze(cell + ivec3(floor(cameraPosition)))), vec3(0.45, 0.52, 0.60)); // a low fire is redder
        if (fire.b > 0.0) col = fire;
        else { // the average of its texture. Bright and colourful pixels count more than the frame around them, for ores only the mineral counts
            vec2 half_ = max(abs(vUv[0] - vMidUv[0]), max(abs(vUv[1] - vMidUv[0]), abs(vUv[2] - vMidUv[0])));
            vec3 sum = vec3(0.0);
            float best = 0.0;
            for (int i = 0; i < 64; i++) {
                vec4 s = textureLod(gtexture, vMidUv[0] + half_ * (vec2(i & 7, i >> 3) * 0.25 - 0.875), 0.0);
                s.rgb = toLinear(s.rgb * vColor[0].rgb);
                float most = max(s.r, max(s.g, s.b));
                if (s.a > 0.5) best = max(best, most);
                sum += s.rgb * (ore ? oreSpeck(id, s.rgb) : s.a < 0.5 ? 0.0 : most * most * 0.08 + most * (most - min(s.r, min(s.g, s.b))));
            }
            float most = max(sum.r, max(sum.g, sum.b));
            dark = !ore && best < 0.15;
            sum = most > 1e-5 ? sum / most : vec3(1.0);
            col = pow(ore ? sum : vivid(sum), vec3(1.0 / 2.2));
            if (dark) col.r = 0.0;
        }
    }
    bool listed = level > 0.5 && !lava, lantern = id >= 17 && id <= 19, stove = isStoveId(id), flame = lantern || stove || id == 20 || id == 21 || id == 23 || id == 27 || id == 28;
    if (level > 0.5 && (id == 27 || id == 28 || ((lava || id == 29) && n.y > 0.5))) addHeat(vec3(cell) + 0.5);
    uint word = (listed ? 1u << 30 : 0u) | (lava ? 1u << 29 : 0u) | (n.y > (lava ? 0.5 : 0.9) && !dark ? 1u << 28 : 0u)
        | (uint(level + 0.5) << 24) | packWord(col);
    if (stove) word = (word & ~0x303u) | uint(id & 3) | (uint(id - 64) >> 2 << 8);

    if (full) {
        if (!inVolume(cell)) return;
        int axis = an.x > 0.99 ? 0 : an.y > 0.99 ? 1 : 2;
        int face = axis * 2 + (n[axis] > 0.0 ? 1 : 0);
        bool opaque = tex.a > 2.92;
        if (listed && id != 37) for (int i = 0; i < 9; i++) { // the columns of bricks that its picture can fall into
            ivec2 b = (cell.xz >> 3) + ivec2(i % 3, i / 3) - 1;
            if (all(greaterThanEqual(b, ivec2(0))) && all(lessThan(b, ivec2(32)))) imageAtomicOr(brickImg, ivec3(b.x, 17, b.y), 2u);
        }
        if (id == 36) imageAtomicOr(brickImg, ivec3(cell.x >> 3, 17, cell.z >> 3), 4u); // a mirror, see mirroredSun
        if (id >= 30 && id <= 34 && id != 33) for (int i = 0; i < 9; i++) { // this column of bricks and those around it have something that throws sunlight back, see metalGlitter. Row 0 is taken by other notes
            ivec2 b = (cell.xz >> 3) + ivec2(i % 3, i / 3) - 1;
            if (b.x >= 0 && b.x < 32 && b.y > 0 && b.y < 32) imageStore(brickImg, ivec3(b.x, 16, b.y), uvec4(1u));
        }
        if ((imageAtomicOr(faceImg, cell, 1u << (opaque ? face : face + 8) | (id >= 30 && id <= 36 ? uint(id - 29) << 19 : 0u)) & ~WATER_TOP) == 0u) mark(cell);
        vec2 size = vec2(textureSize(gtexture, 0));
        vec2 ext = max(abs(vUv[0] - vMidUv[0]), max(abs(vUv[1] - vMidUv[0]), abs(vUv[2] - vMidUv[0]))) * size * 2.0;
        uvec2 m = uvec2(vMidUv[0] * size * 0.5 + 0.5);
        uint tile = (opaque ? 1u << 31 : 0u) | (uint(log2(max(max(ext.x, ext.y), 1.0)) + 0.5) << 26) | (min(m.y, 8191u) << 13) | min(m.x, 8191u);
        if (axis == 1) imageAtomicMax(uvTopImg, cell, tile | (n.y > 0.0 ? 1u << 30 : 0u)); // rather the top than the bottom
        else imageAtomicMax(uvSideImg, cell, tile | (stove && dot(n, stoveWay(word)) > 0.5 ? 1u << 30 : 0u));
    } else if (!(an.y < 0.01 && abs(an.x - an.z) < 0.01 && n.x < 0.0)) { // cross plants store both sides, one is enough
        addTriangle(word);
    }

    if (!inVolume(cell)) return;
    // Max keeps the result independent of draw order
    uint prev = imageAtomicMax(voxelImg, cell, word | (id == 40 ? 1u << 31 : 0u)); // leaves are marked, see isLeafBlock
    if (prev == 0u) imageStore(brickImg, cell >> 3, uvec4(1u)); // or begin1.csh would not clear it
    if (lava && lavaShare(vec3(cell) + 0.5) > 0.0 && (imageAtomicOr(faceImg, cell, 1u << 22) >> 22 & 1u) == 0u) {
        uint slot = atomicAdd(lightCount, 1u);
        if (slot < MAX_LIGHTS) lights[slot] = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | (2u << 23);
    }
    if (listed && ((prev >> 30) & 1u) == 0u) {
        uint slot = atomicAdd(lightCount, 1u);
        if (slot < MAX_LIGHTS) {
            lights[slot] = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | ((lantern ? id == 19 ? 1u : 0u : max(uint(level + 0.5), 3u)) << 23)
                | (stove ? MOVES : 0u) | (isFire(id) ? 1u << 28 : flame ? flameNow(flamePhase(cell + ivec3(floor(cameraPosition)))) << 28 : 0u);
        }
    }
}