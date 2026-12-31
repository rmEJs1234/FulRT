#version 430 compatibility
// Looks through water, rebuilds full-resolution reflections from the low-resolution mirror rays, then medium fog
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
#include "/lib/room.glsl"
#include "/lib/mist.glsl"
#include "/lib/weather.glsl"
#include "/lib/stare.glsl"
#include "/lib/trace.glsl"
#include "/lib/land.glsl"
#include "/lib/indoors.glsl"
#include "/lib/glow.glsl"
#include "/lib/caustic.glsl"
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex6;
uniform sampler2D colortex8;
uniform sampler2D colortex9;
uniform sampler2D colortex10;
uniform sampler2D colortex11;
uniform sampler2D colortex12;
#ifdef VOXELRT_DLSS
uniform sampler2D colortex3;
#ifdef VOXELRT_RT
#include "/lib/mirrored.glsl"
#endif
#define ALBEDO(px) texelFetch(colortex3, px / RT_STRIDE, 0).rgb // still gathered in the corner
#else
uniform sampler2D colortex5;
#define ALBEDO(px) texelFetch(colortex5, px, 0).rgb
#endif
vec2 uv; // of the pixel in work
const float MIRROR_TRUST = 12.0; // how many rays of the past count
/* RENDERTARGETS: 0,9 */
layout(location = 0) out vec4 outColor;
layout(location = 1) out vec4 outHistory; // rgb reflection, a = summed sample confidence

// at = where it is wanted, from the middle of the pixel: the past lies there, this frame's picture is off by the camera's shift
#include "/lib/self.glsl"
vec4 resolveReflection(ivec2 px, vec2 at, vec3 n, vec3 pos, float dist, float rough) {
    vec2 size = vec2(viewWidth, viewHeight), shift = taaJitter(frameCounter) * 0.5 * size;
    vec4 sum = vec4(0.0), wide = vec4(0.0);
    vec3 mean = vec3(0.0), sq = vec3(0.0);
    float count = 0.0, best = 0.0, reach = 1e9, own = 0.0, wrong = 0.0;
    vec4 near[9];
    ivec2 lowLimit = textureSize(colortex8, 0) - 1;
    const int R = RT_STRIDE == 1 ? 0 : 1;
    for (int y = -R; y <= R; y++) {
        for (int x = -R; x <= R; x++) {
            ivec2 low = clamp(px / RT_STRIDE + ivec2(x, y), ivec2(0), lowLimit);
            ivec2 q = rayPixel(low);
            vec4 s = texelFetch(colortex8, low, 0);
            if (s.a <= 0.0) continue;
            vec2 d = vec2(q - px) - shift - at;
            float w = exp(-dot(d, d) * 1.5), far = exp(-dot(d, d) * 2.0 / float(RT_STRIDE * RT_STRIDE)) + 1e-5;
            vec3 qp = (gbufferModelViewInverse * vec4(viewFromDepth((vec2(q) + 0.5) / size, texelFetch(depthtex0, q, 0).r), 1.0)).xyz;
            if (dot(decodeNormal(texelFetch(colortex1, q, 0).xy), n) < (rough > 0.05 ? 0.85 : 0.97) || abs(dot(n, qp - pos)) > 0.05 + 0.01 * dist) w = far = far * 1e-3;
            else {
                mean += s.rgb;
                sq += s.rgb * s.rgb;
                reach = min(reach, s.a);
                if (w >= best) { best = w; own = s.a; }
                if (rough <= 0.05) { // does the past know what this ray found?
                    vec4 c = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(qp * (1.0 + s.a / length(qp)) + cameraPosition - previousCameraPosition + ownImage(qp * (1.0 + s.a / length(qp)), qp, n), 1.0));
                    vec4 h = textureLod(colortex9, c.xy / c.w * 0.5 + 0.5, 0.0);
                    vec3 miss = abs((h.a > 0.01 ? h.rgb : vec3(1e3)) - s.rgb);
                    wrong += (miss.r + miss.g + miss.b) * far;
                }
                near[int(count)] = vec4(s.rgb, far);
                count += 1.0;
            }
            sum += vec4(s.rgb, 1.0) * w;
            wide += vec4(s.rgb, 1.0) * far;
        }
    }
    if (wide.a <= 0.0) return vec4(skyRadiance(reflect(pos / dist, n)), 0.0);
    vec3 first = wide.rgb / wide.a; // softer than the nearest ray, for where there is no past
    if (count == 0.0) return vec4(first, 0.0);
    vec3 now = mix(first, sum.rgb / max(sum.a, 1e-6), smoothstep(0.0, 0.3, best));
    mean /= count;
    vec3 dev = sqrt(max(sq / count - mean * mean, vec3(0.0))) * 1.5;
    // What a mirror shows moves like an object that far behind its surface. At the edge of things it is not clear which one a pixel
    // belongs to, so look where both the nearest thing and what the closest ray found would have been, and take what fits
    vec4 hist = vec4(0.0);
    float fits = 1e9;
    for (int i = 0; i < (rough > 0.05 || own < reach * 1.05 ? 1 : 2); i++) {
        vec3 virtualPos = pos * (1.0 + (rough > 0.05 ? 0.0 : (i == 0 ? own : reach) / dist)) + cameraPosition - previousCameraPosition;
        if (rough <= 0.05) virtualPos += ownImage(virtualPos - cameraPosition + previousCameraPosition, pos, n);
        vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(virtualPos, 1.0));
        vec2 prevUv = clip.xy / clip.w * 0.5 + 0.5 + (shift + at) / size;
        if (clip.w <= 0.0 || any(lessThan(prevUv, vec2(0.0))) || any(greaterThan(prevUv, vec2(1.0)))) continue;
        vec4 h = vec4(sampleHistory(colortex9, prevUv, size), textureLod(colortex9, prevUv, 0.0).a);
        vec3 off = abs(h.rgb - now);
        float differs = off.r + off.g + off.b;
        if (h.a > 0.01 && differs < fits) { hist = h; fits = differs; }
    }
    if (!(hist.a > 0.01)) return vec4(first, best);
    float trust = min(hist.a, rough > 0.05 ? 24.0 : MIRROR_TRUST);
    if (rough > 0.05) dev = dev * 2.0 + 0.05;
    else {
        float differ = 0.01;
        for (int i = 0; i < int(count); i++) { vec3 d = abs(near[i].rgb - mean); differ += (d.r + d.g + d.b) * near[i].a; }
        dev *= mix(1.0, 8.0, smoothstep(1.7, 0.9, wrong / differ)); // a past that is right may keep what no ray of this frame shows
    }
    vec3 off = abs(hist.rgb - mean) / max(dev, vec3(1e-4)); // towards the middle in a straight line: one colour channel alone would turn clouds pink
    return vec4(mix(mean + (hist.rgb - mean) / max(1.0, max(off.r, max(off.g, off.b))), now, best / (trust + best)), trust + best);
}

