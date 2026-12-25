uniform sampler2D shadowtex1;

// Sun visibility for directly seen surfaces. A shadow map also covers plants, mobs and other
// shapes that are not in the voxel volume.
float sunShadow(vec3 playerPos, vec3 n) {
    vec3 p = playerPos + n * (0.04 + length(playerPos) * 0.002);
    vec3 clip = (shadowProjection * (shadowModelView * vec4(p, 1.0))).xyz;
    if (length(clip.xy) > 0.98) return 1.0;
    float a = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) * 6.2831853;
    float s = 0.0;
    for (int i = 0; i < 8; i++) {
        float r = sqrt((float(i) + 0.5) / 8.0) * 0.06 / SHADOW_DIST;
        float t = a + float(i) * 2.3999632;
        vec3 q = distortShadow(vec3(clip.xy + vec2(cos(t), sin(t)) * r, clip.z)) * 0.5 + 0.5;
        s += texture(shadowtex1, q.xy).r > q.z - 0.00006 ? 0.125 : 0.0;
    }
    return s;
}
