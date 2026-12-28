#version 430 compatibility
// Combines albedo, traced light and direct sun
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
#include "/lib/sky.glsl"
#include "/lib/weather.glsl"
#include "/lib/room.glsl"
#include "/lib/water.glsl"
#include "/lib/portal.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex4;
uniform sampler2D colortex5;
uniform sampler2D colortex10;
in vec2 uv;
uniform int heldItemId, heldItemId2, heldBlockLightValue, heldBlockLightValue2;
uniform bool isRightHanded;
uniform vec3 playerLookVector;
uniform vec3 relativeEyePosition; // player to camera, not zero in third person
#ifdef VOXELRT_DLSS
// DLSS cleans up the raw rays itself: use them as they are and keep the albedo for it
uniform sampler2D colortex6;
/* RENDERTARGETS: 0,3 */
layout(location = 1) out vec4 outAlbedo;
#else
/* RENDERTARGETS: 0,5,13 */
layout(location = 1) out vec4 outAlbedo;
layout(location = 2) out vec4 outClouds; // what gathered so far, r < 0 = no sky here
uniform sampler2D colortex13;

// Each frame marches one pixel of every cell. That one counts for itself and its neighbours, the rest comes from where the cloud was before
vec4 gatherClouds(ivec2 px, vec4 smoothed) {
    ivec2 low = min(px / RT_STRIDE, textureSize(colortex10, 0) - 1), limit = ivec2(viewWidth, viewHeight) - 1;
    vec2 away = vec2(rayPixel(low) - px);
    float near = exp(-dot(away, away) * 0.35);
    vec4 now = mix(smoothed, texelFetch(colortex10, low, 0), near), sum = vec4(0.0);
    vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(previousCloud(rayDir(uv)), 1.0));
    if (clip.w <= 0.0) return now;
    vec2 q = (clip.xy / clip.w * 0.5 + 0.5) * vec2(viewWidth, viewHeight) - 0.5, f = fract(q);
    float total = 0.0;
    for (int i = 0; i < 4; i++) {
        ivec2 o = ivec2(i & 1, i >> 1), c = ivec2(floor(q)) + o;
        if (c != clamp(c, ivec2(0), limit)) continue;
        vec4 was = texelFetch(colortex13, c, 0);
        float w = (o.x == 1 ? f.x : 1.0 - f.x) * (o.y == 1 ? f.y : 1.0 - f.y);
        if (was.r >= 0.0 && was.r < 1e4 && was.r + was.a > 0.0) { sum += was * w; total += w; }
    }
    return total > 0.05 ? mix(sum / total, now, 0.01 + 0.24 * near) : now;
}
#endif
layout(location = 0) out vec4 outColor;

// Cleans the last noise out of soft shadow edges, leaves hard ones alone
float sunVisibility(ivec2 px, vec3 n) {
    vec4 c = texelFetch(colortex4, px, 0);
    float sum = c.w, total = 1.0;
    ivec2 limit = ivec2(viewWidth, viewHeight) - 1;
    for (int y = -2; y <= 2; y++) {
        for (int x = -2; x <= 2; x++) {
            vec4 s = texelFetch(colortex4, clamp(px + ivec2(x, y), ivec2(0), limit), 0);
            float dv = s.w - c.w;
            float w = exp(-dv * dv * 10.0 - float(x * x + y * y) * 0.2);
            if (abs(s.z - c.z) > 0.02 * c.z + 0.05 || dot(decodeNormal(s.xy), n) < 0.9) w = 0.0;
            sum += s.w * w;
            total += w;
        }
    }
    return sum / total;
}

