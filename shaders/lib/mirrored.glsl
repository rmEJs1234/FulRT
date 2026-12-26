// What rt/mirror.comp found out, three words per traced pixel behind the light of rt/light.comp:
// 0 = mirrored light, distance. 1 = what the rest is multiplied with (half floats), a direction, what to do. 2 = below the surface of water or behind glass: light, distance (0 = nothing found, below 0 = a mob, whose texture the rays do not know)
#include "/lib/jobs.glsl"
layout(std430, binding = 10) readonly buffer Mirrored { uvec4 mirrored[]; };
uvec4 mirrorWord(ivec2 low, int k) { return mirrored[CORE_WIDTH * CORE_HEIGHT + (low.y * CORE_WIDTH + low.x) * 3 + k]; }
