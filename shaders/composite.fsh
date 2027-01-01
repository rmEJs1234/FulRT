#version 430 compatibility
// Traces mirror reflections for water, glass, metal and polished blocks, and light shafts, at the ray render scale
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
#include "/lib/sky.glsl"
#include "/lib/weather.glsl"
#include "/lib/water.glsl"
#include "/lib/room.glsl"
#include "/lib/mist.glsl"
#include "/lib/portal.glsl"
#include "/lib/stare.glsl"
#include "/lib/glow.glsl"
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex11;
uniform sampler2D colortex12;
/* RENDERTARGETS: 8,11,12 */
layout(location = 0) out vec4 outRefl;    // rgb, a = distance to what is mirrored (0 = not a mirror)
layout(location = 1) out vec4 outShafts;  // in water: rgb. In air: strength, distance to the beam, distance to the surface, frames gathered
layout(location = 2) out vec4 outBeam;    // in air: the light of the beam, coloured by glass it came through

#include "/lib/memory.glsl"
#include "/lib/light.glsl"
#include "/lib/mirror.glsl"
#ifdef VOXELRT_RT
#include "/lib/mirrored.glsl"
#endif

#ifdef RASTER
#include "/lib/onscreen.glsl"
// What a mirror shows, as far as it is in the picture. a = how sure that is, way = how far away. Steps grow with the distance, the last one is halved until it fits
vec4 mirrorOnScreen(vec3 pos, vec3 r, out float way) {
    const int N = 36;
    float from = 0.10 + 0.006 * length(pos), grow = pow(far * 1.3 / from, 1.0 / float(N)), t = from * pow(grow, rand()), last = 0.0, gap;
    ivec2 q;
    way = 0.0;
    for (int i = 0; i < N; i++) {
        gap = behind(depthtex1, pos + r * t, q);
        if (gap > 0.0 && gap < (t - last) * 1.5 + 0.2 + 0.01 * t) {
            float lo = last, hi = t;
            for (int k = 0; k < 6; k++) {
                float mid = (lo + hi) * 0.5;
                if (behind(depthtex1, pos + r * mid, q) > 0.0) hi = mid; else lo = mid;
            }
            gap = behind(depthtex1, pos + r * hi, q);
            if (abs(gap) < 0.25 + 0.03 * hi) {
                way = hi;
                q = shadedPixel(q);
                vec2 at = uvOf(q), rim = smoothstep(vec2(0.0), vec2(0.05, 0.08), min(at, 1.0 - at));
                return vec4(capped(texelFetch(colortex0, q, 0).rgb, 20.0), rim.x * rim.y);
            }
        }
        last = t;
        t *= grow;
    }
    return vec4(0.0);
}
#endif

bool onScreen(vec3 p, out vec3 shown) {
    // Use the rendered pixel when the hit point is on screen: full texture detail for free
    vec4 view = gbufferModelView * vec4(p, 1.0);
    vec4 clip = gbufferProjection * view;
    vec2 hitUv = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
    if (clip.w > 0.0 && all(greaterThan(hitUv, vec2(0.0))) && all(lessThan(hitUv, vec2(1.0)))) {
#ifdef SPARSE // only these pixels hold finished light
        hitUv = (vec2(shadedPixel(ivec2(hitUv * vec2(viewWidth, viewHeight)))) + 0.5) / vec2(viewWidth, viewHeight);
#endif
        float seen = length(viewFromDepth(hitUv, textureLod(depthtex1, hitUv, 0.0).r));
        if (abs(seen - length(view.xyz)) < 0.1 + 0.02 * seen) {
            shown = textureLod(colortex0, hitUv, 0.0).rgb;
            return true;
        }
    }
    return false;
}

vec3 shadeHit(Hit h, float skyVis, vec3 way) {
    vec4 portal;
    if (portalSeen(h.data, fromVoxel(h.pos), h.normal, way, portal)) return portal.rgb;
    vec3 shown;
    if (h.texel.x >= 0 && onScreen(fromVoxel(h.pos), shown)) return shown; // the screen shows a mob from the other side
    vec3 light = sampleLights(h.pos, h.normal, 32u) + bouncedAt(h, skyVis) + sampleSun(h.pos, h.normal, skyVis) * cloudShadow(fromVoxel(h.pos)) + mix(0.004, 0.0001, closedIn) + nightVision * 0.4;
    vec3 albedo = hitAlbedo(h);
    return albedo * (light + glowSeen(h, albedo));
}