// Where the light in the hand is, seen from the camera. In front of a wall the hand does not reach into it
vec3 handLight(bool left) {
    bool own = dot(relativeEyePosition, relativeEyePosition) < 0.25;
    vec3 eye = own ? vec3(0.0) : -relativeEyePosition;
    vec3 ahead = own ? -gbufferModelViewInverse[2].xyz : normalize(vec3(playerLookVector.x, 0.0, playerLookVector.z) + 1e-5);
    vec3 right = own ? gbufferModelViewInverse[0].xyz : vec3(-ahead.z, 0.0, ahead.x);
    vec3 d = ahead * 0.45 + right * (left ? -0.45 : 0.45) + (own ? gbufferModelViewInverse[1].xyz * -0.35 : vec3(0.0, -0.55, 0.0));
    float len = length(d);
    d /= len;
    Hit h = trace(toVoxel(eye), d, len + 0.1, ivec3(-1), true);
    return eye + d * (h.hit ? max(length(h.pos - toVoxel(eye)) - 0.1, 0.0) : len);
}
// Ambient occlusion: how much of the surroundings of a spot on a block is filled by blocks standing on the same face, 0 in the
// open, a half along a wall, three quarters in a corner. Bounced light alone hardly shows where blocks meet
float crowded(vec3 p, vec3 n) {
    const float R = 0.7;
    if (max(abs(n.x), max(abs(n.y), abs(n.z))) < 0.99) return 0.0;
    p += n * 0.1;
    ivec3 u = abs(n.x) > 0.5 ? ivec3(0, 1, 0) : ivec3(1, 0, 0), v = abs(n.z) > 0.5 ? ivec3(0, 1, 0) : ivec3(0, 0, 1);
    vec2 at = vec2(dot(fract(p), vec3(u)), dot(fract(p), vec3(v)));
    float sum = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        vec2 part = max(min(at + R, vec2(x, y) + 1.0) - max(at - R, vec2(x, y)), 0.0) / (2.0 * R);
        if ((x != 0 || y != 0) && (texelFetch(faceTex, ivec3(floor(p)) + u * x + v * y, 0).r & 63u) != 0u) sum += part.x * part.y;
    }
    return sum;
}
// Light that waves mirror runs together in long thin lines, a net with wide meshes. Averages about 1, p in world blocks
float mirroredNet(vec2 p) {
    float t = frameTimeCounter;
    p += (vec2(noise2(p * 0.7 + t * 0.30), noise2(p * 0.7 + 31.0 - t * 0.27)) - 0.5) * 1.5;
    vec2 a = 1.0 - abs(vec2(noise2(p * 0.95 + t * 0.33), noise2(p * 1.45 + 9.0 - t * 0.38)) * 2.0 - 1.0);
    return 0.25 + 1.6 * pow(a.x, 9.0) + 1.1 * pow(a.y, 9.0) + 1.5 * pow(a.x * a.y, 5.0);
}
// Sunlight that water throws back up: a net of light wandering over ceilings, bridges and walls beside it
vec3 waterGlitter(vec3 pos, vec3 n) {
    vec3 l = lightDir(), d = vec3(l.x, -l.y, l.z), sun = lightRadiance(); // the way back to the water, waves only show in the pattern
    float facing = dot(n, d);
    if (facing < 0.02 || l.y < 0.05 || sun.r <= 0.0 || texelFetch(brickTex, ivec3(2, 16, 0), 0).r == 0u) return vec3(0.0);
    const float LEVEL = 0.888, REACH = 40.0;
    vec3 o = toVoxel(pos) + n * (0.01 + length(pos) * 0.0005);
    float y = floor(o.y - LEVEL) + LEVEL;
    for (int i = 0; i < 32; i++, y -= 1.0) {
        float t = (o.y - y) / l.y;
        vec3 q = o + d * t;
        ivec3 cell = ivec3(floor(q));
        if (t > REACH || any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) break;
        uint faces = texelFetch(faceTex, cell, 0).r;
        if ((faces & 63u) != 0u) break; // inside a block
        if ((faces & WATER_TOP) == 0u) continue;
        if (trace(o, d, t, ivec3(-1), false).hit) break;
        vec3 dye = tint;
        if (trace(q + vec3(0.0, 0.02, 0.0), l, 1e9, ivec3(-1), false).hit) break;
        float net = mix(1.0, mirroredNet((fromVoxel(q) + cameraPosition).xz), smoothstep(0.0, 2.0, t) * mix(1.0, 0.4, smoothstep(8.0, REACH, t))); // waves need some way to focus the light, further on the lines run into each other
        // far more than real, a camera set for the sunny water would hardly show it
        return dyed(sun) * dye * net * facing * min(waterFresnel(l.y, false) * 12.0, 0.6) * smoothstep(REACH, REACH * 0.4, t) * cloudShadow(pos);
    }
    return vec3(0.0);
}
// Whether the first solid block that way is a polished one. Far cheaper than a ray, which has to test every blade of grass
bool polishedAhead(vec3 o, vec3 d, float reach) {
    ivec3 cell = ivec3(floor(o)), way = ivec3(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1, d.z < 0.0 ? -1 : 1);
    vec3 inv = 1.0 / max(abs(d), vec3(1e-5)), next = (vec3(cell + max(way, ivec3(0))) - o) * vec3(way) * inv;
    for (int i = 0; i < 16; i++) {
        int axis = next.x < next.y && next.x < next.z ? 0 : next.y < next.z ? 1 : 2;
        if (next[axis] > reach) return false;
        cell[axis] += way[axis];
        next[axis] += inv[axis];
        if (cell[axis] < 0 || cell[axis] >= VOL[axis]) return false;
        uint faces = texelFetch(faceTex, cell, 0).r;
        if ((faces & 63u) != 0u) return (faces & SHINY) != 0u;
    }
    return false;
}
// Sunlight that polished blocks throw back at what is beside them, in the colour and with the pattern of their face
// shortcut: only full blocks, and only their flat faces, a cauldron or an anvil throws none
vec3 metalGlitter(vec3 pos, vec3 n) {
    vec3 l = lightDir(), sum = vec3(0.0);
    if (sunDir().y < 0.05 || skyRain > 0.9 || length(pos) > 48.0) return sum;
    const float REACH = 7.0; // less than a brick, so only the columns next to a polished block have to look
    vec3 o = toVoxel(pos) + n * (0.01 + length(pos) * 0.0005);
    if (texelFetch(brickTex, ivec3(int(o.x) >> 3, 16, int(o.z) >> 3), 0).r == 0u) return sum;
    for (int axis = 0; axis < 3; axis++) { // the sun as each of the three kinds of faces shows it
        vec3 d = l;
        d[axis] = -d[axis];
        float facing = dot(n, d);
        if (facing < 0.02 || abs(l[axis]) < 0.05 || !polishedAhead(o, d, REACH)) continue;
        Hit h = trace(o, d, REACH, ivec3(-1), true);
        if (!h.hit || h.texel.x < 0 || abs(h.normal[axis]) < 0.9) continue;
        float shine = float[8](0.0, 1.0, 1.0, 0.6, 0.0, 0.5, 0.0, 1.0)[(texelFetch(faceTex, ivec3(floor(h.pos - h.normal * 0.01)), 0).r & SHINY) >> 19];
        float t = length(h.pos - o);
        if (shine <= 0.0) continue;
        vec3 c = hitAlbedo(h), dye = tint;
        if (trace(h.pos, l, 1e9, ivec3(-1), false).hit) continue;
        // a face is never quite flat, the further it throws the light the more that runs together in lines
        vec3 w = fromVoxel(h.pos) + cameraPosition;
        vec2 q = axis == 0 ? w.zy : axis == 1 ? w.xz : w.xy;
        q += (vec2(noise2(q * 2.3), noise2(q * 2.3 + 31.0)) - 0.5) * 0.55;
        vec2 lines = 1.0 - abs(vec2(noise2(q * vec2(5.0, 3.1)), noise2(q * vec2(3.7, 7.3) + 9.0)) * 2.0 - 1.0);
        lines *= lines * lines * lines;
        sum += dyed(lightRadiance()) * dye * c * shine * facing * mix(1.0, 0.25 + 1.9 * lines.x * lines.x + 1.6 * lines.y * lines.y + 1.5 * lines.x * lines.y, smoothstep(0.0, 0.7, t)) * smoothstep(REACH, REACH * 0.3, t);
    }
    return sum.r + sum.g + sum.b > 0.0 ? sum * 1.4 * cloudShadow(pos) * smoothstep(48.0, 40.0, length(pos)) : sum;
}
// A portal to the Nether throws its own picture at the walls across from it and at the ground in front, with the shadows of whoever stands in between
vec3 portalPicture(vec3 pos, vec3 n) {
    const float REACH = 8.0; // a brick, so only the columns next to one have to look
    vec3 o = toVoxel(pos) + n * (0.01 + length(pos) * 0.0005), sum = vec3(0.0);
    ivec3 start = ivec3(floor(o));
    if (length(pos) > 64.0 || any(lessThan(start, ivec3(0))) || any(greaterThanEqual(start, VOL)) || (texelFetch(brickTex, ivec3(start.x >> 3, 17, start.z >> 3), 0).r & 1u) == 0u) return sum;
    for (int k = 0; k < 4; k++) {
        vec3 ahead = vec3[4](vec3(1.0, 0.0, 0.0), vec3(-1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0), vec3(0.0, 0.0, -1.0))[k], d = normalize(ahead + vec3(0.0, n.y > 0.7 ? 0.6 : 0.0, 0.0)); // it falls on the ground at an angle, like light out of a door
        float facing = dot(n, d);
        if (facing < 0.05) continue;
        bool near = false;
        for (float t = 0.0; t < REACH && !near; t += 0.45) near = portalAt(ivec3(floor(o + d * t)), NETHER);
        if (!near) continue;
        Hit h = trace(o, d, REACH, ivec3(-1), false);
        if (!h.hit || !isPortal(h.data, NETHER) || abs(dot(h.normal, ahead)) < 0.9) continue;
        Opening hole = openingAt(fromVoxel(h.pos), h.normal, NETHER);
        if (n.y > 0.7 && trace(h.pos + h.normal * 0.05 - hole.across * hole.at.x - hole.along * hole.at.y, h.normal, REACH, ivec3(-1), true).hit) continue; // it stands on the wall across already
        float t = length(h.pos - o);
        vec2 rim = hole.size - abs(hole.at), soft = smoothstep(vec2(0.0), vec2(0.05 + 0.035 * t), rim); // the further away the softer its outline
        vec3 whirl = netherPortal(hole.at, hole.size, vec2(0.0)).rgb;
        sum += mix(whirl, vec3(0.55, 0.16, 1.00) * (0.35 + 0.65 * lum(whirl)), 0.40 + 0.045 * t) * soft.x * soft.y * facing * smoothstep(REACH, REACH * 0.4, t) / (1.0 + 0.10 * t);
    }
    return sum * 4.0;
}
// Every block that glows does the same more softly: its light is a little stronger across from its bright pixels and weaker across from the dark ones,
// less and less so further away. On average nothing changes, so it has no outline. Returns what to multiply the light here with
float glowAt(ivec3 cell, vec3 p, int axis) { // -1 = nothing that glows
    uint word = lampWord(cell);
    ivec2 texel = cubeTexel(cell, p, axis);
    if (((word >> 30) & 3u) != 1u || texel.x < 0) return -1.0;
    vec3 a = toLinear(atlasColor(texel));
    return float((word >> 24) & 15u) <= ORE_LEVEL ? oreSpeck(hasSkylight ? 24 : 25, a) : a.b > 2.0 * a.g ? smoothstep(0.08, 0.30, a.b) : glowOf(a);
}
float lampPicture(vec3 pos, vec3 n) {
    const int REACH = 6;
    vec3 o = toVoxel(pos) + n * (0.01 + length(pos) * 0.0005), an = abs(n);
    float sum = 0.0;
    ivec3 start = ivec3(floor(o));
    if (length(pos) > 56.0 || max(an.x, max(an.y, an.z)) < 0.9 || any(lessThan(start, ivec3(0))) || any(greaterThanEqual(start, VOL)) || (texelFetch(brickTex, ivec3(start.x >> 3, 17, start.z >> 3), 0).r & 2u) == 0u) return 1.0;
    for (int k = 0; k < 6; k++) {
        int axis = k >> 1, away = (k & 1) * 2 - 1;
        vec3 ahead = vec3(0.0);
        ahead[axis] = float(away);
        float square = dot(n, ahead);
        if (square < -0.5 || (square < 0.5 && axis != 1)) continue; // lamps in a wall only show on the wall across, those in the floor and the ceiling on the walls beside them too
        vec3 d = square > 0.5 ? ahead : normalize(ahead + n * 0.32); // steep, so that every bright pixel draws a long ray up the wall
        float first = (away > 0 ? 1.0 - fract(o[axis]) : fract(o[axis])) / abs(d[axis]);
        for (int i = 0; i < REACH; i++) {
            float t = first + float(i) / abs(d[axis]);
            vec3 p = o + d * t;
            ivec3 cell = ivec3(floor(p + ahead * 0.5));
            if (t > float(REACH) || any(lessThan(cell, ivec3(1))) || any(greaterThanEqual(cell, VOL - 1))) break;
            uint faces = texelFetch(faceTex, cell, 0).r, front = 1u << (axis * 2 + (away > 0 ? 0 : 1));
            if ((faces & (front | front << 8)) == 0u) continue;
            uint word = lampWord(cell);
            if (((word >> 30) & 3u) == 1u && !isPortal(word, NETHER)) {
                int u = (axis + 1) % 3, v = (axis + 2) % 3;
                float all = 0.0, seen = 0.0, total = 0.0, blur = min(0.9 + 0.2 * t, 1.5); // in pixels of the texture
                for (int s = 0; s < 32; s++) { // how much it glows as a whole
                    vec3 q = p;
                    q[u] = float(cell[u]) + (float(s) * 0.5 + 0.25) / 16.0; // spread evenly over all rows and columns
                    q[v] = float(cell[v]) + fract(float(s) * 0.6180340 + 0.03);
                    all += max(glowAt(cell, q, axis), 0.0) / 32.0;
                }
                for (int s = 0; s < 25; s++) {
                    vec2 at = vec2(p[u], p[v]) * 16.0, to = floor(at) + vec2(s % 5, s / 5) - 1.5, off = to - at, fall = max(1.0 - off * off / 6.25, 0.0);
                    vec3 q = p;
                    q[u] = to.x / 16.0;
                    q[v] = to.y / 16.0;
                    ivec3 c = ivec3(floor(q + ahead * 0.5));
                    float w = exp(-dot(off, off) / (2.0 * blur * blur)) * fall.x * fall.y, g = glowAt(c, q, axis); // runs out right where the samples do
                    seen += (g < 0.0 ? all : g) * w;
                    total += w;
                }
                if (all > 0.002 && !trace(o, d, t - 0.02, ivec3(-1), false).hit) {
                    float more = min(seen / total / all, 2.2) - 1.0;
                    sum += (more > 0.0 ? more : more * 0.6) * smoothstep(float(REACH), 0.0, t) / (1.0 + 0.45 * t); // rays of light on the wall, not dark spots
                }
            }
            if ((faces & front) != 0u) break;
        }
    }
    return max(1.0 + sum * 0.85 * smoothstep(56.0, 44.0, length(pos)), 0.25);
}
void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
#ifdef VOXELRT_DLSS
    if (px != rayPixel(px / RT_STRIDE)) discard; // DLSS only takes the traced pixels
