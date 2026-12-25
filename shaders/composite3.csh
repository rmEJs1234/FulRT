#version 430 compatibility
// DLSS only: collects this frame's traced pixels and their surface data for Ray Reconstruction.
// Rows are flipped because DLSS counts from the top of the screen.
#include "/lib/common.glsl"
layout(local_size_x = 8, local_size_y = 8) in;
#if RT_STRIDE == 3
const vec2 workGroupsRender = vec2(0.334, 0.334);
#elif RT_STRIDE == 2
const vec2 workGroupsRender = vec2(0.5, 0.5);
#else
const vec2 workGroupsRender = vec2(1.0, 1.0);
#endif
uniform sampler2D depthtex0;
uniform sampler2D depthtex1;
uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D colortex2;
uniform sampler2D colortex3;
uniform sampler2D colortex8;
layout(rgba16f) uniform writeonly image2D dlssColorImg;
layout(rgba16f) uniform writeonly image2D dlssDiffuseImg;
layout(rgba16f) uniform writeonly image2D dlssSpecularImg;
layout(rgba16f) uniform writeonly image2D dlssNormalImg;   // a = roughness
layout(rg16f) uniform writeonly image2D dlssMotionImg;     // input pixels towards the previous frame
layout(r32f) uniform writeonly image2D dlssDepthImg;       // view distance along the camera axis
layout(r32f) uniform writeonly image2D dlssHitImg;         // how far away the mirrored thing is
// Filled by the mod: box (relative to the camera) and movement since the last frame of every entity that moves
struct Mover { vec4 low, high, moved; };
layout(std430, binding = 7) readonly buffer Movers { int moverCount; int moverPad[3]; Mover movers[]; };

// shortcut: a mob moves as one rigid box, swinging limbs still smear a little, needs previous vertex positions from the game
vec3 entityMovement(vec3 p) {
    float best = 0.5; vec3 moved = vec3(0.0);
    for (int i = 0; i < moverCount; i++) {
        float outside = length(max(max(movers[i].low.xyz - p, p - movers[i].high.xyz), 0.0));
        if (outside < best) { best = outside; moved = movers[i].moved.xyz; }
    }
    return moved;
}

void main() {
    ivec2 low = ivec2(gl_GlobalInvocationID.xy), size = imageSize(dlssColorImg);
    if (any(greaterThanEqual(low, size))) return;
    ivec2 px = rayPixel(low), dst = ivec2(low.x, size.y - 1 - low.y);
    vec2 screen = vec2(viewWidth, viewHeight), uv = (vec2(px) + 0.5) / screen;
    float depth = texelFetch(depthtex0, px, 0).r;
    vec3 color = texelFetch(colortex0, px, 0).rgb;
    if (any(isnan(color)) || any(isinf(color))) color = vec3(0.0);
    vec3 view = viewFromDepth(uv, depth);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;

    vec3 diffuse = vec3(0.5), specular = vec3(0.0), n = vec3(0.0);
    float roughness = 0.0, z = far * 4.0, hit = 65504.0;
    if (depth < 1.0) {
        n = decodeNormal(texelFetch(colortex1, px, 0).xy);
        diffuse = texelFetch(colortex3, px, 0).rgb;
        if (texelFetch(depthtex1, px, 0).r >= 1.0) diffuse = vec3(0.5); // water in front of nothing
        roughness = 1.0;
        z = -view.z;
        hit = 0.0;
        float f0 = texelFetch(colortex2, px, 0).g;
        float reach = texelFetch(colortex8, min(low, textureSize(colortex8, 0) - 1), 0).a;
        if (f0 > 0.01 && reach > 0.0) {
            float fresnel = f0 + (1.0 - f0) * pow(1.0 - min(abs(dot(n, normalize(pos))), 1.0), 5.0);
            specular = vec3(fresnel);
            diffuse *= 1.0 - fresnel;
            roughness = 0.0;
            hit = reach;
        }
    }

    vec2 motion = vec2(0.0);
    if (depth >= 0.56) { // the hand moves with the camera
        vec3 p = depth < 1.0 ? pos + cameraPosition - previousCameraPosition : pos;
        if (depth < 1.0 && texelFetch(colortex2, px, 0).b > 0.5) p -= entityMovement(pos);
        vec4 clip = gbufferPreviousProjection * (gbufferPreviousModelView * vec4(p, 1.0));
        motion = (clip.xy / clip.w * 0.5 + 0.5 - (uv - taaJitter(frameCounter) * 0.5)) * screen / float(RT_STRIDE);
    }

    imageStore(dlssColorImg, dst, vec4(max(color, vec3(0.0)), 1.0));
    imageStore(dlssDiffuseImg, dst, vec4(diffuse, 1.0));
    imageStore(dlssSpecularImg, dst, vec4(specular, 1.0));
    imageStore(dlssNormalImg, dst, vec4(n, roughness));
    imageStore(dlssMotionImg, dst, vec4(motion.x, -motion.y, 0.0, 0.0));
    imageStore(dlssDepthImg, dst, vec4(z));
    imageStore(dlssHitImg, dst, vec4(hit));
}
