// How much the camera is inside a closed room or cave, 0-1, measured by prepare.csh
layout(std430, binding = 0) readonly buffer LightList { uint lightCount; uint triCount; uint nodeCount; float closedIn; uint lights[]; };
