/*
 * Harvex Shaders — procedural sky (gbuffers_skybasic).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * The vanilla sky disc only covers the sky down to ~2 degrees above the horizon.
 * Instead of a full-screen sky pass we bend the disc rim below the horizon in the
 * vertex shader ("sky cone"): the sky is still drawn once, by the cheap sky geometry,
 * and the direction is reconstructed exactly per pixel (positions are affine per triangle).
 * The geometry is also scaled down so it never crosses the far plane at short render distances.
 *
 * v0.3: per-frame terms come from CPU uniforms; the moon half of the model is skipped by a
 * uniform branch during the day (and the sun half at night) -> about half the old cost.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"

uniform int renderStage;
uniform float sunAngle;

varying vec3 playerPosV;
varying vec4 vColor;
varying vec3 sunDirV;
varying vec3 sunDisc;     // exposed sun disc radiance (transmittance applied)
varying vec4 frameV;      // x: exposure  y: night amount
varying float stageType;  // 0 sky, 1 stars, 2 sunset fan (discarded)
varying vec3 starX;       // world -> star-sphere rotation (stars turn with the sky)
varying vec3 starY;
varying vec3 starZ;
varying float starVis;

#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"

void main() {
    vec4 v = gl_Vertex;
    vColor = gl_Color;
    stageType = 0.0;
#ifdef MC_RENDER_STAGE_STARS
    if (renderStage == MC_RENDER_STAGE_STARS) stageType = 1.0;
    if (renderStage == MC_RENDER_STAGE_SUNSET) stageType = 2.0;
#else
    if (gl_Color.r == gl_Color.g && gl_Color.g == gl_Color.b && gl_Color.r > 0.0) stageType = 1.0;
#endif
    if (stageType < 0.5) {
        if (length(v.xz) > 1.0) v.y = v.y > 0.0 ? -96.0 : 96.0; // sky cone: rim pushed past the horizon
        v.xyz *= 0.1;  // shrink inside the far plane (phones use 6-8 chunk render distance); directions are unchanged
    }

    vec4 viewPos = gl_ModelViewMatrix * v;
    gl_Position  = gl_ProjectionMatrix * viewPos;
    playerPosV   = mat3(gbufferModelViewInverse) * viewPos.xyz;

    Frame f = frameSetup();
    sunDirV = f.sunDir;
    sunDisc = exp(-TAU_E * hxSky.x) * (SUN_ILLUM * 5.0 * hxSky.z * (1.0 - rainStrength)) * SUN_TINT * (f.exposure * GRADE_TINT);
    frameV  = vec4(f.exposure, f.night, 0.0, 0.0);

    // celestial rotation axis for sunPathRotation = -30: (0, sin(-30), cos(-30))
    const vec3 k = vec3(0.0, -0.5, 0.8660254);
    float th = -sunAngle * 6.2831853;
    float cs = cos(th), sn = sin(th);
    starX = vec3(1.0, 0.0, 0.0) * cs + cross(k, vec3(1.0, 0.0, 0.0)) * sn + k * (k.x * (1.0 - cs));
    starY = vec3(0.0, 1.0, 0.0) * cs + cross(k, vec3(0.0, 1.0, 0.0)) * sn + k * (k.y * (1.0 - cs));
    starZ = vec3(0.0, 0.0, 1.0) * cs + cross(k, vec3(0.0, 0.0, 1.0)) * sn + k * (k.z * (1.0 - cs));
    starVis = sat(-f.sunDir.y * 6.0 - 0.1) * (1.0 - rainStrength) * STAR_BRIGHTNESS;
}
#endif

#ifdef FSH
#include "/lib/atmosphere.glsl"
#include "/lib/tonemap.glsl"
#include "/lib/edition.glsl"

float hash13(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

// Procedural star field: a few thousand extra stars, twinkling, coloured. Only runs at night.
vec3 starField(vec3 dir) {
    vec3 sd = starX * dir.x + starY * dir.y + starZ * dir.z;
    vec3 p = sd * 230.0;
    vec3 cell = floor(p);
    float h = hash13(cell);
    if (h < 0.975) return vec3(0.0);
    vec3 o = fract(p) - 0.5;
    float b = exp2(-dot(o, o) * 35.0);
    float r = (h - 0.975) / 0.025;                           // 0..1 brightness class
    float tw = 0.70 + 0.30 * sin(frameTimeCounter * (1.5 + r * 4.0) + h * 517.0);
    vec3 tint = mix(vec3(0.70, 0.82, 1.00), vec3(1.00, 0.88, 0.72), fract(h * 91.7));
    return tint * (b * tw * (0.25 + 1.75 * r * r));
}

void main() {
    if (stageType > 1.5) discard;
    vec3 col;
    float a = 1.0;
    if (stageType > 0.5) {
        col = toLinear(vColor.rgb) * (0.9 * STAR_BRIGHTNESS) * (1.0 - rainStrength);
        a = vColor.a;
    } else {
        vec3 dir = normalize(playerPosV);
        col = skyRadiance(dir, sunDirV);
        col = mix(col, vec3(luma(col)) * NIGHT_COLOR, frameV.y) * (frameV.x * GRADE_TINT);
        if (starVis > 0.0) col += starField(dir) * (starVis * sat(dir.y * 3.0) * 0.9);
        // moon glow halo (the moon texture itself is drawn by gbuffers_skytextured)
        float cm = dot(dir, -sunDirV);
        col += (MOON_ILLUM * MOON_TINT) * (hxSky.w * frameV.x * (exp2((cm - 1.0) * 700.0) * 0.10 + exp2((cm - 1.0) * 40.0) * 0.020));
        // sun disc with limb darkening
        float c = dot(dir, sunDirV);
        float r = 0.0175 * SUN_SIZE;                           // angular radius (radians)
        float x = sat((1.0 - c) / (r * r * 0.5));              // 0 centre .. 1 rim
        float disc = (1.0 - x) * step(x, 0.999);
        float limb = 1.0 - 0.6 * (1.0 - sqrt(1.0 - x));
        col += sunDisc * (disc * limb);
    }
    /* RENDERTARGETS: 0 */
    gl_FragData[0] = vec4(display(col), a);
}
#endif