#endif
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 base = texelFetch(colortex0, px, 0).rgb;
    outAlbedo = vec4(base, 1.0);
#ifdef VOXELRT_DLSS
    vec4 raw = texelFetch(colortex6, min(px / RT_STRIDE, textureSize(colortex6, 0) - 1), 0);
#endif
    vec4 cloud = readLow(colortex10, depthtex0, px, depth, 1, false);
#ifndef VOXELRT_DLSS
    outClouds = vec4(-1.0);
    if (depth >= 1.0 || fadesIntoSky(rayDir(uv), length(viewFromDepth(uv, depth)))) outClouds = cloud = gatherClouds(px, cloud);
#endif
    if (depth >= 1.0) {
        vec3 dir = rayDir(uv);
        outColor = vec4((skyView(dir, 40.0) + base) * cloud.a + cloud.rgb + flashInClouds(dir) * (1.0 - cloud.a), 1.0);
        return;
    }
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth(uv, depth), 1.0)).xyz;
    vec3 n = decodeNormal(texelFetch(colortex1, px, 0).xy);
    vec4 material = texelFetch(colortex2, px, 0);
    float emission = isLeaf(material) ? 0.0 : material.r;
#ifdef VOXELRT_DLSS
    vec3 light = raw.rgb;
    float sunSeen = max(raw.a - 1.0, 0.0);
