// One edge-aware a-trous blur step over the traced light
#include "/lib/common.glsl"
uniform sampler2D SRC;
uniform sampler2D colortex4;
in vec2 uv;
/* RENDERTARGETS: 5 */
layout(location = 0) out vec4 outLight;

void main() {
    ivec2 px = ivec2(gl_FragCoord.xy);
    vec4 center = texelFetch(SRC, px, 0);
    vec4 surf = texelFetch(colortex4, px, 0);
    outLight = center;
    if (surf.z <= 0.0) return;
    vec3 n = decodeNormal(surf.xy);
    vec2 size = vec2(viewWidth, viewHeight);
    vec3 pos = rayDir(uv) * surf.z;
    float cl = sqrt(lum(center.rgb));
    // Fresh pixels blur freely, converged ones keep their contact shadows
    float tolerance = 0.06 + 1.6 / center.a;
    float planeScale = 1.0 / (0.02 + 0.004 * surf.z);
    vec3 sum = center.rgb * 0.25;
    float total = 0.25;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            if (x == 0 && y == 0) continue;
            ivec2 q = px + ivec2(x, y) * STEP;
            if (any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, ivec2(size)))) continue;
            vec4 s = texelFetch(colortex4, q, 0);
            if (s.z <= 0.0) continue;
            vec3 c = texelFetch(SRC, q, 0).rgb;
            vec3 p = rayDir((vec2(q) + 0.5) / size) * s.z;
            float w = (x == 0 || y == 0) ? 0.125 : 0.0625;
            w *= pow(max(dot(decodeNormal(s.xy), n), 0.0), 32.0);
            w *= exp(-abs(dot(n, p - pos)) * planeScale);
            w *= exp(-abs(sqrt(lum(c)) - cl) / tolerance);
            sum += c * w;
            total += w;
        }
    }
    outLight = vec4(sum / total, center.a);
}
