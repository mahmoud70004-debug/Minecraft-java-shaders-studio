// OptiShade — unlit / glowing passes (spider eyes, enchant glint, beacon beam, block breaking).
// (c) 2026 Pottsfield Studio. All rights reserved.
// Define EMISSION_GAIN (float) before including. RAW_OUTPUT keeps the texture untouched (multiplicative blends).
#include "/lib/common.glsl"

varying vec2 texcoord;
varying vec4 vColor;

#ifdef VSH
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vColor = gl_Color;
}
#endif

#ifdef FSH
uniform sampler2D gtexture;
void main() {
    vec4 c = texture2D(gtexture, texcoord) * vColor;
    if (c.a < 0.004) discard;
#ifndef RAW_OUTPUT
    c.rgb = toLinear(c.rgb) * EMISSION_GAIN;
#endif
    /* RENDERTARGETS: 0 */
    gl_FragData[0] = c;
}
#endif
