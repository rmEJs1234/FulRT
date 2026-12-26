#version 430 compatibility
// Path traces indirect + block light, and one shadow ray towards the sun, at the ray render scale
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
#include "/lib/sky.glsl"
#include "/lib/memory.glsl"
#include "/lib/room.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
/*
const int colortex0Format = RGBA16F;
const int colortex1Format = RGBA16;
const int colortex2Format = RGBA8;
const int colortex3Format = RGBA16F;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA16F;
const int colortex8Format = RGBA16F;
const int colortex9Format = RGBA16F;
const int colortex10Format = RGBA16F;
const int colortex11Format = RGBA16F;
const int colortex12Format = RGBA16F;
*/
const bool colortex3Clear = false;
const bool colortex4Clear = false;
const bool colortex7Clear = false;
const bool colortex9Clear = false;
const bool colortex11Clear = false;
const bool colortex12Clear = false;
const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
/* RENDERTARGETS: 6 */
uniform vec3 relativeEyePosition; // player to camera, not zero in third person
layout(location = 0) out vec4 outLight;    // rgb light, a = 0 for sky, else 1 + sun visibility

// Sunlit things light up what is next to them, stronger and more colourful than real
vec3 sunTint(vec3 albedo) { return min(max(mix(vec3(lum(albedo)), albedo, 1.35), 0.0) / max(albedo, vec3(0.004)), vec3(1.8)); }

// Light that comes to a surface over one more bounce or several, through = what of it will reach the eye
vec3 laterBounces(vec3 o, vec3 n, float skyVis, vec3 seen) {
    vec3 total = vec3(0.0), through = vec3(1.0);
    for (int b = 1; b < RT_BOUNCES; b++) {
        // the darker the light has become, the fewer rays follow it, and those count for more
        vec3 left = seen * through;
        float go = clamp(max(left.r, max(left.g, left.b)), 0.12, 0.6);
        if (rand() > go) break;
        through /= go;
        vec3 dir = cosineDir(n);
        Hit h = trace(o, dir, 64.0, ivec3(-1), false);
        through *= tint;
        if (!h.hit) return total + through * skyFill(dir) * (dir.y < 0.0 ? 0.45 : 1.3) * skyVis;
        if (isLava(h.data)) return total + through * emittedLight(h.data);
        vec3 albedo = hitAlbedo(h);
        through *= albedo;
        o = h.pos;
        n = h.normal;
        int slot = h.texel.x >= 0 ? recall(o, n, skyVis > 0.5) : -1;
        if (slot >= 0 && memory[slot].count >= TRUSTED) { // what is remembered came over all bounces before it, so light goes on for ever
            vec4 light = vec4(unpackHalf2x16(memory[slot].rg), unpackHalf2x16(memory[slot].bs));
            return total + through * (lightRadiance() * light.a * skyVis * BOUNCE_LIGHT * sunTint(albedo) + light.rgb);
        }
        total += through * ((skyVis > 0.0 ? sampleSun(o, n) * skyVis * BOUNCE_LIGHT * sunTint(albedo) : vec3(0.0)) + sampleLights(o, n, 12u));
    }
    return total;
}

vec3 tracePath(vec3 o, vec3 n, float skyVis, float open, bool hand) {
    vec3 total = sampleLights(o, n, 32u), dir = cosineDir(n);
    Hit h = trace(o, dir, 64.0, ivec3(-1), hand);
    vec3 through = tint;
    if (!h.hit) return min(total + through * skyFill(dir) * (dir.y < 0.0 ? 0.45 : 1.3) * skyVis, vec3(12.0));
    if (isLava(h.data)) return min(total + through * emittedLight(h.data), vec3(12.0));
    // Corners in the open are not as dark as two bounces make them. In a room with a hole in the roof the skylight level is
    // high as well, so a ray has to find the sky from there, or every edge of the room glows. Outside, full skylight is proof enough
    float fill = 0.75 * open * open * smoothstep(6.0, 0.0, length(h.pos - o));
    if (fill > 0.01) {
        vec3 glass = tint; // trace() sets it again
        bool sky = (closedIn <= 0.0 && open > 0.97) || !trace(h.pos, normalize(h.normal + vec3(0.0, 1.2, 0.0) + randomSphere() * 0.9), 48.0, ivec3(-1), true).hit;
        total += glass * skyFill(vec3(dir.x, abs(dir.y), dir.z)) * fill * (sky ? 1.0 : 0.35 * (1.0 - closedIn));
    }
    vec3 albedo = hitAlbedo(h), radiance = lightRadiance();
    through *= albedo;
    vec4 light; // rgb from everywhere else, a = share of the sun
    int slot = h.texel.x >= 0 ? recall(h.pos, h.normal, skyVis > 0.5) : -1; // mobs move on
    if (slot >= 0 && memory[slot].count >= TRUSTED && rand() > 0.2) light = vec4(unpackHalf2x16(memory[slot].rg), unpackHalf2x16(memory[slot].bs));
    else {
        light = vec4(0.0);
        if (skyVis > 0.0 && radiance.x > 0.0) {
            vec3 sun = sampleSun(h.pos, h.normal), share = sun / max(radiance, vec3(1e-6));
            light.a = min(share.r, min(share.g, share.b));
            light.rgb = (sun - radiance * light.a) * skyVis * BOUNCE_LIGHT; // what coloured glass added
        }
        light.rgb += sampleLights(h.pos, h.normal, 12u) + laterBounces(h.pos, h.normal, skyVis, through);
        if (slot >= 0 && !any(isnan(light))) remember(slot, light);
    }
    total += through * (radiance * light.a * skyVis * BOUNCE_LIGHT * sunTint(albedo) + light.rgb);
    return min(total, vec3(12.0));
}


