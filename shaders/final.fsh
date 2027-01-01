#version 430 compatibility
// Falling rain, bloom, exposure and film curve
#include "/lib/common.glsl"
#define NO_TINT
#include "/lib/trace.glsl"
#include "/lib/sky.glsl"
#include "/lib/room.glsl"
#include "/lib/stars.glsl"
#include "/lib/mist.glsl"
#include "/lib/weather.glsl"
#include "/lib/stare.glsl"
#include "/lib/held.glsl"
uniform sampler3D lutTex;
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex10;
uniform sampler2D colortex0;
uniform sampler2D colortex2;
uniform vec3 relativeEyePosition; // player to camera, not zero in third person
uniform int heldItemId;
uniform int heldItemId2;
uniform int heldBlockLightValue;
uniform int heldBlockLightValue2;
uniform bool isRightHanded;
in vec2 uv;
vec2 aside = vec2(0.0); // how far away from its place the picture is read: hot air, water on the lens
vec3 picture(ivec2 q) { return textureLod(colortex0, (vec2(q) + 0.5) / vec2(viewWidth, viewHeight) + aside, 0.0).rgb; }
#include "/lib/lens.glsl"
const bool colortex0MipmapEnabled = true;
layout(location = 0) out vec4 outColor;

// Smooth read of one mip level, plain bilinear shows its squares
vec3 blurred(vec2 p, float lod) {
    vec2 size = vec2(textureSize(colortex0, int(lod))), q = p * size - 0.5, f = fract(q), c = floor(q) + 0.5;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
    vec2 w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3, a = w0 + w1, b = w2 + w3;
    vec2 pa = (c - 1.0 + w1 / a) / size, pb = (c + 1.0 + w3 / b) / size;
    return (textureLod(colortex0, pa, lod).rgb * a.x + textureLod(colortex0, vec2(pb.x, pa.y), lod).rgb * b.x) * a.y
        + (textureLod(colortex0, vec2(pa.x, pb.y), lod).rgb * a.x + textureLod(colortex0, pb, lod).rgb * b.x) * b.y;
}

