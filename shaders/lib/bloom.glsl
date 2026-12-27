// Where the blurred pictures lie in colortex14: the first is a quarter of the screen, below it the others side by side. Needs common.glsl
const int BLOOMS = 8;
ivec4 bloomPlace(int k) { // corner, size
    ivec2 first = ivec2(viewWidth, viewHeight) / 4;
    int x = 0;
    for (int i = 1; i < k; i++) x += max(first.x >> i, 1) + 4;
    return ivec4(x, k == 0 ? 0 : first.y + 4, max(first >> k, ivec2(1)));
}
