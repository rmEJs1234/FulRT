// trace() answered by the RT cores (Vulkan only), the same as the walk through the volume in trace.glsl
layout(binding = 20) uniform accelerationStructureEXT world;
layout(std430, binding = 1) readonly buffer LightGrid { uint grid[]; };
layout(std430, binding = 9) readonly buffer Sides { uint lamps[65536]; uint sides[]; };
layout(std430, binding = 14) readonly buffer Atlas { uint atlas[]; };

uint texelAt(ivec2 t) { t = clamp(t, ivec2(0), frame.atlasSize - 1); return atlas[t.y * frame.atlasSize.x + t.x]; }
vec3 atlasColor(ivec2 t) { return unpackUnorm4x8(texelAt(t)).rgb; }
int lamp(ivec3 cell) {
    uint key = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | (1u << 31), at = hash(key);
    for (uint k = 0u; k < 64u; k++) {
        int slot = int((at + k) & 16383u) * 4;
        if (lamps[slot] == key) return slot;
        if (lamps[slot] == 0u) break;
    }
    return -1;
}
uint lampWord(ivec3 cell) { int l = lamp(cell); return l < 0 ? 0u : lamps[l + 1]; }
uint lampAim(ivec3 cell) { int l = lamp(cell); return l < 0 ? 0u : lamps[l + 2]; }
uint lampSlide(ivec3 cell) { int l = lamp(cell); return l < 0 ? 0u : lamps[l + 3]; }

const uint LOOSE = 0x800000u; // instances of plants, fences and mobs, the others are sections of blocks
ivec2 looseTexel(int t, vec2 b) {
    vec2 uv = unpackUnorm2x16(tris[t + 6]) * (1.0 - b.x - b.y) + unpackUnorm2x16(tris[t + 7]) * b.x + unpackUnorm2x16(tris[t + 8]) * b.y;
    return ivec2(uv * vec2(frame.atlasSize));
}
ivec2 sideTexel(int s, vec3 p) {
    uint tile = sides[s + 1], dir = sides[s + 2] & 7u;
    int axis = int(dir >> 1);
    vec3 l = clamp(p - floor(p - mix(vec3(0.0), vec3(float(dir & 1u) - 0.5), equal(ivec3(axis), ivec3(0, 1, 2)))), 0.0, 0.9999);
    vec2 st = axis == 0 ? vec2(l.z, 0.9999 - l.y) : axis == 1 ? l.xz : vec2(l.x, 0.9999 - l.y);
    int px = 1 << int((tile >> 26) & 15u);
    return ivec2(tile & 8191u, (tile >> 13) & 8191u) * 2 - px / 2 + ivec2(st * float(px));
}

