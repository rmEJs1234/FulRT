// What a real camera adds: focus, glare of the sun, darker corners, colours that part at the edges. For final.fsh.
// No film grain: it would flicker

// How far away the camera focuses and how much of the sun it sees. Once per frame, both take their time like a lens does
void measureLens() {
    float d = texelFetch(depthtex0, ivec2(viewWidth, viewHeight) / 2, 0).r;
    float want = d < 0.56 ? focusNear : d >= 1.0 ? 0.0 : 1.0 / max(length(viewFromDepth(vec2(0.5), d)), 1.6);
    focusNear = focusNear >= 0.0 && focusNear < 2.0 ? mix(focusNear, want, 1.0 - exp(-frameTime * 3.0)) : want;
    float seen = 0.0;
    vec4 at = gbufferProjection * vec4(normalize(sunPosition), 1.0);
    if (at.w > 0.0 && hasSkylight && isEyeInWater == 0) for (int i = 0; i < 24; i++) {
        float a = float(i) * 2.3999632, r = 0.022 * sqrt((float(i) + 0.5) / 24.0);
        vec2 q = at.xy / at.w * 0.5 + 0.5 + vec2(cos(a) * viewHeight / viewWidth, sin(a)) * r;
        if (all(equal(q, clamp(q, 0.0, 0.9999))) && texelFetch(depthtex0, ivec2(q * vec2(viewWidth, viewHeight)), 0).r >= 1.0) seen += textureLod(colortex10, q, 0.0).a / 24.0;
    }
    seen *= smoothstep(-0.03, 0.05, sunDir().y) * (1.0 - skyRain);
    sunSeen = sunSeen >= 0.0 && sunSeen <= 1.01 ? mix(sunSeen, seen, 1.0 - exp(-frameTime * 2.5)) : seen;
}

// What lies behind the thing in focus gets soft, and only when that thing is near.
// shortcut: things in front of it stay sharp, their blur would have to spread over what is behind them
float blurOf(ivec2 q) {
    float d = texelFetch(depthtex0, q, 0).r;
    if (d < 0.56) return 0.0;
    float away = d >= 1.0 ? 0.0 : 1.0 / length(viewFromDepth((vec2(q) + 0.5) / vec2(viewWidth, viewHeight), d));
    return max(focusNear * 0.85 - 0.04 - away, 0.0) * viewHeight * 0.022 * CAMERA;
}
vec3 depthOfField(vec3 sharp) {
    if (focusNear < 0.06) return sharp;
    ivec2 px = ivec2(gl_FragCoord.xy), limit = ivec2(viewWidth, viewHeight) - 1;
    float wide = blurOf(px);
    if (wide < 0.8) return sharp;
    vec4 sum = vec4(sharp, 1.0);
    for (int i = 0; i < 28; i++) {
        float a = float(i) * 2.3999632, r = wide * sqrt((float(i) + 0.5) / 28.0);
        ivec2 q = clamp(px + ivec2(round(vec2(cos(a), sin(a)) * r)), ivec2(0), limit);
        float w = smoothstep(r * 0.4, r * 0.8 + 0.2, blurOf(q)); // nothing sharp may bleed into it
        vec3 c = texelFetch(colortex0, q, 0).rgb;
        sum += vec4(c, 1.0) * w * (1.0 + min(lum(c), 4.0)); // bright spots become discs
    }
    return mix(sharp, sum.rgb / sum.a, smoothstep(0.8, 2.0, wide));
}

// Glare of the sun. Light scattered in a lens falls off with the square of the distance, so there is no edge anywhere, and scratches
// and dust make it a little uneven all around. Two or three weak, blurred ghosts, the sun mirrored between the glasses
vec3 lensFlare(vec2 p) {
    if (sunSeen < 0.01) return vec3(0.0);
    vec4 at = gbufferProjection * vec4(normalize(sunPosition), 1.0);
    if (at.w <= 0.0) return vec3(0.0);
    vec2 wide = vec2(viewWidth / viewHeight, 1.0), sun = at.xy / at.w * 0.5 * wide, q = (p - 0.5) * wide, d = q - sun, way = d / max(length(d), 1e-4);
    float r2 = dot(d, d);
    float uneven = noise2(way * 2.6 + 40.0) * 0.5 + noise2(way * 7.0 + 11.0) * 0.3 + noise2(way * 19.0 + 73.0) * 0.2; // around the circle, so without a seam
    float glare = 0.0045 / (r2 + 0.0009) * mix(1.0, 0.45 + 1.1 * uneven, smoothstep(0.0004, 0.012, r2));
    vec3 sum = glare * mix(vec3(1.0, 0.97, 0.92), vec3(1.0, 0.84, 0.64), smoothstep(0.0, 0.06, r2)); // white where it blinds, warm further out
    for (int i = 0; i < 3; i++) {
        float size = float[3](0.045, 0.030, 0.150)[i];
        vec2 g = (q + sun * float[3](0.45, 0.85, 1.30)[i]) / size;
        sum += exp(-dot(g, g) * 1.6) * vec3[3](vec3(0.55, 0.85, 0.75), vec3(1.0, 0.70, 0.45), vec3(0.65, 0.60, 0.95))[i] * float[3](0.020, 0.028, 0.012)[i];
    }
    return sum * sunSeen * CAMERA * 2.0 * mix(vec3(1.0, 0.72, 0.42), vec3(1.0), smoothstep(0.0, 0.4, sunDir().y));
}

vec3 cornerColours(vec3 c, vec2 p) {
    vec2 d = p - 0.5, split = d * dot(d, d) * 0.007 * CAMERA;
    if (length(split) * viewHeight < 0.3) return c;
    vec3 mid = textureLod(colortex0, p, 0.0).rgb;
    return max(c + vec3(textureLod(colortex0, p + split, 0.0).r - mid.r, 0.0, textureLod(colortex0, p - split, 0.0).b - mid.b), 0.0);
}
float cornerShade(vec2 p) { return 1.0 - 0.55 * CAMERA * (1.0 - 0.5 * closedIn) * smoothstep(0.35, 1.05, length((p - 0.5) * vec2(viewWidth / viewHeight * 0.8, 1.0))); }