// In first person nobody sees the own body, so the ground it stands on must not be pitch black. Light from around passes
// through it there, its shadows from the sun and from lamps stay
bool underOwnFeet(vec3 pos, vec3 n) {
    return n.y > 0.5 && dot(relativeEyePosition, relativeEyePosition) < 0.25 && pos.y < -0.3 && pos.y > -2.2 && rand() < smoothstep(1.1, 0.5, length(pos.xz));
}

void main() {
    ivec2 px = rayPixel(ivec2(gl_FragCoord.xy));
    outLight = vec4(0.0);
    float depth = texelFetch(depthtex0, px, 0).r;
    if (depth >= 1.0) return;
    vec4 g = texelFetch(colortex1, px, 0);
    vec3 n = decodeNormal(g.xy);
    vec2 lm = g.zw;
    vec3 view = viewFromDepth((vec2(px) + 0.5) / vec2(viewWidth, viewHeight), depth);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
    float dist = length(view);
    initRng(px);

    // Outside the volume (or fading towards its edge) fall back to vanilla light levels
    vec3 a = abs(pos) / vec3(VOL / 2);
    float edge = smoothstep(0.85, 0.97, max(a.x, max(a.y, a.z)));
    // Sky seen from places without skylight is just geometry missing from the volume
    float skyVis = hasSkylight ? smoothstep(0.0, 0.2, lm.y) : 1.0;
    vec3 light = vec3(0.0);
    vec3 o = toVoxel(pos) + n * (0.01 + dist * 0.0005);
    float sun = 0.0;
    vec3 stained = vec3(0.0);
    bool leaf = isLeaf(texelFetch(colortex2, px, 0)), behind = dot(n, lightDir()) <= 0.0;
    if (hasSkylight && lm.y > 0.01 && (!behind || leaf)) { // deep in a cave there is no sun, a chunk that is not loaded yet must not let it in
        vec3 l = normalize(lightDir() + randomSphere() * SUN_SOFTNESS);
        // Past the traced volume skylight is the only hint left
        sun = max(a.x, max(a.y, a.z)) > 0.97 ? smoothstep(0.85, 0.95, lm.y)
            : trace(behind ? toVoxel(pos) + l * 1.1 : o, l, 1e9, ivec3(-1), depth < 0.56).hit ? 0.0 : 1.0;
        // Only one number per pixel is kept for the sun, so what glass adds in colour travels with the other light
        float least = min(tint.r, min(tint.g, tint.b));
        if (sun > 0.0 && least < 0.99) {
            sun *= least;
            stained = max(dyed(lightRadiance()) - lightRadiance() * least, vec3(0.0)) * max(dot(n, lightDir()), 0.0) * cloudShadow(pos);
        }
    }
    if (edge < 1.0) {
        for (int i = 0; i < RT_SPP; i++) light += tracePath(o, n, skyVis, hasSkylight ? lm.y : 0.0, depth < 0.56 || underOwnFeet(pos, n));
        light /= float(RT_SPP);
    }
    vec3 vanilla = skyRadiance(vec3(0.0, 1.0, 0.0)) * (hasSkylight ? lm.y * lm.y * 0.8 : 1.0)
        + vec3(1.0, 0.65, 0.35) * pow(lm.x, 4.0) * 1.5;
    light = mix(light, vanilla, edge) + stained;
    if (any(isnan(light)) || any(isinf(light))) light = vec3(0.0);
    outLight = vec4(light, 1.0 + sun);
}