uniform sampler2D bloomTex;
#include "/lib/bloom.glsl"
// Smooth read of one picture of the chain, see lib/blooming.glsl. a: the sun alone
vec4 spread(vec2 p, int k) {
    ivec4 at = bloomPlace(k);
    vec2 all = vec2(textureSize(bloomTex, 0)), size = vec2(at.zw), q = p * size - 0.5, f = fract(q), c = floor(q) + 0.5;
    vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0, w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3, a = w0 + w1, b = w2 + w3;
    vec2 pa = (clamp(c - 1.0 + w1 / a, vec2(0.5), size - 0.5) + vec2(at.xy)) / all, pb = (clamp(c + 1.0 + w3 / b, vec2(0.5), size - 0.5) + vec2(at.xy)) / all;
    return (textureLod(bloomTex, pa, 0.0) * a.x + textureLod(bloomTex, vec2(pb.x, pa.y), 0.0) * b.x) * a.y
        + (textureLod(bloomTex, vec2(pa.x, pb.y), 0.0) * a.x + textureLod(bloomTex, pb, 0.0) * b.x) * b.y;
}
// The light around everything, and sunHalo: the same for the sun, far brighter. Every picture of the chain spreads the same light twice as wide, so together they fall off with the square of the
// distance like light that a lens scatters. Only pixels that show the sun give any: half of it behind a wall is half the glare, all of it is none
vec3 sunHalo = vec3(0.0);
vec3 bloom(vec2 p) {
    float high = smoothstep(0.05, 0.45, sunDir().y);
    vec3 near = mix(vec3(1.0, 0.84, 0.58), vec3(1.0, 0.99, 0.96), high), wide = mix(vec3(1.0, 0.56, 0.24), vec3(0.74, 0.87, 1.0), high), sum = vec3(0.0); // by day it is the blue sky that gets paler
    for (int k = 0; k < BLOOMS; k++) {
        vec4 c = spread(p, k);
        sum += c.rgb * float[8](0.21, 0.19, 0.17, 0.14, 0.11, 0.08, 0.06, 0.04)[k];
        sunHalo += c.a * float[8](0.10, 0.20, 0.38, 0.52, 0.52, 0.46, 0.38, 0.30)[k] * mix(near, wide, smoothstep(2.0, 6.0, float(k)));
    }
    return sum;
}
vec3 sunGlare(vec2 p) {
    vec4 seen = texelFetch(bloomTex, textureSize(bloomTex, 0) - 1, 0); // see lib/blooming.glsl
    if (seen.b <= 0.0) return vec3(0.0);
    float size = 0.0087 * gbufferProjection[1][1]; // radius of the disc, 1 = height of the screen
    vec3 sum = sunHalo * 0.0195 * seen.a / (size * size);
    // What the edge of the aperture does to light: fine uneven threads all around and a star of six points, from the middle of what is seen of the sun
    vec2 d = (p - seen.rg) * vec2(viewWidth / viewHeight, 1.0), way = d / max(length(d), 1e-4);
    float r = length(d), uneven = noise2(way * 3.1 + 40.0) * 0.40 + noise2(way * 9.0 + 11.0) * 0.35 + noise2(way * 27.0 + 73.0) * 0.25; // around the circle, so without a seam
    sum *= 1.0 + 0.9 * (uneven - 0.5) * smoothstep(size, size * 4.0, r) * smoothstep(0.45, 0.10, r);
    vec3 reach = r / (vec3(1.0, 0.86, 0.72) * (0.030 + 0.030 * uneven)); // long waves are bent further, so the points end in red
    for (int i = 0; i < 3; i++) {
        float a = 0.33 + 1.0471976 * float(i);
        sum += 5.0 * seen.b * mix(vec3(1.0, 0.84, 0.58), vec3(1.0, 0.99, 0.96), smoothstep(0.05, 0.45, sunDir().y)) * exp(-reach - abs(dot(d, vec2(-sin(a), cos(a)))) / (0.0007 + 0.0050 * exp(-r / 0.05)));
    }
    sum *= SUN_GLARE;
    for (int i = 0; i < 6; i++) { // the glasses mirror it to each other: small pictures of it, upside down and out of focus
        vec2 q = 0.5 - (p - 0.5) / float[6](0.22, 0.45, 0.66, 1.00, 1.45, -0.40)[i];
        vec2 rim = smoothstep(0.0, 0.12, q) * smoothstep(1.0, 0.88, q);
        if (rim.x * rim.y > 0.0) sum += LENS_FLARE * rim.x * rim.y * spread(q, 4).a * float[6](1.0, 0.6, 1.0, 0.45, 0.25, 0.6)[i] * smoothstep(0.10, 0.35, length((q - 0.5) * vec2(viewWidth / viewHeight, 1.0)))
            * vec3[6](vec3(0.70, 0.45, 1.00), vec3(1.00, 0.62, 0.35), vec3(0.45, 0.80, 0.75), vec3(0.72, 0.50, 1.00), vec3(1.00, 0.70, 0.50), vec3(1.00, 0.50, 0.70))[i];
    }
    return sum;
}

// Light of the lamps that a drop at p sends to the eye. Most of it goes nearly straight on, so rain in front of a lamp is the brightest.
// strongest = the way to the lamp that gives the most, share = how much of all that one is
vec3 lampsInDrop(vec3 p, vec3 dir, out vec3 strongest, out float share) {
    vec3 sum = vec3(0.0);
    float most = 0.0;
    int held1 = heldLevel(heldItemId, heldBlockLightValue), held2 = heldLevel(heldItemId2, heldBlockLightValue2);
    bool second = held2 > held1;
    int held = second ? held2 : held1, count = int(min(glowCount, MAX_GLOWS));
    strongest = vec3(0.0);
    for (int i = held > 0 ? -1 : 0; i < count; i++) {
        vec3 d, light;
        if (i < 0) { // the hand
            bool own = dot(relativeEyePosition, relativeEyePosition) < 0.25;
            d = (own ? mat3(gbufferModelViewInverse) * vec3(second == isRightHanded ? -0.45 : 0.45, -0.35, -0.45) : -relativeEyePosition - vec3(0.0, 0.4, 0.0)) - p;
            float level = float(held) / 15.0;
            light = heldColor(second ? heldItemId2 : heldItemId) * HAND_LIGHT * level * level * 0.45;
        } else {
            d = glows[i].place - p;
            light = glows[i].light;
        }
        float d2 = dot(d, d), window = max(1.0 - d2 / 100.0, 0.0);
        if (window <= 0.0) continue;
        float ahead = max(dot(d, dir) / sqrt(d2 + 1e-4), 0.0);
        light *= window * window / (d2 + 0.6) * (0.22 + 1.3 * ahead * ahead * ahead * ahead);
        sum += light;
        float l = lum(light);
        if (l > most) { most = l; strongest = d; }
    }
    share = most / max(lum(sum), 1e-6);
    sum = mix(sum, vec3(lum(sum)), 0.22) * LIGHT_STRENGTH / (1.0 + 0.3 * lum(sum)); // the glint of a drop is paler than what the lamp does to a wall
    return sum;
}

