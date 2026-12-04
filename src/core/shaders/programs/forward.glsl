/*
 * Harvex Shaders — forward-lit geometry (terrain / entities / hand / translucents).
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Variant defines (set by the gbuffers_* wrapper):
 *   VSH | FSH
 *   TERRAIN      block geometry (separate AO, block ids, waving)
 *   ENTITY       entities (hurt/flash colour)
 *   HAND         first-person hand (no shadow lookup)
 *   TRANSLUCENT  gbuffers_water: water surfaces + stained glass, ice ... (used together with TERRAIN)
 *   NO_ALPHA_TEST  solid terrain: no discard -> keeps early-Z alive on tile-based mobile GPUs
 *
 * v0.3 "display-direct" forward: every pixel is lit, fogged, tonemapped and written ONCE as
 * 8-bit colour. Exposure, night shift and (1 - fog) are folded into the vertex light colours,
 * so the fragment shader is: 1 texture fetch + 1 shadow tap + ~45 ALU.
 */
#include "/lib/settings.glsl"
#include "/lib/uniforms.glsl"
#include "/lib/common.glsl"
#include "/lib/edition.glsl"

#if defined SHADOWS && !defined HAND
    #define RECEIVE_SHADOWS
#endif

varying vec2 texcoord;
varying vec4 tint;        // rgb: linear vertex tint (biome colour), a: vertex alpha
varying vec3 lightAmb;    // ambient sky + torch + min light, AO, exposure and (1 - fog) applied
varying vec3 lightDirect; // sun/moon * N.L, exposure and (1 - fog) applied, before shadowing
varying vec3 fogAdd;      // fog radiance * fog amount (exposed)
varying vec4 misc;        // x: emissive gain (<0 = fully emissive)  y: shadow fade  z: fallback shadow  w: foliage glow
#ifdef RECEIVE_SHADOWS
varying vec3 shadowClip;
#endif
#ifdef TRANSLUCENT
varying vec3 worldPos;
varying vec3 normalW;
varying vec3 sunDirV;
varying vec3 lightDirV;
varying vec3 directCol;
varying vec4 waterData;   // x: is water  y: sky light  z: fog amount  w: exposure
varying vec3 skyHorV;     // exposed sky colours for reflections (per vertex)
varying vec3 skyZenV;
#endif

// =========================================================================== VERTEX
#ifdef VSH
#include "/lib/atmosphere.glsl"
#include "/lib/lighting.glsl"
#include "/lib/fog.glsl"
#include "/lib/shadows.glsl"

#ifdef TERRAIN
attribute vec4 mc_Entity;
attribute vec4 mc_midTexCoord;
#include "/lib/waving.glsl"
#endif

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vec2 lm  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    lm = sat((lm - 0.03125) * 1.06667);

    vec4 viewPos   = gl_ModelViewMatrix * gl_Vertex;
    vec3 playerPos = mat3(gbufferModelViewInverse) * viewPos.xyz + gbufferModelViewInverse[3].xyz;
    vec3 N = normalize(mat3(gbufferModelViewInverse) * normalize(gl_NormalMatrix * gl_Normal));

    vec4  col = gl_Color;
    float ao = 1.0;
    float foliage = 0.0;
    float emissive = 0.0;

#ifdef TERRAIN
    ao = col.a;         // separateAo=true puts vanilla AO in vertex alpha
    ao = ao * 0.85 + 0.15; // keep 85 % of vanilla AO (contact shadows)
    col.a = 1.0;
    int id = int(mc_Entity.x + 0.5);
    if (id >= 10001 && id <= 10004) foliage = 1.0;
    if (id == 10020) emissive = 1.0;
    if (id == 10021) emissive = -1.0;
  #ifndef TRANSLUCENT
    float isTop = float(gl_MultiTexCoord0.t < mc_midTexCoord.t);
    float amp = waveAmplitude(id, isTop);
    if (amp > 0.0) playerPos += waveOffset(playerPos + cameraPosition, amp) * (0.3 + 0.7 * lm.y);
  #endif
  #ifdef TRANSLUCENT
    waterData.x = float(id == 10010);
    worldPos = playerPos + cameraPosition;
    normalW  = N;
  #endif
    gl_Position = gl_ProjectionMatrix * (gbufferModelView * vec4(playerPos, 1.0));
#else
    gl_Position = gl_ProjectionMatrix * viewPos;
#endif

    // ---- lighting (per vertex, per-frame terms come from CPU uniforms)
    Frame f = frameSetup();

    float skyLM = lm.y;
    float NdotL = dot(N, f.lightDir);
    float ndl = foliage > 0.5 ? 0.45 + 0.35 * abs(NdotL) : sat(NdotL);

    float sky2 = skyLM * skyLM;
    vec3 amb = f.ambient * sky2 * (0.75 + 0.25 * N.y);
    amb += f.direct * (sky2 * 0.12 * (0.6 - 0.4 * N.y));      // warm bounce light from the sunlit ground
    amb += f.torch * torchCurve(lm.x);
    amb += vec3(MIN_LIGHT + 0.25 * nightVision) * f.exposure;
    float skyGate = smoothstep(0.05, 0.35, skyLM);

    vec3 fogA;
    float fogAmt = computeFog(playerPos, f, 1.0, fogA);
    float keep = 1.0 - fogAmt;
    fogAdd      = fogA;
    lightAmb    = amb * (ao * keep);
    lightDirect = f.direct * (ndl * skyGate * keep);

    // Foliage translucency: sunlight seen THROUGH leaves and grass when looking towards the sun.
    // Stored as a scalar relative to lightDirect (same colour), saves a vec3 varying.
    float glow = 0.0;
    if (foliage > 0.5) {
        float back = sat(dot(normalize(playerPos), f.lightDir));
        back *= back; back *= back;                              // ^4 forward lobe
        glow = (back * 2.2 + 0.20) * FOLIAGE_GLOW / ndl;
    }

    tint = vec4(toLinear(col.rgb), col.a);

    float fade = 1.0;