bool noDisc = false; // only a true mirror shows the sun as a disc. On waves it breaks up into sparks, see lightRoad in composite1.fsh, and in a puddle it would lie there like a ball
// What a mirror shows where nothing is in the way, and how far that is
bool behindRoom(vec3 p, float slack, out vec3 shown, out float gap) { // is something drawn at p, or up to slack in front of it
    vec4 view = gbufferModelView * vec4(p, 1.0), clip = gbufferProjection * view;
    vec2 at = (clip.xy / clip.w + taaJitter(frameCounter)) * 0.5 + 0.5;
    gap = -1.0;
    if (clip.w <= 0.0 || any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, vec2(1.0)))) return false;
    ivec2 q = shadedPixel(ivec2(at * vec2(viewWidth, viewHeight)));
    float depth = texelFetch(depthtex1, q, 0).r;
    if (depth >= 1.0) return false;
    gap = length(view.xyz) - length(viewFromDepth((vec2(q) + 0.5) / vec2(viewWidth, viewHeight), depth));
    if (gap < -slack * 0.25 || gap > slack) return false;
    vec2 rim = smoothstep(vec2(0.0), vec2(0.04, 0.10), min(at, 1.0 - at));
    shown = capped(texelFetch(colortex0, q, 0).rgb, 8.0);
    gap = rim.x * rim.y;
    return true;
}
// a = share of the sky that it hides, way = how far it is
// shortcut: what is not on the screen is missing, above all when looking down at the water
vec4 farAway(vec3 pos, vec3 r, float spread, out float way) {
    const int N = 18;
    vec3 leave = (sign(r) * vec3(VOL / 2) - pos) / (abs(r) + 1e-5) * sign(r), shown;
    float from = any(greaterThan(abs(pos), vec3(VOL / 2))) ? 2.0 + 0.03 * length(pos) : max(min(leave.x, min(leave.y, leave.z)) - 6.0, 1.0), grow = pow(max(far * 1.2 / from, 1.01), 1.0 / float(N)), jitter = rand(), gap;
    vec4 sum = vec4(0.0);
    way = 0.0;
    for (int tilt = 0; tilt < (spread > 0.0 ? 3 : 1) && way == 0.0; tilt++) { // waves too small to see also mirror what is a little lower
        vec3 d = normalize(r - vec3(0.0, spread * float(tilt), 0.0));
        float t = from * pow(grow, jitter);
        for (int i = 0; i < N; i++) {
            if (behindRoom(pos + d * t, t * (grow - 1.0) * 1.5 + 1.0, shown, gap)) { way = t; break; }
            t *= grow;
        }
    }
    if (way == 0.0) return sum;
    int taps = spread > 0.0 ? 7 : 1;
    for (int i = 0; i < taps; i++) { // and draw lights out into long streaks
        float s = taps == 1 ? 0.0 : (float(i) + jitter) / float(taps) * 2.0 - 1.0;
        if (behindRoom(pos + normalize(r + vec3(0.0, s * spread * 1.6, 0.0)) * way, way * 0.2 + 2.0, shown, gap)) sum += vec4(shown, 1.0) * gap;
    }
    return sum / float(taps);
}
vec4 beyond(vec3 r, vec3 pos, float skyVis, float a, bool fromBelow) {
    if (fromBelow) return vec4(vec3(0.0), 60.0);
    else if (r.y < 0.0 && a > 0.0025) return vec4(skyRadiance(vec3(r.x, 0.0, r.z)) * 0.3 * skyVis, 500.0);
    else {
        r = normalize(vec3(r.x, abs(r.y) + 0.001, r.z));
        vec4 cloud = marchClouds(r, 1e9, rand(), 9);
        cloud.rgb += flashInClouds(r) * (1.0 - cloud.a) + aurora(r, rand(), 6) * cloud.a + (a > 0.0025 ? vec3(0.0) : boltView(pos, r, 1e9));
        return vec4((skyView(r, a > 0.0025 || noDisc ? 0.0 : 12.0) * cloud.a + cloud.rgb) * skyVis, 500.0);
    }
}

