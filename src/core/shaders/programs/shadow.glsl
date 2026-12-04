/*
 * Harvex Shaders — shadow pass. Only depth matters; a constant colour is written so Iris'
 * automatic compatibility alpha test can never discard on undefined data.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/shadows.glsl"

uniform mat4 shadowModelViewInverse;
varying vec2 texcoord;

#ifdef VSH
attribute vec4 mc_Entity;
attribute vec4 mc_midTexCoord;
#include "/lib/waving.glsl"

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    int id = int(mc_Entity.x + 0.5);
#ifndef PLANT_SHADOWS
    // Grass, flowers and crops cast no shadow: thousands of tiny alpha-tested quads removed from the
    // shadow map (big fill-rate saving, and no noisy dark speckles on the ground).
    if (id == 10001 || id == 10003 || id == 10004) { gl_Position = vec4(10.0, 10.0, 10.0, 1.0); return; }
#endif
#if defined WAVING_PLANTS || defined WAVING_LEAVES
    float amp = waveAmplitude(id, float(gl_MultiTexCoord0.t < mc_midTexCoord.t));
    if (amp > 0.0) {
        vec3 playerPos = (shadowModelViewInverse * viewPos).xyz;
        playerPos += waveOffset(playerPos + cameraPosition, amp);
        viewPos = shadowModelView * vec4(playerPos, 1.0);
    }
#endif
    gl_Position = gl_ProjectionMatrix * viewPos;
    gl_Position.xy = distortShadow(gl_Position.xy);
}
#endif

#ifdef FSH
uniform sampler2D gtexture;
void main() {
#ifndef NO_ALPHA_TEST   // shadow_solid: empty fragment shader -> pure depth-only fast path
    if (texture2D(gtexture, texcoord).a < 0.1) discard;
#endif
    gl_FragData[0] = vec4(1.0);
}
#endif