vec3 playerPos(ivec2 px, float depth) {
    return (gbufferModelViewInverse * vec4(viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth), 1.0)).xyz;
}
// Wave-focused sunlight on something under water
vec3 withCaustics(vec3 color, vec3 pos, float down, ivec2 px) {
    float sun = texelFetch(colortex6, min(px / RT_STRIDE, textureSize(colortex6, 0) - 1), 0).a - 1.0;
    sun = clamp(sun > 1.5 ? sun - 2.0 : sun, 0.0, 1.0);
    return hasSkylight ? color * mix(1.0, focused(pos + cameraPosition, down), sun * smoothstep(0.0, 0.1, lightDir().y) * 0.85) : color;
}
// How much water there is up to what is behind it. Only water that falls or flows shows a side, and that is a block thick. Water with the sky behind it hangs in the air, unless it is at sea level: there the ground is just not loaded
float waterDepth(vec3 pos, vec3 n, vec3 ground, bool sky) {
    float dist = length(pos), thick = sky ? (dist < far * 0.6 && abs(pos.y + cameraPosition.y - 62.9) > 1.2 ? 1.0 : 120.0) : length(ground - pos);
    return abs(n.y) < 0.5 ? min(thick, 1.0 / max(abs(dot(n, pos)) / dist, 0.4)) : thick;
}
// What is behind a water surface: bent by the waves, coloured by how much water there is
vec3 throughWater(ivec2 px, vec3 pos, vec3 n, vec4 material, float skyLight) {
    vec2 size = vec2(viewWidth, viewHeight);
    float near = texelFetch(depthtex0, px, 0).r, depth = texelFetch(depthtex1, px, 0).r;
    bool below = isEyeInWater == 1;
    float thick = waterDepth(pos, n, playerPos(px, depth), depth >= 1.0);
    vec3 flat_ = abs(n.y) > 0.5 ? vec3(0.0, n.y, 0.0) : abs(n.x) > abs(n.z) ? vec3(n.x, 0.0, 0.0) : vec3(0.0, 0.0, n.z);
    vec2 bend = (mat3(gbufferModelView) * (n - flat_)).xy * thick / (thick + 3.0) * (below ? 0.9 : 0.24) / (1.0 + length(pos) * 0.08);
    ivec2 q = px;
    float bent = depth;
    for (int i = 0; i < 4; i++) { // next to the shore bend less and less instead of tearing the picture there
        ivec2 at = px + ivec2(bend * size.y);
        if (at != clamp(at, ivec2(0), ivec2(size) - 1)) { bend *= 0.5; continue; } // nothing to see out there, and the last row would smear into stripes
#ifdef SPARSE // only these pixels hold finished light
        at = shadedPixel(at);
#endif
        float there = texelFetch(depthtex1, at, 0).r;
        if (there >= near && isWater(texelFetch(colortex2, at, 0))) { q = at; bent = there; break; }
        bend *= 0.5;
    }
    vec3 color = texelFetch(colortex0, q, 0).rgb;
    if (below) return color;
    vec3 ground = playerPos(q, bent), tint = material.rab, absorb = waterAbsorb(tint);
    thick = waterDepth(pos, n, ground, bent >= 1.0);
    bool lit = false;
    float share = 0.0; // of its light that comes from the sun
#if defined VOXELRT_DLSS && defined VOXELRT_RT
    vec4 found = coresReady != 0u && n.y > 0.5 ? uintBitsToFloat(mirrorWord(px / RT_STRIDE, 2)) : vec4(0.0);
    if (found.a != 0.0) { // a real ray went down there
        thick = abs(found.a);
        ground = pos + intoWater(normalize(pos), n) * thick;
        bent = depth = 0.9;
        color = found.rgb;
        share = float(mirrorWord(px / RT_STRIDE, 2).r & 255u) / 255.0;
        lit = true;
        vec4 view = gbufferModelView * vec4(ground, 1.0), clip = gbufferProjection * view;
        vec2 at = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
        if (found.a < 0.0 && clip.w > 0.0 && all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)))) { // the screen may know it. Not for blocks: enlarged, the noise there turns into stripes
            q = rayPixel(ivec2(at * size) / RT_STRIDE);
            float there = length(viewFromDepth((vec2(q) + 0.5) / size, texelFetch(depthtex1, q, 0).r));
            if (abs(there - length(view.xyz)) < 0.1 + 0.02 * there) {
                color = min(texelFetch(colortex0, q, 0).rgb, found.rgb * 3.0 + 0.1); // only one ray lit that pixel, a lucky one would flash
                lit = false;
            }
        }
    }