#else
    vec3 light = texelFetch(colortex5, px, 0).rgb;
    float sunSeen = sunVisibility(px, n);
#endif
    if (depth > 0.56 && material.b < 0.9 && length(pos) < 60.0) light *= 1.0 - 0.8 * crowded(toVoxel(pos), n) * smoothstep(60.0, 45.0, length(pos)); // the volume ends at 64
    light += mix(0.004, 0.0001, closedIn) + nightVision * 0.4; // without a lamp a closed cave is dark
    float ndl = max(dot(n, lightDir()), 0.0);
    bool leaf = isLeaf(material);
    if (hasSkylight && sunSeen > 0.0 && (ndl > 0.0 || leaf)) {
        vec3 v = normalize(pos);
        float against = max(dot(v, lightDir()), 0.0), edge = 1.0 - min(abs(dot(n, v)), 1.0);
        vec3 seen = vec3(ndl);
        // Looking towards the sun: rough surfaces shine along their edges, leaves glow in their own colour
        if (ndl > 0.0) seen += 1.6 * against * against * against * edge * edge * edge * edge;
        if (leaf) seen += max(mix(vec3(1.0), base / max(lum(base), 0.01), 0.25), 0.0) * mix(vec3(2.2, 1.0, 0.45), vec3(1.15, 1.0, 0.75), smoothstep(0.05, 0.40, sunDir().y)) * (0.18 + 1.2 * pow(against, 4.0));
        light += lightRadiance() * seen * sunSeen * cloudShadow(pos);
    }
    if (depth > 0.56) light = light * lampPicture(pos, n) + portalPicture(pos, n);
    if (depth > 0.56 && hasSkylight) light += waterGlitter(pos, n) + metalGlitter(pos, n);
    bool second = heldBlockLightValue2 > heldBlockLightValue;
    int held = second ? heldBlockLightValue2 : heldBlockLightValue, item = second ? heldItemId2 : heldItemId;
    if (held > 0) { // shortcut: with a light in each hand only the brighter one shines, trace both if that is ever missed
        vec3 d = handLight(second == isRightHanded) - pos;
        float d2 = dot(d, d), level = float(held) / 15.0, window = max(1.0 - d2 / (LIGHT_RANGE * LIGHT_RANGE), 0.0), facing = dot(n, d) / sqrt(d2 + 1e-4);
        if (window > 0.0 && (facing > -0.3 || depth < 0.56)) {
            vec3 lamp = vec3[12](vec3(1.30, 0.42, 0.12), vec3(0.11, 0.55, 0.62), vec3(1.30, 0.03, 0.01), vec3(0.22, 1.0, 0.27), vec3(1.30, 0.72, 0.18), vec3(1.30, 0.38, 0.10), vec3(1.25, 0.92, 0.28),
                    vec3(0.36, 1.0, 0.30), vec3(1.15, 0.62, 0.74), vec3(0.42, 1.0, 0.76), vec3(0.45, 0.12, 1.0), vec3(1.15, 0.88, 0.62))[item >= 20 && item <= 31 ? item - 20 : 0]
                * (depth < 0.56 ? 0.05 : max(facing, 0.0) * 0.7 + 0.3) * level * level * (item == 20 || item == 21 || item == 23 ? flicker(flameNow(0.0) << 28) : 1.0) * window * window * LIGHT_STRENGTH / (d2 + 1.5)
                * mix(0.25, 1.0, smoothstep(0.2, 1.4, d2)); // eyes would get used to what is right beside the flame
            if (depth < 0.56) light += lamp; // the hand itself
            else {
#ifdef VOXELRT_DLSS
                initRng(px); // DLSS smooths soft edges, without it they stay hard and need no smoothing
                d += randomSphere() * 0.05;
#endif
                float len = length(d);
                bool dark = blockedToBody(toVoxel(pos) + n * (0.01 + length(pos) * 0.0005), d / len, len);
                light += (dark ? vec3(0.0) : dyed(lamp) * 0.95) + lamp * 0.05; // a little comes back from what is around
            }
        }
    }
    float flash = flashNow(), open = texelFetch(colortex1, px, 0).w;
    light += FLASH * sheetNow().w * 0.10 * open * open;
    if (flash > 0.002) { // the bolt is the light, high up in the middle of it, and throws real shadows
        vec3 d = bolt.xyz + vec3(0.0, 45.0, 0.0) - pos;
        float len = length(d), facing = dot(n, d) / len, away = 1.0 / (1.0 + len * len / 14000.0);
        vec3 strike = FLASH * flash * away;
        light += strike * 0.45 * open * open * (0.7 + 0.3 * n.y);
        if (open > 0.01 && facing > 0.0 && !trace(toVoxel(pos) + n * (0.01 + length(pos) * 0.0005), d / len, len - 8.0, ivec3(-1), depth < 0.56).hit) light += dyed(strike) * 3.2 * facing;
    }
    light += vec3(0.010, 0.045, 0.024) * auroraNow() * open * open * (0.6 + 0.4 * n.y);
    light += emission * emission * LIGHT_STRENGTH * (isEyes(material) ? vec3(1.0) : glowOf(base) * vivid(base / max(max(base.r, max(base.g, base.b)), 1e-3)) / max(base / max(max(base.r, max(base.g, base.b)), 1e-3), 1e-2));
    float dist = length(pos);
    vec3 color = base * light * (isMetal(material) ? 0.22 : 1.0); // metal has no colour of its own beside what it mirrors
    float a = (1.0 - material.a) * (1.0 - material.a);
    if (material.g > 0.01 && a > 0.0025 && ndl > 0.0 && hasSkylight) { // the sun in a rough surface, too small for the mirror rays to find
        vec3 v = pos / dist, h = normalize(lightDir() - v);
        float nh = max(dot(n, h), 0.0), lh = max(dot(lightDir(), h), 0.0), d = nh * nh * (a * a - 1.0) + 1.0;
        color += min(lightRadiance() * ndl * sunSeen * cloudShadow(pos) * specularOf(material, base, lh) * a * a / (d * d) / (4.0 * max(lh * lh, 0.1) * (a + 0.5)), vec3(8.0));
    }
    vec3 dir = pos / dist;
    if (fadesIntoSky(dir, dist)) outColor = vec4(mix(mix(color, skyRadiance(dir) * (1.0 - 0.45 * skyRain), airAmount(dist)), skyView(dir, 40.0) * cloud.a + cloud.rgb + flashInClouds(dir) * (1.0 - cloud.a), edgeAmount(dist)), 1.0);
    else outColor = vec4(applyFog(color, dir, dist) * cloud.a + cloud.rgb, 1.0);
}