rayQueryEXT q;
bool seeWater = false; // only mirrors do
uint shine = 0u;       // of the block that was hit: its block.properties number - 29, 0 = dull
Hit ask(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities, uint flags) {
    Hit h = Hit(false, o, vec3(0.0), 0u, ivec2(-1));
    tint = vec3(1.0);
    shine = 0u;
    if (any(lessThan(o, vec3(0.0))) || any(greaterThanEqual(o, vec3(VOL)))) return h;
    if (stopCell.x >= 0) { // up to where it enters the block of the lamp
        if (ivec3(floor(o)) == stopCell) return h;
        vec3 inv = 1.0 / mix(d, vec3(1e-9), equal(d, vec3(0.0))), a = (vec3(stopCell) - o) * inv, b = (vec3(stopCell) + 1.0 - o) * inv, near = min(a, b);
        float enter = max(near.x, max(near.y, near.z));
        tMax = min(tMax, enter - 0.0005);
        if (tMax <= 1e-4) return h;
    }
    int panes = 0;
    float paneAt[6];
    vec3 paneColor[6];
    rayQueryInitializeEXT(q, world, gl_RayFlagsCullBackFacingTrianglesEXT | flags, skipEntities ? 1u : 3u, o, 1e-4, d, tMax);
    while (rayQueryProceedEXT(q)) { // only what has holes or is glass comes by here
        uint index = rayQueryGetIntersectionInstanceCustomIndexEXT(q, false);
        int k = rayQueryGetIntersectionPrimitiveIndexEXT(q, false);
        float t = rayQueryGetIntersectionTEXT(q, false);
        uint word;
        ivec2 texel;
        if (index == LOOSE) {
            word = tris[k * 10 + 9];
            if ((word >> 31) != 0u) { // convert.comp puts what has holes of a mob next to the plants
                if (!skipEntities && skinPixel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, false)) != 0u) rayQueryConfirmIntersectionEXT(q);
                continue;
            }
            texel = looseTexel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, false));
        } else {
            int s = (int(index + rayQueryGetIntersectionInstanceShaderBindingTableRecordOffsetEXT(q, false)) + (k >> 1)) * 3;
            word = sides[s];
            if (word == WATER_WORD) {
                if (seeWater) rayQueryConfirmIntersectionEXT(q);
                continue;
            }
            texel = (word & GLASS) == GLASS ? ivec2(0) : sideTexel(s, o + d * t);
        }
        if ((word & GLASS) == GLASS) {
            if (panes < 6) { // a pane has two sides that a ray meets, of a whole block it only meets the one it comes in through
                paneAt[panes] = t;
                paneColor[panes++] = index == LOOSE ? sqrt(voxelColor(word)) : voxelColor(word);
            }
        } else if ((texelAt(texel) >> 24) >= 26u) rayQueryConfirmIntersectionEXT(q);
    }
    float t = 1e30;
    if (rayQueryGetIntersectionTypeEXT(q, true) != gl_RayQueryCommittedIntersectionNoneEXT) {
        t = rayQueryGetIntersectionTEXT(q, true);
        uint index = rayQueryGetIntersectionInstanceCustomIndexEXT(q, true);
        int k = rayQueryGetIntersectionPrimitiveIndexEXT(q, true);
        h.hit = true;
        if (index == LOOSE) {
            h.data = tris[k * 10 + 9];
            if ((h.data >> 31) != 0u) h.data = skinned(h.data, skinPixel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, true)));
            else h.texel = looseTexel(k * 10, rayQueryGetIntersectionBarycentricsEXT(q, true));
            vec2 h0 = unpackHalf2x16(tris[k * 10 + 3]), h1 = unpackHalf2x16(tris[k * 10 + 4]), h2 = unpackHalf2x16(tris[k * 10 + 5]);
            h.normal = normalize(cross(vec3(h0, h1.x), vec3(h1.y, h2)));
            if (dot(h.normal, d) > 0.0) h.normal = -h.normal;
        } else {
            uint holey = uint(rayQueryGetIntersectionGeometryIndexEXT(q, true));
            int s = (int(index + holey * rayQueryGetIntersectionInstanceShaderBindingTableRecordOffsetEXT(q, true)) + (k >> 1)) * 3;
            h.data = sides[s];
            h.texel = sideTexel(s, o + d * t);
            h.normal[(sides[s + 2] & 7u) >> 1] = (sides[s + 2] & 1u) != 0u ? 1.0 : -1.0;
            shine = sides[s + 2] >> 3;
        }
        h.pos = o + d * t + h.normal * 0.002;
    }
    for (int i = 0; i < panes; i++) if (paneAt[i] < t) tint *= paneColor[i];
    return h;
}
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) { return ask(o, d, tMax, stopCell, skipEntities, 0u); }
bool obstructed(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) { return ask(o, d, tMax, stopCell, skipEntities, gl_RayFlagsTerminateOnFirstHitEXT).hit; }
bool bodyBefore(vec3 o, vec3 d, float len) { // solid parts of bodies only
    rayQueryInitializeEXT(q, world, gl_RayFlagsCullBackFacingTrianglesEXT | gl_RayFlagsTerminateOnFirstHitEXT | gl_RayFlagsOpaqueEXT, 2u, o, 1e-4, d, len);
    while (rayQueryProceedEXT(q)) {}
    return rayQueryGetIntersectionTypeEXT(q, true) != gl_RayQueryCommittedIntersectionNoneEXT;
}