// Rain as streaks that hang in the world: every cell of a grid on the ground has one column of falling drops, so walking
// goes through the rain instead of taking it along. Further away the cells get bigger. Roofs and nearer things stop it.
// Drawn here, after upscaling, because nothing before knows how fast a drop moves.
// shortcut: it rains or not by the biome the camera is in, a biome border cannot have rain on one side only
// lit = what they show of the lamps around them
float rainStreaks(vec3 dir, float dist, out vec3 lit) {
    lit = vec3(0.0);
    const vec2 WIND_LEAN = vec2(0.25, 0.23);
    const vec3 UP = normalize(vec3(-WIND_LEAN.x, 1.0, -WIND_LEAN.y)); // where the drops come from
    const float GAP = 3.8, SPEED = 27.0; // blocks per second. Real drops fall at 9, but streaks this long seem to float then. Much faster, or closer together, and they flicker instead of falling
    vec2 d = dir.xz + WIND_LEAN * dir.y; // leaned over with the rain, so that drops fall straight down
    float flatness = length(d), left = 1.0, near = 1.0, cellSize = 0.41, heavy = falling() * (0.55 + 0.50 * rainGust(cameraPosition.xz) + 0.25 * thunderStrength) * RAIN_AMOUNT;
    if (flatness < 0.012) return 0.0;
    float pixel = 2.0 / (gbufferProjection[1][1] * viewHeight);
    vec2 inv = 1.0 / max(abs(d), vec2(1e-5));
    ivec2 dirStep = ivec2(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1);
    for (int layer = -1; layer < 3; layer++) {
        if (layer < 0 && flatness > 0.55) continue; // the closest ones only when looking up or down, along the rain. Else they would be right in front of the eyes
        if (layer < 0) { near = 0.16; cellSize = 0.15; }
        float end = layer < 0 ? 1.0 : near * (layer == 0 ? 6.0 : layer == 1 ? 2.8 : 1.9);
        vec2 eye = cameraPosition.xz + WIND_LEAN * cameraPosition.y, from = (eye + d * near / flatness) / cellSize;
        ivec2 cell = ivec2(floor(from));
        vec2 next = (vec2(cell) + vec2(max(dirStep, 0)) - from) * vec2(dirStep) * inv;
        for (int i = 0; i < 30; i++) {
            float r = hashCell(ivec3(cell, layer + 200)), r1 = fract(r * 97.0);
            r1 *= r1; // mostly small drops
            vec2 to = (vec2(cell) + 0.12 + 0.76 * vec2(r, r1)) * cellSize - eye;
            float t = dot(to, d) / (flatness * flatness), away = t * flatness;
            if (min(next.x, next.y) * cellSize * flatness + near > end + cellSize * 1.5 || t > dist + 1.0) break;
            if (t > 0.0 && t < dist) {
                float across = abs(to.x * d.y - to.y * d.x) / flatness, w = max(0.0048 + 0.0062 * r1, t * pixel * 1.25) * (layer < 0 ? 0.55 : 1.0); // never thinner than a pixel and a half, but then more transparent
                if (across < w) {
                    float y = dir.y * t, fall = (y + cameraPosition.y + frameTimeCounter * SPEED * (1.0 + 0.25 * r1) * (1.0 + 0.08 * float(layer))) / GAP + r * 17.0;
                    int drop = int(floor(fall));
                    float r2 = hashCell(ivec3(cell, drop * 4 + layer + 40)), size = 1.1 + 1.1 * r2;
                    float along = (fract(fall) - 0.25 - 0.5 * hashCell(ivec3(cell, drop * 4 + layer + 80))) * GAP;
                    size *= mix(0.16, 1.0, smoothstep(0.25, 1.0, flatness)); // up and down along the rain they are strokes, not rays of a star
                    float a = smoothstep(w, 0.0, across) * smoothstep(size * 0.5, size * 0.10, abs(along)) * clamp(0.0110 / w, 0.25, 0.85);
                    a *= smoothstep(near * 0.85, near * 1.15, away) * smoothstep(end * 1.15, end * 0.85, away) * mix(0.20, 1.0, smoothstep(0.8, 4.0, away)); // one grid fades into the next, and what is right before the eyes must not cover the view
                    if (layer < 0) a *= smoothstep(0.55, 0.40, flatness);
                    float shows = smoothstep(0.0, 0.15, heavy * (layer <= 0 ? 0.70 : 0.55) - r2);
                    if (a > 0.03) {
                        vec3 p = dir * t, way;
                        float share;
                        vec3 light = shows > 0.0 ? lampsInDrop(p, dir, way, share) * shows : vec3(0.0);
                        bool bright = lum(light) > 0.002;
                        for (int ray = 0; ray < (bright ? 2 : 1) && shows > 0.0; ray++) { // is there a roof above, does the lamp reach it
                            float len = length(way);
                            if (trace(toVoxel(p), ray == 0 ? UP : way / len, ray == 0 ? 1e9 : max(len - 0.6, 0.0), ivec3(-1), true).hit) {
                                light *= ray == 0 ? 0.0 : 1.0 - share;
                                if (ray == 0) { shows = 0.0; break; }
                            }
                        }
                        lit += light * left * a;
                        left *= 1.0 - a * shows;
                    }
                }
            }
            int axis = next.x < next.y ? 0 : 1;
            cell[axis] += dirStep[axis];
            next[axis] += inv[axis];
        }
        near = end;
        cellSize = layer < 0 ? 0.41 : cellSize * 1.95;
    }
    // Behind them single drops are too fine to see: they become veils that blow past, two shells of them. World-fixed as well
    for (int i = 0; i < 2; i++) {
        float t = float[2](25.0, 48.0)[i] / max(flatness, 0.3);
        if (t > dist) break;
        vec3 w = cameraPosition + dir * t;
        vec2 q = (w.xz + WIND_LEAN * w.y) * float[2](2.9, 1.8)[i];
        float line = noise3(vec3(q.x, (w.y + frameTimeCounter * SPEED * 1.3) * float[2](0.30, 0.20)[i], q.y));
        float veil = smoothstep(0.42, 0.95, line) * (0.08 + 0.34 * rainGust(w.xz)) * RAIN_AMOUNT * falling() * (0.75 + 0.25 * thunderStrength) * smoothstep(1.0, 1.15, dist / t);
        if (veil > 0.02 && !trace(toVoxel(dir * t), UP, 1e9, ivec3(-1), true).hit) left *= 1.0 - veil; // not into caves and halls
    }
    lit *= smoothstep(0.012, 0.03, flatness);
    return (1.0 - left) * smoothstep(0.012, 0.03, flatness);
}

