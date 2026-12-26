// Which sections of the volume to hand to the RT cores this frame, written by the mod. Same as Job in voxelrt_rt.cpp
struct Job { int x, y, z; uint quads, corners, solid, holey, pad; }; // section in the world, where its faces and their corners go, how many
struct Scan { int x, y, z; uint valid, hash, solid, holey, pad; }; // what shadowcomp1.csh finds out about a section
layout(std430, binding = 12) buffer Jobs { uint jobCount, coresReady, jobPad0, jobPad1; Job jobs[64]; uint written[128]; Scan scans[]; };
#define CORE_WIDTH (int(viewWidth) / RT_STRIDE + 2)
#define CORE_HEIGHT (int(viewHeight) / RT_STRIDE + 2)
