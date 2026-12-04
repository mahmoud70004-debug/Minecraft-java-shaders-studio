// OptiShade — shared uniform declarations. (c) 2026 Pottsfield Studio. All rights reserved.
#ifndef OS_UNIFORMS
#define OS_UNIFORMS

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

uniform vec3 sunPosition;
uniform vec3 shadowLightPosition;
uniform vec3 cameraPosition;

uniform float frameTimeCounter;
uniform float rainStrength;
uniform float far;
uniform float viewWidth;
uniform float viewHeight;
uniform float nightVision;
uniform float blindness;

uniform int isEyeInWater;
uniform ivec2 eyeBrightnessSmooth;

#endif
