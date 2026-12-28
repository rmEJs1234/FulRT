// Needs common.glsl
uniform vec3 relativeEyePosition; // player to camera, not zero in third person
// How much differently from the world the image at hit moved since the last frame, if it is the player's own. hit and pos (on the mirror) from the camera
vec3 ownImage(vec3 hit, vec3 pos, vec3 n) {
    vec3 body = hit - 2.0 * dot(hit - pos, n) * n + relativeEyePosition;
    if (length(body.xz) > 0.9 || body.y < -2.0 || body.y > 0.7) return vec3(0.0);
    // shortcut: takes the camera of third person to keep its distance, keep the last relativeEyePosition in a buffer if walls that push it in smear
    vec3 turned = relativeEyePosition - transpose(mat3(gbufferPreviousModelView)) * (mat3(gbufferModelView) * relativeEyePosition);
    vec3 walked = cameraPosition - previousCameraPosition - turned;
    return 2.0 * dot(walked, n) * n - walked;
}
