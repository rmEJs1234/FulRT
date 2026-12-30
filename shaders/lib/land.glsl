#ifndef LAND_GLSL
#define LAND_GLSL
// How high the land is, seen from above: 1024 x 1024 blocks that repeat over the world, and behind them the highest of every chunk
// A word is height + 2048 and above that when it was drawn, so newer ones win and nothing has to be cleared before
const int LAND = 4000000, LAND_CHUNKS = LAND + 1024 * 1024;
int landTurn(ivec2 block) { ivec2 c = (block >> 6) & 3; return c.x | (c.y << 2); } // see BoxCullerMixin in the mod
uint landAge(ivec2 block) { return uint((frameCounter + 8 - landTurn(block)) >> 4); }
int landAt(ivec2 block) { block &= 1023; return LAND + block.x + block.y * 1024; }
int landChunkAt(ivec2 block) { block = (block >> 4) & 63; return LAND_CHUNKS + block.x + block.y * 64; }
int landHeight(int at) { return int(nodes[at] & 4095u) - 2048; }
#endif