vec4 withFar(vec4 sky, vec3 pos, vec3 r, bool fromBelow, bool water) {
    if (fromBelow || r.y > 0.8 || (!water && length(pos) > 128.0)) return sky; // far windows caught slanted streaks of whatever stood next to them
    float way;
    vec4 land = farAway(pos, r, water ? 0.035 : 0.0, way);
    return vec4(sky.rgb * (1.0 - land.a) + land.rgb, land.a > 0.5 ? way : sky.a);
}

// Sunlight scattered by water on the way to the camera: broad curtains of light that fill the whole sea.
// Whatever is in the water or above it leaves a gap in them. Four stretches of the view gather over time how much sun gets there, so that
// a few rays are enough. Kept with 2 added, that tells it from what the air leaves in the same place
vec4 sane(vec4 v) { return dot(abs(v), vec4(1.0)) < 1e6 ? v : vec4(0.0); } // also nothing for a NaN
const float STRETCH[5] = float[5](0.0, 5.0, 12.0, 23.0, 40.0);
vec2 lastFrame(vec3 at) { // where on the screen something was, from the middle of the pixel
    vec4 now = gbufferProjection * (gbufferModelView * vec4(at, 1.0)), was = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(at + cameraPosition - previousCameraPosition, 1.0));
    return was.w > 0.0 ? gl_FragCoord.xy / vec2(textureSize(colortex11, 0)) + (was.xy / was.w - now.xy / now.w) * 0.5 : vec2(-1.0);
}
vec4 sunInWater(vec3 dir, float dist) {
    vec3 l = lightInWater();
    vec4 seen;
    vec2 off = (vec2(rand(), rand()) - 0.5) * 2.0 / vec2(textureSize(colortex11, 0));
    for (int i = 0; i < ROUNDS(4); i++) {
        float to = min(STRETCH[i + 1], dist), old = texture(colortex12, clamp(lastFrame(dir * mix(STRETCH[i], STRETCH[i + 1], 0.5)) + off, 0.0, 1.0))[i] - 2.0;
        bool known = old > -0.01 && old < 1.01;
        if (!known) old = 1.0;
        if (to > STRETCH[i]) {
            vec3 o = toVoxel(dir * mix(STRETCH[i], to, rand()));
            float up = max(toVoxel(vec3(0.0, waterTop, 0.0)).y - o.y, 0.0) / l.y;
            bool dark = false;
            for (int leg = 0; leg < ROUNDS(2) && !dark; leg++) dark = trace(leg == 0 ? o : o + l * (up + 0.02), leg == 0 ? l : lightDir(), leg == 0 ? up : 1e9, ivec3(-1), false).hit; // up to the surface, then to the sun
            old = mix(old, dark ? 0.0 : 1.0, known ? 0.06 : 1.0);
        }
        seen[i] = old;
    }
    return seen;
}
// Share of the glow around lamps that nothing keeps away from this view, gathered over time. gathered = how much of the past counts
float lampsSeen(vec3 dir, float dist, out float gathered) {
    float len = min(dist, 64.0), total = 0.0, most = 0.0, at = 8.0, b, a, bOf = 0.0, aOf = 1.0, sum = 0.0;
    vec2 span, spanOf = vec2(0.0);
    uint lamp = 0u;
    vec3 moved = cameraPosition - previousCameraPosition;
    gathered = 0.0;
    for (uint i = 0u; i < min(glowCount, MAX_GLOWS); i++) {
        float w = airOf(glows[i].place, dir, len, b, span, a) * lum(glows[i].light);
        total += w;
        if (w > most) { most = w; at = clamp(b, 1.0, len); }
        if (w > 0.0 && rand() * total <= w) { lamp = glows[i].lamp; spanOf = span; bOf = b; aOf = a; }
    }
    float wall = min(length(dir * dist + moved), 96.0), old = 1.0;
    vec2 uv = lastFrame(dir * at), off = (vec2(rand(), rand()) - 0.5) * 2.0 / vec2(textureSize(colortex11, 0));
    if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) for (int i = 0; i < 2 && gathered == 0.0; i++) {
        vec4 s = sane(texture(colortex11, uv + (i == 0 ? off : vec2(0.0))));
        if (s.a > 0.0 && abs(s.b - wall) < 0.4 + 0.2 * wall) {
            gathered = min(s.a, 31.0 / (1.0 + 20.0 * length(moved)));
            old = clamp(sane(texture(colortex12, uv + (i == 0 ? off : vec2(0.0)))).a, 0.0, 1.5);
        }
    }
    if (total < 1e-3) return old;
    int n = gathered < 4.0 ? 4 : 1;
    ivec3 cell = ivec3(lamp & 255u, (lamp >> 8) & 127u, (lamp >> 15) & 255u);
    uint word = lampWord(cell);
    for (int i = 0; i < n; i++) { // most rays start where most of the light is
        vec3 p = toVoxel(dir * clamp(bOf + aOf * tan(mix(spanOf.x, spanOf.y, rand())), 0.0, len)), d = towardsLamp(cell, lamp, word, p, vec3(0.0, 1.0, 0.0));
        float far = length(d);
#ifdef RASTER // is the lamp itself hidden from the camera
        ivec2 q;
        bool dark = behind(depthtex0, fromVoxel(p + d), q) > 0.9;
#else
        bool dark = lampDark(p, d / far, far, cell, lamp, word);
#endif
        if (!dark) sum += lum(tint) * (isLantern(lamp) ? lanternShape(-d) : isStove(lamp, word) ? stoveLobe(word, -d) : 1.0); // shortcut: glass around a lamp only dims its glow, a colour would need two more numbers kept per pixel
    }
    return mix(old, sum / float(n), 1.0 / (gathered + 1.0));
}
vec3 waterShafts(vec3 dir, float dist, vec4 seen) {
    const int N = 14;
    float reach = min(dist, 40.0), jitter = dither(gl_FragCoord.xy);
    vec3 absorb = waterAbsorb(WATER_TINT), sum = vec3(0.0), l = lightInWater();
    float depth = (1.0 - eyeSkyLight()) * 15.0; // skylight drops one level per block of water
    float along = smoothstep(0.80, 0.99, abs(dot(dir, l))); // looking along the beams they would all seem to come out of one point
    for (int i = 0; i < N; i++) {
        float t = reach * (float(i) + jitter) / float(N);
        vec3 p = dir * t;
        vec2 q = alongLight(p + cameraPosition);
        float beam = pow(caustic(q * 0.30), 0.8) * (0.35 + 1.3 * noise2(q * 0.11 + frameTimeCounter * 0.03));
        float left = 1.0; // of the sun, between the middles of the stretches
        for (int k = 0; k < 4; k++) left = k == 0 ? seen[0] : mix(left, seen[k], clamp((t - 0.5 * (STRETCH[k - 1] + STRETCH[k])) / (0.5 * (STRETCH[k + 1] - STRETCH[k - 1])), 0.0, 1.0));
        sum += left * mix(beam, 0.8, along) * exp(-absorb * (t + max(depth - p.y, 0.0)));
    }
    return sum / float(N) * reach * lightRadiance() * cloudShadow(dir * reach * 0.3) * smoothstep(0.05, 0.45, eyeSkyLight())
        * (min(phase(dot(dir, l), 0.25), 1.2) + 0.45) * waterBody(WATER_TINT) * 0.15;
}

