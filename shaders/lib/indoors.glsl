// How much of a look lies inside of the house the camera is in. Needs land.glsl and room.glsl
// shortcut: after 48 columns without an open one the rest counts as inside as well
float underRoof(vec3 dir, float dist) {
    if (closedIn <= 0.0 || !hasSkylight) return 0.0; // trees are no roof, see prepare.csh
    vec3 o = fract(cameraPosition);
    ivec2 cell = ivec2(floor(cameraPosition.xz)), way = ivec2(greaterThan(dir.xz, vec2(0.0))) * 2 - 1;
    vec2 each = 1.0 / max(abs(dir.xz), vec2(1e-5)), next = (max(vec2(way), vec2(0.0)) - o.xz * vec2(way)) * each;
    float rise = abs(dir.y) < 1e-4 ? 1e-4 : dir.y, t = 0.0, inside = 0.0, open = 0.0;
    for (int i = 0; i < 48 && t < dist && open < 6.0; i++) {
        float end = min(min(next.x, next.y), dist), top = float(landHeight(landAt(cell))) - floor(cameraPosition.y), leave = clamp((top - o.y) / rise, t, end), part = rise > 0.0 ? leave - t : end - leave;
        inside += part;
        open = part > 0.0 ? 0.0 : open + end - t;
        t = end;
        if (next.x < next.y) { cell.x += way.x; next.x += each.x; } else { cell.y += way.y; next.y += each.y; }
    }
    return (open < 6.0 ? inside + dist - t : inside) * closedIn;
}
