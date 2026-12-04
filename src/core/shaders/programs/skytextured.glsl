// Harvex — sun/moon textures (gbuffers_skytextured). (c) 2026 Pottsfield Studio. All rights reserved.
// The sun is drawn procedurally by the sky program; only the moon (with phases) is kept.
#include "/lib/settings.glsl"
#include "/lib/common.glsl"

uniform int renderStage;
varying vec2 texcoord;
varying vec4 vColor;
varying float isSun;

#ifdef VSH
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vColor = gl_Color;
    isSun = 0.0;
#ifdef MC_RENDER_STAGE_SUN
    if (renderStage == MC_RENDER_STAGE_SUN) isSun = 1.0;
#endif
}
#endif

#ifdef FSH
uniform sampler2D gtexture;
void main() {
    if (isSun > 0.5) discard;
    vec4 c = texture2D(gtexture, texcoord) * vColor;
    /* RENDERTARGETS: 0 */
    gl_FragData[0] = vec4(sat(c.rgb * (1.25 * MOON_BRIGHTNESS) * vec3(0.92, 0.97, 1.08)), c.a); // display colour, bloom adds the halo
}
#endif