// Eyes see detail in the shade and in bright sand at once, a film does not: shaded areas come closer to the average of
// the picture while the contrast within them stays. An edge between light and dark counts for itself, or it would get a halo
float localExposure(vec3 c, vec2 p, bool sky) {
    if (!(eyes.a > 0.0 && eyes.a < 1e4) || isEyeInWater > 1) return 1.0;
    float l = max(lum(c), 1e-4), around = max(lum(blurred(p, floor(log2(viewHeight / 1080.0) + 5.5))), 1e-4), step_ = log2(l / around);
    float base = around * exp2(step_ * (step_ < 0.0 ? smoothstep(0.1, 0.7, -step_) : smoothstep(0.7, 2.5, step_)));
    float even = clamp(pow(base / (eyes.a + 0.002), -0.20 * (1.0 - 0.3 * closedIn)), 1.0, 1.5);
    if (!sky) even *= exp2(clamp(step_ - log2(base / around), -0.6, 0.6) * 0.9 * smoothstep(0.5, 1.6, base)); // the film curve is flat up there, so the texture of bright sand needs more contrast to survive. Not the sky, the sun would get a dark ring
    return mix(even * mix(clamp(pow(0.55 / eyes.a, 0.5), 0.72, 1.0), 1.0, closedIn), 1.0, inWater); // snow and deserts would blind
}