#endif
    if (bent < 1.0) color = (lit ? color * (share > 0.01 ? mix(1.0, focused(ground + cameraPosition, pos.y - ground.y), 0.8 * share * smoothstep(0.0, 0.8, thick) * smoothstep(0.0, 0.1, lightDir().y)) : 1.0)
        : mix(color, withCaustics(color, ground, max(pos.y - ground.y, 0.0), q), smoothstep(0.0, 0.8, thick) * 0.9)) * exp(-absorb * min(max(pos.y - ground.y, 0.0), thick));
    return color * exp(-absorb * thick) + 0.7 * waterScatter(tint, skyLight * skyLight * mix(0.4, 1.0, cloudShadow(pos))) * (1.0 - exp(-absorb * thick * 1.5));
}

// What is behind glass: bent where its surface is not flat, a little out of focus the further behind it is, and darker
vec3 moreGlass(vec3 pos, vec3 n, vec3 v, float len) { // what is left after the glass behind the first piece
    Glass g = lookInto(pos, v, n);
    vec3 o = toVoxel(pos);
    ivec3 cell = ivec3(floor(o - g.side * 0.05));
    bool dyes = g.whole && (texelFetch(faceTex, cell, 0).r & TINTED) != 0u; // a row of one colour is one thick piece, so start before it and take the first out again
    trace(g.whole ? o + g.side * (dyes ? 0.02 : -0.02) : o + v * (0.125 / max(-dot(v, g.side), 0.2) + 0.01), v, len, ivec3(-1), true);
    return dyes ? min(tint / max(voxelColor(lampWord(cell)), vec3(0.02)), vec3(1.0)) : tint;
}
vec3 throughGlass(ivec2 px, vec3 pos, vec3 n, float dist, vec3 dye) {
    vec3 a = abs(n), side = a.x > max(a.y, a.z) ? vec3(sign(n.x), 0.0, 0.0) : a.y > a.z ? vec3(0.0, sign(n.y), 0.0) : vec3(0.0, 0.0, sign(n.z));
    vec2 bend = (mat3(gbufferModelView) * (n - side * dot(n, side))).xy * -0.07 / (1.0 + dist * 0.15) * viewHeight;
    float behind = texelFetch(depthtex1, px, 0).r, thick = behind >= 1.0 ? 40.0 : length(playerPos(px, behind) - pos);
    vec3 more = mix(vec3(1.0), moreGlass(pos, n, pos / dist, behind >= 1.0 ? 1e9 : thick), 0.9);
    bend *= thick / (thick + 0.7); // what touches the glass is not moved
    float blur = viewHeight * 0.011 * thick / (thick + 3.0) / (1.0 + dist * 0.06), turn = dither(vec2(px) + 0.5) * 6.2831853;
    vec4 sum = vec4(0.0), found = vec4(0.0);
    vec3 most = vec3(0.0), second = vec3(0.0);
    bool rays = false, past = false; // past: the ray got out of the known world
    vec3 on = pos;
#if defined VOXELRT_DLSS && defined VOXELRT_RT
    if (coresReady != 0u && isEyeInWater == 0) {
        rays = true;
        Glass look = lookInto(pos, pos / dist, n);
        found = uintBitsToFloat(mirrorWord(px / RT_STRIDE, 2));
        past = found.a <= 0.0;
        on = look.way;
        vec3 end = found.a > look.len + 0.01 ? look.back + look.way * (found.a - look.len) : pos + look.into * found.a;
        vec4 seen = gbufferModelView * (found.a > 0.0 ? vec4(end, 1.0) : vec4(look.way, 0.0)), clip = gbufferProjection * seen;
        vec2 size = vec2(viewWidth, viewHeight), at = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
        bool shown = clip.w > 0.0 && all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)));
        if (shown) bend = at * size - (vec2(px) + 0.5);
        if (found.a > 0.0) {
            thick = found.a;
            if (shown) {
                ivec2 q = rayPixel(ivec2(at * size) / RT_STRIDE);
                float there = length(viewFromDepth((vec2(q) + 0.5) / size, texelFetch(depthtex1, q, 0).r));
                shown = isGlass(texelFetch(colortex2, q, 0)) && abs(there - length(seen.xyz)) < 0.4 + 0.04 * there; // ground seen at a low angle is much further away one pixel up
            }
            if (!shown) sum = vec4(found.rgb * 12.0, 12.0); // hidden from the camera, only the ray knows it
        }
    }