// The same for air. A few samples a frame are far too noisy for a thin beam, so they are averaged over the last 48
// frames, each frame continuing one evenly spread sequence instead of drawing new random numbers.
vec4 airShafts(vec3 dir, float dist) {
    // Air in rooms and caves is dusty, so sun coming through a hole shows as a beam
    float dust = closedIn, c = dot(dir, lightDir());
    bool rest = dust <= 0.0 && (hash(uint(gl_FragCoord.x) + hash(uint(gl_FragCoord.y) + hash(uint(frameCounter)))) & 1u) == 1u && sane(texelFetch(colortex11, ivec2(gl_FragCoord.xy), 0)).a > 0.0; // in the open half of the pixels rest, by chance: in turns, a moving picture would skip the same spot every time
    int n = dust > 0.0 ? 8 : rest ? 0 : 1;
    if (dust > 0.0) { // most of a cave never sees the sun: where no beam showed for a while, one ray a frame keeps watch
        ivec2 q = ivec2(gl_FragCoord.xy), last = textureSize(colortex11, 0) - 1;
        bool dark = true;
        for (int i = 0; i < 5 && dark; i++) {
            vec4 s = texelFetch(colortex11, clamp(q + ivec2[5](ivec2(0), ivec2(6, 2), ivec2(-2, 6), ivec2(-6, -2), ivec2(2, -6))[i], ivec2(0), last), 0);
            dark = s.a >= 8.0 && s.r < 1e-6;
        }
        if (dark) n = 1;
    }
    float reach = min(dist, mix(96.0, 48.0, dust));
    float open = (4.0 - 4.0 * exp(-phase(c, 0.65) * 0.25) + 0.15) * mix(0.0003, 0.0010, smoothstep(0.45, 0.10, sunDir().y) * smoothstep(-0.02, 0.04, sunDir().y)) * (1.0 + 2.5 * morningMist() * mistAtEye()); // sunbeams between trees show best in fog
    float closed = (min(phase(c, 0.5), 3.0) * 0.5 + 0.5) * 0.120 * dust;
    uint seed = hash(uint(gl_FragCoord.x) + hash(uint(gl_FragCoord.y)));
    vec4 start = vec4(seed & 255u, (seed >> 8) & 255u, (seed >> 16) & 255u, seed >> 24) / 256.0;
    float jitter = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))) + 0.6180340 * float(frameCounter % 1024));
    bool body = false;
    float sum = 0.0, far = 0.0;
    vec3 beams = vec3(0.0), sunlight = lightRadiance();
    for (int i = 0; i < n; i++) {
        float x = (float(i) + jitter) / float(n), t = reach * (dust > 0.0 ? x * x : x), w = (dust > 0.0 ? 2.0 * x : 1.0) / float(n);
        vec3 p = dir * t, o = toVoxel(p), to = lightDir();
        vec2 u = fract(start.xy + float((frameCounter % 1024) * n + i) * vec2(0.7548777, 0.5698403));
        if (dust > 0.0) { // soft edges, wider further from the hole
            float z = u.x * 2.0 - 1.0, a = 6.2831853 * u.y;
            to = normalize(to + vec3(sqrt(1.0 - z * z) * vec2(cos(a), sin(a)), z) * 0.03);
        }
        Hit block = trace(o, to, 1e9, ivec3(-1), dust <= 0.0);
        body = body || (block.hit && block.texel.x < 0);
        if (block.hit) continue; // players and mobs stand in the beams of a room
        float air = open;
        vec3 dye = min(tint.r, min(tint.g, tint.b)) > 0.99 ? vec3(1.0) : min(dyed(sunlight) / max(sunlight, vec3(1e-4)), vec3(4.0)) * 0.7; // before the next trace() sets it again
        if (dust > 0.0) {
            // Only air under a roof is dusty. Looking up away from the sun sees that roof even from right below the hole
            vec3 l = lightDir();
            Hit roof = trace(o, normalize(vec3(-l.x, max(abs(l.y), 0.5), -l.z)), 1e9, ivec3(-1), true);
            if (roof.hit && !isLeafBlock(roof)) air += closed * min(t * 0.25, 1.0) * exp(-t * 0.03 - length(roof.pos - o) * 0.10); // no glare from a beam right at the eye
        }
        air *= cloudShadow(p) * w * reach;
        beams += air * dye;
        air *= max(dye.r, max(dye.g, dye.b));
        sum += air;
        far += air * t;
    }
    if (!(sum + far + dot(beams, vec3(1.0)) < 1e6)) { sum = far = 0.0; beams = vec3(0.0); }
    vec4 old = sane(texelFetch(colortex11, ivec2(gl_FragCoord.xy), 0));
    far = sum > 0.0 ? max(far / sum, 3.0) : old.a > 0.0 ? old.g : reach * 0.5;
    // Follow the beam itself, not the wall behind it
    vec3 oldBeams = vec3(0.0), beam = dir * (old.a > 0.0 ? old.g : far), moved = cameraPosition - previousCameraPosition;
    vec4 now = gbufferProjection * (gbufferModelView * vec4(beam, 1.0)), was = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(beam + moved, 1.0));
    vec2 uv = gl_FragCoord.xy / vec2(textureSize(colortex11, 0)) + (was.xy / was.w - now.xy / now.w) * 0.5;
    float wall = min(length(dir * dist + moved), 96.0), gathered = 0.0;
    if (was.w > 0.0 && all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) {
        // Reading the past a little off centre each time slowly smooths out what grain is left
        vec2 off = (fract(start.zw + float(frameCounter % 1024) * vec2(0.7548777, 0.5698403)) - 0.5) * 2.0 / vec2(textureSize(colortex11, 0));
        for (int i = dust > 0.0 ? 0 : 1; i < 2 && gathered == 0.0; i++) {
            old = sane(texture(colortex11, uv + (i == 0 ? off : vec2(0.0))));
            oldBeams = sane(texture(colortex12, uv + (i == 0 ? off : vec2(0.0)))).rgb;
            if (old.a > 0.0 && abs(old.b - wall) < 0.4 + 0.2 * wall) gathered = min(old.a, (body ? 11.0 : 47.0) / (1.0 + 60.0 * length(moved))); // while walking, beams slide past each other and would smear
        }
    }
    outBeam.rgb = rest ? gathered > 0.0 ? oldBeams : sane(texelFetch(colortex12, ivec2(gl_FragCoord.xy), 0)).rgb : mix(oldBeams, beams, 1.0 / (gathered + 1.0));
    if (rest) return gathered > 0.0 ? vec4(old.rg, min(dist, 96.0), gathered) : vec4(sane(texelFetch(colortex11, ivec2(gl_FragCoord.xy), 0)).rg, min(dist, 96.0), 1.0); // new in the picture: what was at this spot will do until the next frame
    return vec4(mix(old.rg, vec2(sum, far), 1.0 / (gathered + 1.0)), min(dist, 96.0), gathered + 1.0);
}