// Average colour and brightness of the picture, slowly following it
void lookAround() {
    vec4 sum = vec4(0.0);
    float lod = log2(viewHeight / 9.0);
    for (int i = 0; i < 144; i++) {
        vec3 c = max(textureLod(colortex0, (vec2(i % 16, i / 16) + 0.5) / vec2(16.0, 9.0), lod).rgb, vec3(0.0));
        sum += vec4(c / (1.0 + lum(c)), log(lum(c) + 0.002)) / 144.0;
    }
    vec4 now = vec4(sum.rgb, exp(sum.a));
    lit = now.a;
    bool known = eyes.a > 0.0 && eyes.a < 1e4;
    eyesNext = known ? mix(eyes, now, 1.0 - exp(-frameTime * 2.0)) : now;
}

// Brings back the detail that anti-aliasing and DLSS soften. Only brightness is sharpened, so
// no coloured edges, and less the more contrast there already is, so no bright and dark lines along edges
vec3 sharpened(vec2 p, vec3 c) {
    vec2 one = 1.0 / vec2(viewWidth, viewHeight);
    float l = lum(max(c, vec3(0.0))), sum = 0.0;
    l /= 1.0 + l;
    float lo = l, hi = l;
    for (int i = 0; i < 4; i++) {
        float s = lum(max(textureLod(colortex0, p + vec2[4](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0))[i] * one, 0.0).rgb, vec3(0.0)));
        s /= 1.0 + s;
        sum += s;
        lo = min(lo, s);
        hi = max(hi, s);
    }
    float room = (hi - lo) * 0.15, want = l + (l - sum * 0.25) * 3.0 * SHARPNESS * (1.0 - (hi - lo) / max(hi + lo, 1e-4));
    want = clamp(want, max(lo - room, 0.0), min(hi + room, 0.999));
    return l > 1e-5 ? c * (want / (1.0 - want)) / (l / (1.0 - l)) : c;
}

// The hand, and in third person the player: they move with the camera and stay sharp
bool movesAlong(ivec2 q) {
    float depth = texelFetch(depthtex0, q, 0).r;
    if (depth < 0.56) return true;
    if (depth >= 1.0 || dot(relativeEyePosition, relativeEyePosition) < 0.25 || texelFetch(colortex2, q, 0).b < 0.95) return false;
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth((vec2(q) + 0.5) / vec2(viewWidth, viewHeight), depth), 1.0)).xyz + relativeEyePosition;
    return length(pos.xz) < 1.0 && abs(pos.y + 0.7) < 1.6;
}
// What the picture moved while a camera's shutter would have been open, the same at every frame rate.
// shortcut: only the movement of the camera counts, mobs passing by stay sharp
vec3 motionBlur(vec3 sharp) {
    ivec2 px = ivec2(gl_FragCoord.xy), limit = ivec2(viewWidth, viewHeight) - 1;
    vec3 moved = cameraPosition - previousCameraPosition;
    if (dot(moved, moved) > 25.0 || movesAlong(px)) return sharp; // teleported
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth(uv, depth), 1.0)).xyz;
    vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(pos, 1.0));
    vec4 past = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(depth < 1.0 ? pos + moved * 1.8 : pos, 1.0)); // walking moves the picture far less than looking around, it would hardly show
    if (clip.w <= 0.0) return sharp;
    vec2 open = MOTION_BLUR / (60.0 * max(frameTime, 0.002)) * vec2(viewWidth, viewHeight);
    vec2 v = (uv - taaJitter(frameCounter) * 0.5 - clip.xy / clip.w * 0.5 - 0.5) * open;
    if (past.w > 0.05) {
        vec2 walk = (clip.xy / clip.w - past.xy / past.w) * 0.5 * open;
        v += walk / (1.0 + length(walk) / (viewHeight * 0.03)); // a wall right beside would be nothing but smear
    }
    float len = length(v), most = viewHeight * 0.06;
    if (len < 1.0) return sharp;
    v *= min(1.0, most / len);
    float jitter = dither(gl_FragCoord.xy) - 0.5;
    vec4 sum = vec4(0.0);
    for (int i = 0; i < 10; i++) {
        ivec2 q = clamp(px + ivec2(round(v * ((float(i) + 0.5 + jitter) / 10.0 - 0.5))), ivec2(0), limit);
        if (!movesAlong(q)) sum += vec4(picture(q), 1.0);
    }
    return sum.a > 0.0 ? mix(sharp, sum.rgb / sum.a, smoothstep(1.0, 2.5, len)) : sharp;
}