#endif
    for (int i = 0; i < 12 && sum.a < 12.0; i++) {
        float at = turn + float(i) * 2.3999632;
        ivec2 q = clamp(px + ivec2(bend + vec2(cos(at), sin(at)) * sqrt((float(i) + 0.5) / 12.0) * blur), ivec2(0), ivec2(viewWidth, viewHeight) - 1);
#ifdef SPARSE // only these pixels hold finished light
        q = shadedPixel(q);
#endif
        vec4 there = texelFetch(colortex2, q, 0);
        if (past) {
            float solid = texelFetch(depthtex1, q, 0).r;
            if (solid < 1.0 && all(lessThan(abs(playerPos(q, solid)), vec3(VOL) * 0.45))) continue;
        }
        if (isGlass(there) && !(rays && isPaint(there))) {
            vec3 c = min(texelFetch(colortex0, q, 0).rgb, vec3(20.0)) * more;
            sum += vec4(c, 1.0);
            if (lum(c) > lum(most)) {
                second = most;
                most = c;
            } else if (lum(c) > lum(second)) second = c;
        }
        else if (found.a > 0.0) sum += vec4(found.rgb, 1.0);
    }
    if (rays) sum.rgb += second - most; // one spark in the raw light would be smeared into a flickering blob
    vec3 seen = sum.a > 0.0 ? sum.rgb / sum.a : past ? skyView(on, 0.0) * more : texelFetch(colortex0, px, 0).rgb;
    if (found.a > 0.0) seen = clamp(seen, found.rgb * 0.8, found.rgb * 1.25); // DLSS cannot smooth what is behind glass. The light in the picture comes from single rays there, that of the ray through the glass from several and from what is remembered
    if (rays && isPaint(texelFetch(colortex2, px, 0))) seen = mix(seen, texelFetch(colortex0, px, 0).rgb, 0.3); // the frame and the streaks stay where they are, but faint
    float strong = 1.0 - min(dye.r, min(dye.g, dye.b)) / max(max(dye.r, max(dye.g, dye.b)), 1e-3); // orange times a blue sky is grey, but such glass should show its colour
    seen = mix(seen, vec3(lum(seen)) * 2.3, 0.5 * strong);
    return seen * mix(vec3(1.0), dye, 0.9) * exp(-0.46 / max(abs(dot(side, pos)) / dist, 0.35)); // more glass to pass at an angle
}

