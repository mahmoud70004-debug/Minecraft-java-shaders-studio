/*
 * Harvex Shaders — blur pyramid level (composite1 @ 1/16 pixels, composite2 @ 1/64 pixels).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Each level reads the previous level (stored in the lower-left corner of a full-size
 * buffer, because programs run with a scaled viewport) and writes a wider blur.
 * 9 bilinear taps 1.5 source texels apart = a wide tent per level; the three levels together give the
 * soft, wide "cinematic" glow and the depth-of-field blur, for almost no cost.
 *
 * Wrapper defines: SRC_TEX (sampler), SRC_SCALE (viewport scale of the source level).
 * The RENDERTARGETS directive lives in the wrapper file.
 */
#include "/lib/common.glsl"

uniform float viewWidth;
uniform float viewHeight;
varying vec2 texcoord;

#ifdef VSH
void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}
#endif

#ifdef FSH
uniform sampler2D SRC_TEX;

vec3 tap(vec2 uv, vec2 lo, vec2 hi) { return texture2D(SRC_TEX, clamp(uv, lo, hi)).rgb; }

void main() {
    vec2 t  = 1.0 / vec2(viewWidth, viewHeight);
    vec2 uv = texcoord * SRC_SCALE;
    vec2 st = t / SRC_SCALE;                 // one texel of the source level
    vec2 lo = st * 0.5;
    vec2 hi = vec2(SRC_SCALE) - st * 0.5;
    vec2 o  = st * 1.5;
    vec3 c = tap(uv, lo, hi) * 4.0
           + (tap(uv + vec2(o.x, 0.0), lo, hi) + tap(uv - vec2(o.x, 0.0), lo, hi)
           +  tap(uv + vec2(0.0, o.y), lo, hi) + tap(uv - vec2(0.0, o.y), lo, hi)) * 2.0
           +  tap(uv + o, lo, hi) + tap(uv - o, lo, hi)
           +  tap(uv + vec2(o.x, -o.y), lo, hi) + tap(uv + vec2(-o.x, o.y), lo, hi);
    gl_FragData[0] = vec4(c * (1.0 / 16.0), 1.0);
}
#endif