void main() {
    ivec2 px = rayPixel(ivec2(gl_FragCoord.xy));
    outRefl = vec4(0.0);
    outShafts = outBeam = vec4(0.0);
#ifdef LIGHT_SHAFTS
    if (isEyeInWater < 2) {
        bool air = isEyeInWater == 0;
        ivec2 at = air ? centerPixel(ivec2(gl_FragCoord.xy)) : px; // air is gathered over time, so it must not wander
        vec3 eye = viewFromDepth((vec2(at) + 0.5) / vec2(viewWidth, viewHeight), texelFetch(depthtex0, at, 0).r);
        vec3 dir = mat3(gbufferModelViewInverse) * normalize(eye);
        initRng(ivec2(gl_FragCoord.xy));
        if (air) {
            float gathered, left = lampsSeen(dir, length(eye), gathered);
            outShafts = hasSkylight ? airShafts(dir, length(eye)) : vec4(0.0, 0.0, min(length(eye), 96.0), gathered + 1.0);
            outBeam.a = left;
        } else if (hasSkylight) {
            vec4 seen = sunInWater(dir, length(eye));
            outShafts.rgb = waterShafts(dir, length(eye), seen);
            outBeam = seen + 2.0;
        }
    }
#endif
#ifdef REFLECTIONS
    float depth = texelFetch(depthtex0, px, 0).r;
    vec4 material = texelFetch(colortex2, px, 0);
    bool fromBelow = isEyeInWater == 1 && isWater(material);
    if (depth >= 1.0 || material.g <= 0.01 || (isEyeInWater != 0 && !fromBelow)) return;
    initRng(px);
    vec4 g = texelFetch(colortex1, px, 0);
    vec3 n = decodeNormal(g.xy);
    vec3 pos = (gbufferModelViewInverse * vec4(viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth), 1.0)).xyz;
    vec3 v = normalize(pos);
    if (dot(n, v) > 0.0) n = -n;
    if (fromBelow && waterFresnel(abs(dot(n, v)), true) < 0.02 + 1e-3) return; // looking straight out, nothing worth a ray
    noDisc = material.g < 0.5;
    float a = isWater(material) ? 0.0 : (1.0 - material.a) * (1.0 - material.a);
    float skyVis = hasSkylight ? smoothstep(0.0, 0.2, g.w) : 1.0;
    vec3 o = toVoxel(pos) + n * 0.01;
    bool traced = false;
