// What a real camera adds: focus, darker corners, colours that part at the edges. For final.fsh.
// No film grain: it would flicker

// How far away the camera focuses. Once per frame, it takes its time like a lens does
void measureLens() {
    float d = texelFetch(depthtex0, ivec2(viewWidth, viewHeight) / 2, 0).r;
    float want = d < 0.56 ? focusNear : d >= 1.0 ? 0.0 : 1.0 / max(length(viewFromDepth(vec2(0.5), d)), 1.6);
    focusNear = focusNear >= 0.0 && focusNear < 2.0 ? mix(focusNear, want, 1.0 - exp(-frameTime * 3.0)) : want;
}

// What lies behind the thing in focus gets soft, and only when that thing is near.
// shortcut: things in front of it stay sharp, their blur would have to spread over what is behind them
float blurOf(ivec2 q) {
    float d = texelFetch(depthtex0, q, 0).r;
    if (d < 0.56) return 0.0;
    float away = d >= 1.0 ? 0.0 : 1.0 / length(viewFromDepth((vec2(q) + 0.5) / vec2(viewWidth, viewHeight), d));
    return max(focusNear * 0.85 - 0.04 - away, 0.0) * viewHeight * 0.011 * FOCUS_BLUR;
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
        vec3 c = picture(q);
        sum += vec4(c, 1.0) * w * (1.0 + min(lum(c), 4.0)); // bright spots become discs
    }
    return mix(sharp, sum.rgb / sum.a, smoothstep(0.8, 2.0, wide));
}

vec3 cornerColours(vec3 c, vec2 p) {
    vec2 d = p - 0.5, split = d * dot(d, d) * 0.0035 * FRINGE;
    if (length(split) * viewHeight < 0.3) return c;
    vec3 mid = textureLod(colortex0, p, 0.0).rgb;
    return max(c + vec3(textureLod(colortex0, p + split, 0.0).r - mid.r, 0.0, textureLod(colortex0, p - split, 0.0).b - mid.b), 0.0);
}
float cornerShade(vec2 p) { return 1.0 - 0.275 * VIGNETTE * (1.0 - 0.5 * closedIn) * smoothstep(0.35, 1.05, length((p - 0.5) * vec2(viewWidth / viewHeight * 0.8, 1.0))); }
