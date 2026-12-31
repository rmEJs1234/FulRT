// Colour of the light of an item in the hand, see item.properties
int heldLevel(int item, int level) { return item == 32 ? 15 : level; }
vec3 heldColor(int item) {
    return vec3[12](vec3(1.30, 0.42, 0.12), vec3(0.11, 0.55, 0.62), vec3(1.30, 0.03, 0.01), vec3(0.22, 1.0, 0.27), vec3(1.30, 0.72, 0.18), vec3(1.30, 0.38, 0.10), vec3(1.25, 0.92, 0.28),
        vec3(0.36, 1.0, 0.30), vec3(1.15, 0.62, 0.74), vec3(0.42, 1.0, 0.76), vec3(0.45, 0.12, 1.0), vec3(1.15, 0.88, 0.62))[item >= 20 && item <= 31 ? item - 20 : 0];
}
