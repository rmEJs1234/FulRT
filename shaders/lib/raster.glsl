// Stands in for trace() when ray tracing is off. Towards the sun the shadow map answers, upwards the map of the land.
// Everything else counts as open: what lamps and mirrors need comes from lib/onscreen.glsl
#include "/lib/land.glsl"
#include "/lib/sunmap.glsl"
uniform sampler2D shadowtex0;
uniform sampler2D shadowtex1;
uniform sampler2D shadowcolor0;
Hit trace(vec3 o, vec3 d, float tMax, ivec3 stopCell, bool skipEntities) {
    Hit h = Hit(false, o, vec3(0.0, 1.0, 0.0), 0u, ivec2(0));
    tint = vec3(1.0);
    if (tMax < 40.0 || !hasSkylight) return h;
    vec3 p = fromVoxel(o), l = lightDir();
    if (dot(d, l) > 0.99) {
        vec3 e = d - l;
        float away = 0.0;
        p += l * (0.02 + sunTexel(p));
        for (int i = 0; i < 3; i++) { // how far is what stands in the way? The further, the softer the edge
            vec3 s = sunMapAt(p + e * float(i * 16 - 16));
            away = max(away, (s.z - textureLod(shadowtex1, s.xy, 0.0).r) * 512.0);
        }
        vec3 s = sunMapAt(p + e * away);
        s.xy += (vec2(rand(), rand()) - 0.5) * 1.4 / float(shadowMapResolution);
        if (any(lessThan(s, vec3(0.0))) || any(greaterThan(s, vec3(1.0)))) return h;
        float solid = textureLod(shadowtex1, s.xy, 0.0).r;
        if (s.z > solid) {
            h.hit = true;
            h.pos = o + d * (s.z - solid) * 512.0;
        } else if (s.z > textureLod(shadowtex0, s.xy, 0.0).r) DYE(toLinear(textureLod(shadowcolor0, s.xy, 0.0).rgb));
    } else if (d.y > 0.2) {
        vec3 w = p + cameraPosition;
        for (int i = 0; i < 7 && !h.hit; i++) {
            float t = float[7](0.0, 1.5, 3.0, 6.0, 12.0, 24.0, 48.0)[i];
            vec3 q = w + d * t;
            float top = float(landHeight(landAt(ivec2(floor(q.xz)))));
            if (q.y + 0.02 < top) {
                h.hit = true;
                h.pos = o + d * (t + max(top - q.y - 1.0, 0.0) / d.y);
            }
        }
    }
    return h;
}
