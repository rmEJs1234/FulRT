#version 430 compatibility
// DLSS only: collects this frame's traced pixels and their surface data for Ray Reconstruction.
// Rows are flipped because DLSS counts from the top of the screen.
#include "/lib/common.glsl"
#include "/lib/sky.glsl"
#include "/lib/water.glsl"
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
uniform sampler2D colortex10;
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
#ifdef VOXELRT_RT
#include "/lib/mirrored.glsl"
#endif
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
    vec3 color = texelFetch(colortex0, px / RT_STRIDE, 0).rgb;
    if (any(isnan(color)) || any(isinf(color))) color = vec3(0.0);
    vec3 view = viewFromDepth(uv, depth);
    vec3 pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;

    vec4 material = texelFetch(colortex2, px, 0);
    bool water = isWater(material);
    vec3 diffuse = vec3(0.5), specular = vec3(0.0), n = vec3(0.0);
    float roughness = 0.0, z = far * 4.0, hit = 65504.0;
    if (depth < 1.0) {
        n = decodeNormal(texelFetch(colortex1, px, 0).xy);
        diffuse = texelFetch(colortex3, px / RT_STRIDE, 0).rgb;
        if (water || texelFetch(depthtex1, px, 0).r >= 1.0) diffuse = vec3(0.3); // the colour of the ground says little about the water on it
        roughness = 1.0;
        z = -view.z;
        hit = 0.0;
        float f0 = material.g;
        float reach = texelFetch(colortex8, min(low, textureSize(colortex8, 0) - 1), 0).a;
        if (f0 > 0.01 && reach > 0.0) {
            float facing = min(abs(dot(n, normalize(pos))), 1.0);
            specular = water ? vec3(waterFresnel(facing, isEyeInWater == 1)) : specularOf(material, diffuse, facing);
            diffuse *= !water && isMetal(material) ? vec3(0.22) : 1.0 - specular;
            roughness = water ? 0.0 : 1.0 - material.a;
            hit = reach;
        }
    }

    bool glass = depth < 1.0 && isGlass(material);
    if (glass || (depth < 1.0 && seesGround(material, normalize(pos)))) { // follow what is seen through it
        depth = texelFetch(depthtex1, px, 0).r;
        view = viewFromDepth(uv, depth);
        pos = (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
#ifdef VOXELRT_RT
        float way = coresReady != 0u ? abs(uintBitsToFloat(mirrorWord(low, 2).w)) : 0.0;
        if (way > 0.0) { // the ground below water seems to be higher than it is
            vec3 top = (gbufferModelViewInverse * vec4(viewFromDepth(uv, texelFetch(depthtex0, px, 0).r), 1.0)).xyz;
            pos = top + normalize(top) * way / (water ? 1.33 : 1.0);
            view = (gbufferModelView * vec4(pos, 1.0)).xyz;
            depth = 0.9;
        }
#endif
        z = depth < 1.0 ? -view.z : far * 4.0;
    }

    vec2 motion = vec2(0.0);
    if (depth >= 0.56) { // the hand moves with the camera
        vec3 p = depth < 1.0 ? pos + cameraPosition - previousCameraPosition : pos;
        if (depth < 1.0 && (material.b > 0.5 || glass) && !water) p -= entityMovement(pos);
        if (depth < 1.0) p -= leafMovement(material);
        if (depth >= 1.0 && texelFetch(colortex10, low, 0).a < 0.9) p = previousCloud(normalize(pos));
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