// How steep the waves in this pixel are: middle, and how far they spread around it. Waves smaller than a pixel only spread, waves that are larger do as much as they curve inside of it
vec2 steepness(vec3 pos, vec3 n, float dist, out vec3 spread) { // spread: xx, zz, xz
    vec2 p = pos.xz + cameraPosition.xz, along = normalize(pos.xz + 1e-4), across = vec2(-along.y, along.x);
    float px = 0.9 * dist * 2.0 * float(SHADE_STRIDE) / (gbufferProjection[1][1] * viewHeight), k = 0.55, size = 1.0, t = frameTimeCounter;
    vec2 foot = vec2(px / max(abs(pos.y) / dist, 0.02), px), slope = -n.xz / (abs(n.y) < 0.2 ? 0.2 : n.y);
    float gust = (0.55 + 0.9 * noise2(p * 0.035 + t * 0.06)) * 0.50;
    mat2 curve = mat2(0.0);
    spread = vec3(0.0);
    for (int i = 0; i < 30; i++) {
        bool fine = i >= 18; // the wind waves of waveSlope, then ripples that only the sun shows
        if (i == 18) { // ripples come in patches and never in straight rows
            k = 11.0;
            p += (vec2(noise2(p * 1.9 + t * 0.12), noise2(p * 1.9 + 31.0 - t * 0.10)) - 0.5) * 0.5;
        }
        float angle = fine ? float(i) * 2.399963 : 0.5 + 1.5 * sin(float(i) * 12.9898), high = fine ? 0.38 * pow(11.0 / k, 0.35) * (0.5 + gust) * pow(noise2(p * k * 0.16 + float(i) * 7.7), 2.0) : size / 11.6 * gust;
        high *= WAVES;
        vec2 dir = vec2(cos(angle), sin(angle));
        float x = dot(dir, p) * k + t * 0.55 * (fine ? 3.6 + 1.4 * sin(float(i) * 4.1) : sqrt(9.8 * k)) + float(i) * 2.4, h = exp(sin(x) - 1.0), d = h * cos(x), seen = k * dist * 0.0035;
        vec2 wide = k * foot * vec2(dot(dir, along), dot(dir, across));
        float left = exp(-0.5 * dot(wide, wide)), known = fine ? 0.0 : 1.0 / (1.0 + seen * seen); // known: n has this much of it already
        slope += dir * d * high * (left - known);
        curve += outerProduct(dir, dir) * (h * (cos(x) * cos(x) - sin(x)) * k * high * left);
        spread += vec3(dir * dir, dir.x * dir.y) * (0.1076 * high * high * (1.0 - left * left));
        p -= dir * d * 0.35 / k * (fine ? 0.3 : size);
        k *= fine ? 1.27 : 1.25;
        size *= 0.945;
    }
    vec2 a = curve * along * foot.x, b = curve * across * foot.y;
    spread += vec3(a * a + b * b, a.x * a.y + b.x * b.y) + vec3(3e-5, 3e-5, 0.0); // and the size of the sun
    return slope;
}
// Share of the surface that is as steep as h
float facing(vec3 h, vec2 slope, vec3 spread) {
    if (h.y < 0.05) return 0.0;
    vec2 d = -h.xz / h.y - slope;
    float det = max(spread.x * spread.y - spread.z * spread.z, 1e-12), far2 = (d.x * d.x * spread.y + d.y * d.y * spread.x - 2.0 * d.x * d.y * spread.z) / det;
    return far2 > 60.0 ? 0.0 : exp(-0.5 * far2) / (6.2831853 * sqrt(det) * h.y * h.y * h.y * h.y);
}
// Share of the sun or the moon that gets to the water at p. The further away what hides it, the softer the edge
float openWater(vec3 p, vec3 l, float turn) {
    vec3 side = normalize(vec3(-l.z, 0.0, l.x));
    float open = 0.0;
    for (int i = 0; i < ROUNDS(5); i++) if (!trace(p, normalize(l + side * ((float(i) + turn) / 5.0 - 0.5) * 0.10), 1e9, ivec3(-1), false).hit) open += 0.2;
    return open;
}
// The sun or the moon on the waves: sparks close by, further away a shimmering road up to the horizon
vec3 lightRoad(vec3 pos, vec3 n, float dist) {
    vec3 l = lightDir(), v = pos / dist, h = normalize(l - v), spread;
    if (length(h.xz) > 0.55 * h.y) return vec3(0.0); // no wave is that steep
    vec2 slope = steepness(pos, n, dist, spread);
    vec3 c = lightRadiance() * facing(h, slope, spread) * waterFresnel(max(dot(l, h), 0.0), false) / (4.0 * (0.8 * abs(v.y) + 0.10)) * mix(1.0, 2.2, smoothstep(0.15, 0.6, l.y)) * mix(2.0, 1.0, smoothstep(-0.05, 0.0, sunDir().y));
    c /= 1.0 + lum(c) * 0.05;
    if (lum(c) < 0.002) return vec3(0.0);
    c *= cloudShadow(pos) * (1.0 - skyRain) * (1.0 - skyRain); // rain clouds hide the sun itself
    return c * openWater(toVoxel(pos) + vec3(0.0, 0.02, 0.0), l, dither(gl_FragCoord.xy));
}
// The same from below: every wave bends its own small sun down to the eye, all together they dance around the place where still water would show it
vec3 sunFromBelow(vec3 pos, vec3 n, float dist) {
    vec3 l = lightDir(), v = pos / dist, h = 1.33 * v - l, spread;
    if (h.y < 0.05) return vec3(0.0);
    h = normalize(h);
    if (length(h.xz) > 0.55 * h.y) return vec3(0.0);
    vec2 slope = steepness(pos, n, dist, spread);
    float out_ = max(dot(l, h), 0.0), in_ = max(dot(v, h), 0.0), bent = 1.33 * in_ - out_;
    vec3 c = lightRadiance() * facing(h, slope, spread) * out_ * in_ / (max(v.y, 0.1) * max(bent * bent, 0.02)) * (1.0 - waterFresnel(in_, true)) * 0.40;
    c /= 1.0 + lum(c) * 0.04;
    if (lum(c) < 0.002) return vec3(0.0);
    c *= cloudShadow(pos) * (1.0 - skyRain) * (1.0 - skyRain); // rain clouds hide the sun itself
    return trace(toVoxel(pos) + vec3(0.0, 0.02, 0.0), l, 1e9, ivec3(-1), false).hit ? vec3(0.0) : c;
}