// The picture through water in front of the eye: colours split towards the edges, blurred right after going in or out
vec3 throughWet(vec2 p) {
    vec2 d = p - 0.5, split = d * dot(d, d) * (0.022 * inWater + 0.03 * splash * WET_LENS);
    vec3 c = vec3(textureLod(colortex0, p + split, 0.0).r, textureLod(colortex0, p, 0.0).g, textureLod(colortex0, p - split, 0.0).b);
    float lod = splash * splash * WET_LENS * 4.5;
    if (lod < 0.05) return c;
    vec3 soft = vec3(blurred(p + split, 1.0 + floor(lod)).r, blurred(p, 1.0 + floor(lod)).g, blurred(p - split, 1.0 + floor(lod)).b);
    vec3 less = lod < 1.0 ? c : vec3(blurred(p + split, floor(lod)).r, blurred(p, floor(lod)).g, blurred(p - split, floor(lod)).b);
    return mix(less, soft, fract(lod));
}

// Hot air above fire and lava bends what is behind it. Returns how far to look aside
vec2 heatHaze(vec2 p) {
    float depth = texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r;
    if (depth < 0.56 || texelFetch(brickTex, ivec3(1, 16, 0), 0).r == 0u) return vec2(0.0); // nothing hot anywhere near
    vec3 dir = rayDir(p), inCells = fract(cameraPosition) + vec3(ivec3(floor(cameraPosition)) & 1) + 32.0;
    float reach = min(depth >= 1.0 ? 1e9 : length(viewFromDepth(p, depth)), 28.0), sum = 0.0, at = 0.0;
    for (int i = 0; float(i) * 2.0 < reach; i++) {
        float part = min(reach * 0.5 - float(i), 1.0), t = (float(i) + 0.5 * part) * 2.0; // the last step ends at the wall
        vec3 q = (dir * t + inCells) / vec3(64.0, 64.0, 128.0) + vec3(0.0, 0.0, 0.5); // behind the colour table
        float h = (textureLod(lutTex, q - vec3(0.0, 1.4, 0.0) / 64.0, 0.0).r + 0.6 * textureLod(lutTex, q - vec3(0.0, 3.2, 0.0) / 64.0, 0.0).r) * smoothstep(0.5, 2.5, t) * smoothstep(28.0, 20.0, t) * part;
        sum += h;
        at += h * t;
    }
    if (sum < 0.01) return vec2(0.0);
    at /= sum;
    vec3 w = (cameraPosition + dir * at) * 2.1 - vec3(0.0, frameTimeCounter * 3.4, 0.0);
    return (vec2(noise3(w), noise3(w + 23.0)) - 0.5) * min(sum, 1.0) * 0.0050 / (1.0 + at * 0.10) * vec2(viewHeight / viewWidth, 1.0);
}