#ifdef VOXELRT_RT
    if (coresReady != 0u) {
        ivec2 low = ivec2(gl_FragCoord.xy);
        uvec4 b = mirrorWord(low, 1);
        if (b.w == 0u) return;
        outRefl = uintBitsToFloat(mirrorWord(low, 0));
        vec2 last = unpackHalf2x16(b.y);
        vec3 through = vec3(unpackHalf2x16(b.x), last.x), way = decodeNormal(unpackUnorm2x16(b.z));
        if (b.w == 2u || b.w == 4u) {
            vec4 sky = beyond(way, pos, b.w == 4u ? 1.0 : skyVis, last.y > 0.5 ? 1.0 : 0.0, fromBelow);
            if (outRefl.a <= 0.0) sky = withFar(sky, pos, way, fromBelow, isWater(material));
            outRefl = vec4(outRefl.rgb + sky.rgb * through, outRefl.a > 0.0 ? outRefl.a : sky.a);
        }
        traced = true;
    }
#endif
#ifdef RASTER
    vec3 r = mirrorDir(v, n, a), fill;
    float way;
    vec4 seen = mirrorOnScreen(pos + n * 0.02, r, way), sky = beyond(r, pos, skyVis, a, fromBelow);
    float inside = fromBelow ? 0.0 : max(closedIn, smoothstep(0.0, -0.08, r.y)); // there is no sky below
    if (hasSkylight && !fromBelow && !isWater(material)) for (int i = 0; i < 8 && inside < 1.0; i++) { // the way goes on under a roof, so it ends in the room
        vec3 q = pos + cameraPosition + r * (1.0 + float(i * i) * 0.6);
        if (q.y + 0.5 < float(landHeight(landAt(ivec2(floor(q.xz)))))) inside = 1.0;
    }
    if (inside > 0.0) { // off the screen a room shows about as much light as falls on the mirror
        vec3 room = (lampsAround(pos, n, g.z, false, fill) + fill) * 0.3 + (skyFill(vec3(0.0, 1.0, 0.0)) * 0.4 + lightRadiance() * max(lightDir().y, 0.0) * vec3(0.20, 0.135, 0.075)) * g.w;
        sky = vec4(mix(sky.rgb, room, inside), mix(sky.a, 4.0, inside));
    }
    outRefl = vec4(mix(sky.rgb, seen.rgb, seen.a), seen.a > 0.5 ? way : sky.a);
    traced = true;
