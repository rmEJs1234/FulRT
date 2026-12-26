// Written by dlss-bridge/rtcore/build.py: the uniforms that rt/light.comp and rt/mirror.comp need, for their trip to Vulkan
struct Frame {
    mat4 gbufferModelViewInverse_;
    mat4 gbufferProjection_;
    mat4 gbufferProjectionInverse_;
    vec4 cameraPosition_;
    vec4 fogColor_;
    vec4 previousCameraPosition_;
    vec4 relativeEyePosition_;
    vec4 shadowLightPosition_;
    vec4 sunPosition_;
    ivec2 eyeBrightnessSmooth_;
    int biome_precipitation_;
    float cold_;
    float far_;
    int frameCounter_;
    float frameTime_;
    float frameTimeCounter_;
    int hasSkylight_;
    int isEyeInWater_;
    int moonPhase_;
    float nightVision_;
    float rainStrength_;
    float skyRain_;
    float thunderStrength_;
    float viewHeight_;
    float viewWidth_;
    ivec2 atlasSize;
};