#ifdef RECEIVE_SHADOWS
    fade = smoothstep(0.75, 0.95, length(playerPos) / shadowDistance);
    shadowClip = shadowClipPos(playerPos, foliage > 0.5 ? f.lightDir : N);
#endif
    float eGain = EMISSIVE_STRENGTH * keep * sqrt(f.exposure) * 0.5;   // emitters adapt less than the scene
    misc = vec4(emissive * eGain, fade, smoothstep(0.82, 0.96, skyLM), glow);

#ifdef TRANSLUCENT
    sunDirV   = f.sunDir;
    lightDirV = f.lightDir;
    directCol = f.direct;
    waterData.yzw = vec3(skyLM, fogAmt, f.exposure);
    vec3 hd = normalize(vec3(playerPos.x, 0.0, playerPos.z) + vec3(1e-4));
    vec3 ex = GRADE_TINT * f.exposure;
    skyHorV = nightShift(horizonRadiance(hd, f.sunDir), f.night) * ex;
    skyZenV = nightShift(zenithRadiance(f.sunDir), f.night) * ex;
#endif
}
#endif

// =========================================================================== FRAGMENT
#ifdef FSH
uniform sampler2D gtexture;
uniform float alphaTestRef;
#ifdef ENTITY
uniform vec4 entityColor;
#endif
#include "/lib/shadows.glsl"
#include "/lib/tonemap.glsl"
#ifdef TRANSLUCENT
vec2 waveGrad(vec2 p, vec2 d, float k, float a, float s, float t) {
    return d * (a * k * cos(dot(d, p) * k + t * s));
}
vec3 waterNormal(vec3 wp) {
    vec2 p = wp.xz;
    float t = frameTimeCounter;
    vec2 g = waveGrad(p, vec2( 0.80,  0.60), 0.90, 0.050, 1.10, t)
           + waveGrad(p, vec2(-0.60,  0.80), 1.70, 0.025, 1.70, t)
           + waveGrad(p, vec2( 0.31, -0.95), 3.10, 0.012, 2.30, t);
    g *= WAVE_STRENGTH;
    return normalize(vec3(-g.x, 1.0, -g.y));
}
#endif

void main() {
    vec4 albedo = texture2D(gtexture, texcoord);
#ifndef NO_ALPHA_TEST
    if (albedo.a < alphaTestRef) discard;
#endif
    albedo.rgb = toLinear(albedo.rgb) * tint.rgb;
    float alpha = albedo.a * tint.a;
#ifdef ENTITY
    albedo.rgb = mix(albedo.rgb, toLinear(entityColor.rgb), entityColor.a);
#endif
#if DEBUG_VIEW == 2
    albedo.rgb = vec3(0.45);
#endif

    float shadow = misc.z;
#ifdef RECEIVE_SHADOWS
    if (misc.y < 0.999 && dot(lightDirect, vec3(1.0)) > 1e-6)
        shadow = mix(sampleShadow(shadowClip), misc.z, misc.y);
#endif
#if DEBUG_VIEW == 5
    gl_FragData[0] = vec4(vec3(shadow), 1.0);
    return;
#endif

    vec3 direct = lightDirect * shadow;
    vec3 color = albedo.rgb * (lightAmb + direct);
    // transmitted light is filtered twice by the leaf -> deeper, more saturated yellow-green
    color += albedo.rgb * sat(albedo.rgb * 3.5) * direct * misc.w;

    if (misc.x != 0.0) {
        float m = misc.x < 0.0 ? 1.0 : smoothstep(0.10, 0.45, max(albedo.r, max(albedo.g, albedo.b)));
        color += albedo.rgb * (m * abs(misc.x));
    }

    color += fogAdd;

#ifdef TRANSLUCENT
    if (waterData.x > 0.5) {
        vec3 V = normalize(worldPos - cameraPosition);
        vec3 N = normalW;
  #ifdef WATER_WAVES
        if (N.y > 0.5) N = waterNormal(worldPos);
  #endif
        if (isEyeInWater == 1) N = -N;                       // surface seen from below
        float F = 0.02 + 0.98 * pow5(1.0 - sat(dot(N, -V)));
        vec3 R = reflect(V, N);
        R.y = max(R.y, 0.0);
        float keep = 1.0 - waterData.z;
        vec3 refl = mix(skyHorV, skyZenV, sqrt(R.y)) * (smoothstep(0.40, 0.95, waterData.y) * keep);
        float sp = sat(dot(R, lightDirV));
        sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; sp *= sp; // ^256
        vec3 spec = directCol * (sp * 90.0 * shadow * keep);
        vec3 body = albedo.rgb * 0.10 * (lightAmb + direct);
        color = mix(body, refl, F) + spec + fogAdd;
        alpha = mix(WATER_OPACITY, 1.0, F);
    }
#endif

    /* RENDERTARGETS: 0 */
    gl_FragData[0] = vec4(display(color), alpha);
}
#endif
