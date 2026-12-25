#version 430 compatibility
#include "/lib/common.glsl"
layout(triangles) in;
layout(triangle_strip, max_vertices = 3) out;
layout(r32ui) uniform uimage3D voxelImg;
layout(std430, binding = 0) buffer LightList { uint lightCount; uint lights[]; };
uniform sampler2D gtexture;
uniform int renderStage;
in vec2 vUv[];
in vec2 vMidUv[];
in vec4 vColor[];
in vec4 vMidBlock[];
in vec3 vPos[];
flat in int vId[];
out vec2 gUv;
out float gAlpha;

void voxelize() {
    if (renderStage != MC_RENDER_STAGE_TERRAIN_SOLID && renderStage != MC_RENDER_STAGE_TERRAIN_CUTOUT
        && renderStage != MC_RENDER_STAGE_TERRAIN_CUTOUT_MIPPED && renderStage != MC_RENDER_STAGE_TERRAIN_TRANSLUCENT) return;
    int id = vId[0];
    if (id == 1 || id == 2) return;

    vec3 a = vMidBlock[0].xyz, b = vMidBlock[1].xyz, c = vMidBlock[2].xyz;
    vec3 n = normalize(cross(vPos[1] - vPos[0], vPos[2] - vPos[0]));
    vec3 corner = min(abs(a), min(abs(b), abs(c)));
    bool edgeXZ = min(corner.x, corner.z) > 0.49;
    bool horizontal = abs(n.y) > 0.99;
    bool lava = id == 10;
    ivec3 cell = ivec3(floor(toVoxel(vPos[0] + a)));

    bool solid = lava || (edgeXZ && corner.y > 0.49);
    // Slabs, farmland and paths cull the block below them, so a full-width top must count as solid.
    // Carpet and thin snow give their colour to the block underneath instead.
    if (!solid && edgeXZ && horizontal) {
        solid = true;
        if (a.y > 0.01 && b.y > 0.01) cell.y -= 1;
    }
    float level = lava ? 15.0 : vMidBlock[0].w;
    if (!solid && level < 0.5) return;
    if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, VOL))) return;

    vec4 tex = vec4(0.0);
    for (int i = 0; i < 3; i++) {
        vec4 s = textureLod(gtexture, mix(vMidUv[0], vUv[i], 0.5), 2.0);
        tex += vec4(s.rgb * s.a, s.a);
    }
    vec3 col = tex.rgb / max(tex.a, 0.01) * vColor[0].rgb;
    if (level > 0.5) {
        if (lava) col = vec3(1.0, 0.55, 0.20);
        else if (id == 20) col = vec3(1.0, 0.72, 0.42);
        else if (id == 21) col = vec3(0.35, 0.85, 1.0);
        else if (id == 22) col = vec3(1.0, 0.22, 0.12);
        else if (id == 23) col = vec3(0.50, 1.0, 0.55);
        else col = mix(vec3(1.0), col / max(max(col.r, col.g), max(col.b, 0.05)), 0.7);
    }

    bool listed = level > 0.5 && !lava;
    uvec3 q = uvec3(clamp(col, 0.0, 1.0) * 255.0 + 0.5);
    uint word = (solid ? 1u << 31 : 0u) | (listed ? 1u << 30 : 0u) | (lava ? 1u << 29 : 0u)
        | (n.y > 0.9 ? 1u << 28 : 0u) | (uint(level + 0.5) << 24) | (q.r << 16) | (q.g << 8) | q.b;
    // Max keeps the result independent of draw order
    uint prev = imageAtomicMax(voxelImg, cell, word);
    if (listed && ((prev >> 30) & 1u) == 0u) {
        uint slot = atomicAdd(lightCount, 1u);
        if (slot < MAX_LIGHTS) {
            lights[slot] = uint(cell.x) | (uint(cell.y) << 8) | (uint(cell.z) << 15) | (uint(level + 0.5) << 23);
        }
    }
}

void main() {
    voxelize();
    for (int i = 0; i < 3; i++) {
        gl_Position = gl_in[i].gl_Position;
        gUv = vUv[i];
        gAlpha = vColor[i].a;
        EmitVertex();
    }
    EndPrimitive();
}
