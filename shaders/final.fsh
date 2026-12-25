#version 430 compatibility
// Falling rain, bloom, exposure and film curve
#include "/lib/common.glsl"
#include "/lib/trace.glsl"
#include "/lib/sky.glsl"
uniform sampler2D depthtex0;
uniform sampler2D colortex1;
uniform sampler2D colortex0;
in vec2 uv;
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

// Rain as thin streaks on cylinders around the camera, stopped by roofs and everything nearer than the drop.
// Drawn here, after upscaling, because nothing before knows how fast a drop moves.
// shortcut: it rains or not by the biome the camera is in, a biome border cannot have rain on one side only
float rainStreaks(vec3 dir, float dist) {
    float flatness = length(dir.xz), left = 1.0, radius = 1.6;
    if (flatness < 0.10) return 0.0;
    float pixel = 2.0 / (gbufferProjection[1][1] * viewHeight), around = atan(dir.z, dir.x) / 6.2831853 + 0.5;
    for (int i = 0; i < 12; i++) {
        float t = radius / flatness, y = dir.y * t;
        if (t > dist) break;
        float columns = floor(6.2831853 * radius / (0.085 + radius * 0.016)), width = 6.2831853 * radius / columns;
        float x = around * columns + y * 0.16 / width; // wind
        int column = int(floor(x));
        float r = hashCell(ivec3(column, i, 1)), across = (fract(x) - 0.2 - 0.6 * r) * width;
        const float GAP = 2.6;
        float fall = (y + cameraPosition.y + frameTimeCounter * (17.0 + 7.0 * r)) / GAP + r * 17.0;
        float r2 = hashCell(ivec3(column, int(floor(fall)), i + 40));
        float size = 0.75 + 0.75 * r2, along = (fract(fall) - 0.25 - 0.5 * hashCell(ivec3(column, int(floor(fall)), i + 80))) * GAP;
        // never thinner than a pixel and a half, but then more transparent
        float w = max(0.0065, t * pixel * 0.95);
        float a = smoothstep(w, w * 0.2, abs(across)) * smoothstep(size * 0.5, size * 0.15, abs(along)) * clamp(0.0110 / w, 0.25, 0.85);
        if (r2 < rainStrength * 0.65 && a > 0.004 && !trace(toVoxel(dir * t), vec3(0.0, 1.0, 0.0), 1e9, ivec3(-1), true).hit) left *= 1.0 - a;
        radius *= 1.38;
    }
    return 1.0 - left;
}

// Where drops hit flat ground or water: a flat fleck that spreads and is gone within a twentieth of a second.
// Nothing flies up, drops that rise and fall look like bouncing balls
float rainSplashes(vec2 ground, float dist) {
    float a = 0.0, pixel = 2.0 * dist / (gbufferProjection[1][1] * viewHeight);
    for (int layer = 0; layer < 2; layer++) {
        vec2 q = ground * 6.5 + float(layer) * 5.37;
        ivec2 cell = ivec2(floor(q));
        float clock = frameTimeCounter * 4.5 + hashCell(ivec3(cell, layer + 7)) * 9.0;
        int drop = int(floor(clock));
        float age = fract(clock) * 4.0, r = hashCell(ivec3(cell, drop * 3 + layer));
        if (age > 1.0 || r > rainStrength * 0.85) continue;
        float d = length(fract(q) - 0.25 - 0.5 * vec2(r / 0.85, hashCell(ivec3(cell, drop * 3 + 50)))) / 6.5;
        float size = 0.008 + 0.022 * age, w = max(size, pixel);
        a = max(a, smoothstep(w, w * 0.4, d) * (1.0 - age) * size / w);
    }
    return a * smoothstep(20.0, 8.0, dist);
}

void main() {
    vec2 p = uv;
    if (isEyeInWater == 1) p = (p - 0.5) * 0.994 + 0.5 + vec2(sin(p.y * 14.0 + frameTimeCounter * 1.4), cos(p.x * 12.0 + frameTimeCounter * 1.1)) * 0.0016;
    vec3 c = isEyeInWater == 1 ? textureLod(colortex0, p, 0.0).rgb : texelFetch(colortex0, ivec2(gl_FragCoord.xy), 0).rgb;
    if (BLOOM > 0.0) {
    float start = log2(viewHeight / 1080.0) + 2.0; // the same size on every screen
    vec3 glow = vec3(0.0);
    for (int i = 0; i < 5; i++) glow += blurred(p, max(floor(start + 0.5), 1.0) + float(i)) * 0.2;
    c = mix(c, glow, isEyeInWater == 1 ? min(BLOOM * 2.0, 0.4) : BLOOM * 0.7);
    c += max(glow - 0.7, 0.0) * BLOOM * 1.6; // bright things light up the air around them
    }
    if (rainStrength > 0.0 && biome_precipitation == 1 && isEyeInWater == 0 && hasSkylight) {
        float depth = texelFetch(depthtex0, ivec2(gl_FragCoord.xy), 0).r;
        vec3 dir = rayDir(uv), pos = (gbufferModelViewInverse * vec4(viewFromDepth(uv, depth), 1.0)).xyz;
        float dist = depth >= 1.0 ? 1e9 : length(pos);
        vec4 g = texelFetch(colortex1, ivec2(gl_FragCoord.xy), 0);
        float splash = depth < 1.0 && depth >= 0.56 && g.w > 0.9 && decodeNormal(g.xy).y > 0.75 ? rainSplashes(pos.xz + cameraPosition.xz, dist) : 0.0;
        // a drop is a tiny lens: mostly the blurred surroundings, brightened by the sky
        vec3 lens = blurred(uv, 5.0) * 0.8 + skyRadiance(vec3(0.0, 1.0, 0.0)) * 0.9 + 0.01;
        c = mix(c, lens, 1.0 - (1.0 - rainStreaks(dir, dist) * 0.5) * (1.0 - splash * 0.45));
    }
    // eyes get used to dark rooms, not to lamps
    vec2 eyes = clamp(vec2(eyeBrightnessSmooth) / 240.0, 0.0, 1.0);
    float adapt = hasSkylight && isEyeInWater == 0 ? 1.0 + 1.6 * (1.0 - smoothstep(0.2, 0.95, eyes.y)) * (1.0 - smoothstep(0.1, 0.8, eyes.x)) : 1.0;
    c = max(c, vec3(0.0)) * EXPOSURE * 0.62 * adapt;
    c = clamp(c * (2.51 * c + 0.09) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0); // ACES fit with lifted shadows
    c = pow(c, vec3(1.0 / 2.2));
    initRng(ivec2(gl_FragCoord.xy));
    outColor = vec4(c + (rand() - 0.5) / 255.0, 1.0);
}