#ifdef REFLECTIONS
vec4 reflectionAt(ivec2 px, vec2 at, vec3 n, vec3 pos, float dist, vec4 material, bool water) {
#ifdef VOXELRT_DLSS
    vec4 c = texelFetch(colortex8, min(px / RT_STRIDE, textureSize(colortex8, 0) - 1), 0);
    return c.a > 0.0 ? c : vec4(isEyeInWater == 1 ? waterScatter(WATER_TINT, eyeSkyLight()) : skyRadiance(reflect(pos / dist, n)), 0.0);
#else
    return resolveReflection(px, at, n, pos, dist, water ? 0.0 : 1.0 - material.a);
#endif
}
#endif

void main() {
    airFrom = mix(10.0, 44.0, closedIn);
    ivec2 px = ivec2(gl_FragCoord.xy);
    outHistory = vec4(0.0);
#if defined REFLECTIONS && !defined VOXELRT_DLSS // every pixel goes on gathering what it mirrors
    vec4 m = texelFetch(colortex2, px, 0);
    float z = texelFetch(depthtex0, px, 0).r;
    if (z < 1.0 && m.g > 0.01 && (isEyeInWater == 0 || (isWater(m) && isEyeInWater == 1))) {
        vec3 p = playerPos(px, z);
        outHistory = reflectionAt(px, vec2(0.0), decodeNormal(texelFetch(colortex1, px, 0).xy), p, length(p), m, isWater(m));
    }
#endif
#ifdef SPARSE
    outColor = vec4(0.0);
    if (!fromCorner(px)) return; // they stay in the corner, whatever rebuilds the picture takes them from there
#endif
    uv = uvOf(px);
    vec3 color = texelFetch(colortex0, px, 0).rgb;
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 view = viewFromDepth(uv, depth);
    float dist = length(view);
    vec4 material = texelFetch(colortex2, px, 0), g = texelFetch(colortex1, px, 0);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz, n = decodeNormal(g.xy);
    indoors = underRoof(pos / dist, depth >= 1.0 ? 500.0 : dist);
    float f0 = material.g;
    bool water = depth < 1.0 && isWater(material);
    if (water) {
        color = throughWater(px, pos, n, material, g.w);
        if (cameraPosition.y > CLOUD_LOW) { // the water was drawn over clouds that are in front of it
            vec4 cloud = readLow(colortex10, depthtex1, px, texelFetch(depthtex1, px, 0).r, 1, false);
            color = color * cloud.a + cloud.rgb;
        }
        color = applyFog(color, pos / dist, dist);
        if (isEyeInWater == 1 && hasSkylight && abs(n.y) > 0.5) color += sunFromBelow(pos, n, dist) * SUN_GLITTER;
    } else if (depth < 1.0 && isGlass(material)) color = throughGlass(px, pos, n, dist, dyeOf(material));
    else if (isEyeInWater == 1 && depth >= 0.56 && depth < 1.0) color = withCaustics(color, pos, max(waterTop - pos.y, 0.0), px);
#ifdef REFLECTIONS
    if (depth < 1.0 && f0 > 0.01 && (isEyeInWater == 0 || (water && isEyeInWater == 1))) {
        vec4 mirrored = reflectionAt(px, -taaJitter(frameCounter) * 0.5 * vec2(viewWidth, viewHeight), n, pos, dist, material, water);
        float facing = min(abs(dot(n, pos / dist)), 1.0);
        vec3 fresnel = water ? vec3(waterFresnel(facing, isEyeInWater == 1)) : specularOf(material, ALBEDO(px), facing);
        fresnel *= (1.0 - smoothstep(0.65, 1.0, dist / far));
        color = color * (!water && isMetal(material) ? vec3(1.0) : 1.0 - fresnel) + mirrored.rgb * fresnel;
        if (water && isEyeInWater == 0 && hasSkylight && n.y > 0.5 && g.w > 0.5) color += lightRoad(pos, n, dist) * SUN_GLITTER * (1.0 - smoothstep(0.65, 1.0, dist / far));
    }
#endif
    if (depth < 1.0 && dist > far * 0.3 && isEyeInWater == 0 && isGlass(material)) { // what is behind it has its haze already, the glass itself needs it to vanish together with the wall
        vec3 dir = pos / dist, hazy = fadesIntoSky(dir, dist) ? intoSky(color, dir, dist, readLow(colortex10, depthtex1, px, texelFetch(depthtex1, px, 0).r, 1, false)) : applyFog(color, dir, dist);
        color = mix(color, hazy, smoothstep(0.3, 0.75, dist / far));
    }
    if (isEyeInWater == 1) {
        if (!water && depth >= 0.56 && depth < 1.0) color *= exp(-waterAbsorb(WATER_TINT) * (1.0 - g.w) * 10.0); // the light had to come down through the water first
        vec3 left = exp(-waterAbsorb(WATER_TINT) * min(dist, 200.0));
        if (hasSkylight) { // the light that the water itself sends on to the eye, brightest around the sun
            float s = max(dot(pos / dist, lightInWater()), 0.0), open = 1.0;
#ifdef LIGHT_SHAFTS // composite.fsh knows how much sun gets into the water along the way
            vec4 there = step(vec4(0.0, 5.0, 12.0, 23.0), vec4(dist)); // the stretches of STRETCH that this look goes through
            open = dot(clamp(readLow(colortex12, depthtex0, px, depth, 1, false) - 2.0, 0.0, 1.0), there) / dot(there, vec4(1.0));
#endif
            color += lightRadiance() * (WATER_TINT * WATER_TINT * vec3(0.7, 1.6, 1.0)) * (0.10 * pow(s, 10.0) + 0.40 * pow(s, 90.0) + 1.6 * pow(s, 700.0)) * smoothstep(0.05, 0.8, eyeSkyLight()) * smoothstep(0.0, 8.0, dist) * cloudShadow(pos) * (1.0 - skyRain) * open;
        }
        color = color * left + waterScatter(WATER_TINT, eyeSkyLight()) * mix(0.45, 1.5, pos.y / dist * 0.5 + 0.5) * (1.0 - left);
    }
    else if (isEyeInWater == 0 && hasSkylight && depth >= 0.56 && falling() > 0.0) { // rain hides the distance, and mist collects over low ground
        if (depth >= 1.0) { // the horizon drowns in it as well
            pos *= 170.0 * exp(-max(pos.y / dist, 0.0) * 7.0) / dist;
            dist = length(pos);
        }
        const float LOW = 62.0, THICK = 6.0; // shortcut: low means near sea level, valleys up in the mountains get none
        float rise = pos.y / THICK, down = exp(-max(cameraPosition.y - LOW, 0.0) / THICK);
        float mist = down * (abs(rise) > 1e-3 ? (1.0 - exp(-clamp(rise, -12.0, 12.0))) / rise : 1.0) * 0.048 * (0.20 + 1.3 * noise2((pos.xz + cameraPosition.xz) * 0.03 + frameTimeCounter * 0.05));
        float air = exp(-max(dist - max(14.0, indoors), 0.0) * (0.0026 + 0.0022 * thunderStrength + mist) * (0.65 + 0.7 * rainGust(pos.xz * 0.5 + cameraPosition.xz)) * falling() * smoothstep(0.1, 0.8, eyeSkyLight()));
        color = mix(skyRadiance(vec3(pos.x, 0.0, pos.z) / max(length(pos.xz), 1e-3)) * 0.50 + FLASH * flashNow() * 0.18, color, air);
    }
    if (isEyeInWater == 0 && depth >= 0.56) {
        float left = throughMist(pos / dist, depth >= 1.0 ? 1e9 : dist);
        if (left < 0.999) color = mix(mistColor(pos / dist), color, left);
    }
#ifdef LIGHT_SHAFTS
    if (isEyeInWater == 0) {
        vec4 low = readLow(colortex12, depthtex0, px, depth, closedIn > 0.0 ? 2 : 1, true);
        if (depth >= 0.56) color += lampAir(pos / dist, depth >= 1.0 ? 1e9 : dist) * low.a * mix(0.22, 1.0, closedIn);
        vec3 beam = low.rgb * SHAFTS * (1.0 - rainStrength) * lightRadiance();
        color += beam * mix(vec3(1.0), vec3(1.25, 0.97, 0.60) / (1.0 + 1.5 * lum(beam)), closedIn); // golden dust, not grey smoke in front of the wall
    }
    else color += readLow(colortex11, depthtex0, px, depth, 1, false).rgb * SHAFTS;
#endif
    if (isEyeInWater == 0) color += stareLight(pos / dist, depth >= 1.0 ? 1e9 : dist);
    if (isEyeInWater == 2) color = mix(vec3(1.2, 0.25, 0.03), color, exp(-dist * 1.5));
    if (isEyeInWater == 3) color = mix(vec3(0.6, 0.75, 0.9), color, exp(-dist * 1.5));
    color *= mix(1.0, exp(-dist * 0.35), max(blindness, darknessFactor));
    outColor = vec4(color, 1.0);
}