vec3 film(vec3 c) { return clamp(c * (2.51 * c + 0.09) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0); } // ACES fit with lifted shadows
void main() {
    airFrom = mix(10.0, 44.0, closedIn);
    vec2 p = uv;
    float dry = 1.0 - smoothstep(0.0, 0.5, max(inWater, splash)); // what a dry lens does comes back bit by bit
    bool wet = max(inWater, splash) > 0.0;
    if (isEyeInWater != 1 && wet) { // water running down the view
        vec2 q = p * vec2(viewWidth / viewHeight * 7.0, 2.6) + vec2(0.0, frameTimeCounter * 1.6);
        p = clamp(p + (vec2(noise2(q), noise2(q + 19.0)) - 0.5) * vec2(0.05, 0.03) * splash * WET_LENS, 0.0, 1.0);
    }
    p = mix(p, (p - 0.5) * 0.994 + 0.5 + vec2(sin(p.y * 14.0 + frameTimeCounter * 1.4), cos(p.x * 12.0 + frameTimeCounter * 1.1)) * 0.0016, inWater);
    vec2 haze = dry > 0.0 ? heatHaze(uv) * dry * HEAT_HAZE : vec2(0.0);
    bool hazy = dot(haze, haze) > 1e-9;
    p = clamp(p + haze, 0.0, 1.0);
    aside = p - uv;
    vec3 c = wet ? throughWet(p) : hazy ? textureLod(colortex0, p, 0.0).rgb : texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb;
#if defined TAA || defined VOXELRT_DLSS || defined VOXELRT_FSR
    if (SHARPNESS > 0.0 && !wet) c = sharpened(p, c);
#endif
    if (MOTION_BLUR > 0.0 && dry > 0.0) c = mix(c, motionBlur(c), dry);
    if (FOCUS_BLUR + FRINGE > 0.0 && dry > 0.0) c = mix(c, cornerColours(depthOfField(c), p), dry);
    if (BLOOM > 0.0 || SUN_GLARE > 0.0) c = mix(c, bloom(p), BLOOM == 0.0 ? 0.0 : mix(BLOOM * 0.55 * mix(1.0, 0.3, smoothstep(0.6, 3.0, max(c.r, max(c.g, c.b)))), min(BLOOM * 2.0, 0.4), inWater));
    if (isEyeInWater == 0) {
        ivec2 px = ivec2(clamp(p, 0.0, 0.9999) * vec2(viewWidth, viewHeight));
        bool glass = isGlass(texelFetch(colortex2, px, 0));
        if ((glass ? texelFetch(depthtex1, px, 0) : texelFetch(depthtex0, px, 0)).r >= 1.0) {
            vec4 stars = starView(rayDir(p + taaJitter(frameCounter) * 0.5)); // the picture does not shake any more
            if (stars.r > 0.0) {
                float clear = readLow(colortex10, depthtex1, px, 1.0, 1, false).a * (glass ? 0.6 : 1.0) * throughMist(rayDir(p), 1e9);
                c = max(c - skyRadiance(rayDir(p)) * stars.a * clear, vec3(0.0)) + stars.rgb * clear; // only the blue of the empty sky goes: northern lights and veils of cloud are in front of the moon
            }
        }
    }
    if (boltAge > 0.0 && isEyeInWater == 0) {
        float depth = texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r;
        c += boltView(vec3(0.0), rayDir(uv + taaJitter(frameCounter) * 0.5), depth >= 1.0 ? 1e9 : length(viewFromDepth(uv, depth)));
    }
    if (falling() * rainHere > 0.0 && isEyeInWater == 0 && hasSkylight) {
        float depth = texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r;
        vec3 dir = rayDir(uv), pos = (gbufferModelViewInverse * vec4(viewFromDepth(uv, depth), 1.0)).xyz;
        float dist = depth >= 1.0 ? 1e9 : length(pos);
        // a drop is a tiny lens: mostly the blurred surroundings, brightened by the sky
        vec3 lens = blurred(uv, 5.0) * 0.8 + skyRadiance(vec3(0.0, 1.0, 0.0)) * 1.7 + 0.01 + FLASH * flashNow() * 0.5;
        lens = mix(lens, vec3(lum(lens)), 0.45); // water has no colour of its own
        vec3 lit;
        float drops = rainStreaks(dir, dist, lit);
        c = mix(c, lens, drops * 0.27 * RAIN_SEEN * rainHere) + lit / (1.0 + 4.0 * lum(lit)) * 0.35 * RAIN_SEEN * rainHere;
    }
    // In rooms and caves eyes get used to the light there: how much of it, and partly its colour
    if (ivec2(gl_FragCoord.xy) == ivec2(0)) { lookAround(); measureLens(); }
    c = max(c, vec3(0.0));
    c = (c + sunGlare(uv)) * cornerShade(uv);
    c *= pow(localExposure(c, p, texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r >= 1.0), ADAPT) * EXPOSURE * 0.62 * exp2(glare * ADAPT);
    // At night the same goes for lamps in the open, under a roof on posts for example, and by day right between lamps that outshine it, under a roof of glass
    float byDay = smoothstep(0.0, 0.15, sunDir().y) * smoothstep(50.0, 110.0, float(eyeBrightnessSmooth.x)) * smoothstep(1.4, 2.4, eyes.r / max(eyes.g, 1e-4));
    float room = closedIn * (1.0 - inWater), lamps = !hasSkylight ? 1.0 - inWater : max(closedIn, max(smoothstep(0.05, -0.08, sunDir().y) * smoothstep(1.0, 2.0, eyes.r / max(eyes.b, 1e-4)), 0.55 * byDay)) * (1.0 - inWater);
    if (isEyeInWater < 2 && lamps > 0.0 && eyes.a > 0.0) {
        float used = min(0.20 / eyes.a, 8.0);
        if (used < 0.4) used = 0.4 * pow(used / 0.4, 0.6); // a white room full of lamps stays bright, but must not dazzle
        c *= pow(used > 1.0 ? mix(1.0, pow(used, mix(0.28, 0.75, smoothstep(0.0, 160.0, float(eyeBrightnessSmooth.y)))), room) : mix(1.0, used, lamps), ADAPT); // only a little of that where no daylight gets to: caves are dark
        vec3 tint = pow(clamp(lum(eyes.rgb) / max(eyes.rgb, vec3(1e-4)), 0.4, 3.0), vec3(eyes.r > eyes.b ? 0.35 : 0.60 * smoothstep(0.75, 0.35, 1.0 - min(eyes.r, min(eyes.g, eyes.b)) / max(max(eyes.r, max(eyes.g, eyes.b)), 1e-4)))); // to fire and to pale light, not to a violet room
        float warm = smoothstep(0.3, 0.8, 1.0 - c.b / max(c.r, 1e-4)) * (1.0 - smoothstep(2.8, 4.5, lum(c))); // the flame itself keeps its colour
        float red = hasSkylight ? 1.0 : 1.0 - smoothstep(0.06, 0.25, lum(c)); // rock, not the lava itself
        if (inNether) { // and not the colour of the air
            float depth = texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r;
            red *= 1.0 - netherAir(rayDir(uv), depth >= 1.0 ? 1e9 : length(viewFromDepth(uv, depth))).a;
        }
        c *= mix(vec3(1.0), tint, lamps * red * (1.0 - smoothstep(0.25, 1.0, lum(c)) * (1.0 - max(warm, eyes.r < eyes.b ? smoothstep(0.1, 0.35, 1.0 - c.r / max(max(c.g, c.b), 1e-4)) : 0.0)))); // what is nearly white already would turn blue
        c = mix(c, vec3(lum(c)), (hasSkylight ? 0.14 + 0.36 * byDay : 0.48 * red) * warm * lamps) / (1.0 + 1.8 * lum(c) * warm * lamps); // wood beside a torch is the brightest and the most orange thing there is
    }
    float most = max(c.r, max(c.g, c.b));
    c = mix(film(c), c / max(most, 1e-4) * film(vec3(most)), texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r < 1.0 ? 0.5 * smoothstep(1.0, 3.0, most) : 0.0); // each channel for itself turns every bright colour white, which only the sun should be
    c = pow(c, vec3(1.0 / 2.2));
    c = textureLod(lutTex, (c * 31.0 + 0.5) / vec3(32.0, 32.0, 64.0), 0.0).rgb;
    initRng(ivec2(gl_FragCoord.xy));
    outColor = vec4(c + (rand() - 0.5) / 255.0, 1.0);
}