#endif
    if (!traced) {
        vec3 r = mirrorDir(v, n, a);
        Hit h;
        vec3 glass = vec3(1.0), from = o; // the rays for its light set tint again
        float first = 0.0;
        for (int k = 0; k < 8; k++) {
            h = look(from, r, 1e9, k == 0 && depth < 0.56, true);
            glass *= tint;
            if (k == 0) first = length(h.pos - o) + 0.01;
            if (k == 7 || !h.hit || h.texel.x < 0 || (texelFetch(faceTex, ivec3(floor(h.pos - h.normal * 0.01)), 0).r & SHINY) != SHINY) break;
            r = reflect(r, h.normal); // a mirror in a mirror
            from = h.pos + h.normal * 0.005;
        }
        skyVis = skyAtEnd(skyVis, from, r, h);
        float gone = h.hit ? edgeAmount(length(fromVoxel(h.pos))) : 1.0; // what the camera sees no more is gone in mirrors too
        outRefl = gone < 1.0 ? vec4(shadeHit(h, skyVis, r), first) : vec4(0.0);
        if (gone > 0.0) {
            vec4 sky = beyond(r, pos, skyVis, a, fromBelow);
            if (!h.hit && from == o) sky = withFar(sky, pos, r, fromBelow, isWater(material));
            outRefl = h.hit ? vec4(mix(outRefl.rgb, sky.rgb, gone), first) : sky;
        }
        outRefl.rgb *= glass;
    }
    if (a > 0.0025) outRefl.rgb = capped(outRefl.rgb, 5.0); // one lucky ray must not make a spark
    if (fromBelow) {
        vec3 left = exp(-waterAbsorb(WATER_TINT) * outRefl.a);
        outRefl.rgb = outRefl.rgb * left + waterScatter(WATER_TINT, eyeSkyLight()) * (1.0 - left);
    }
#endif
}