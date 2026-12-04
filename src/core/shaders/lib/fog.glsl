/*
 * Harvex Shaders — aerial perspective + medium fog, evaluated per vertex.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 *
 * Returns fog radiance ALREADY multiplied by the fog amount and exposure, so the fragment
 * shader only does   colour * (1 - amount) + fogAdd   (and the (1 - amount) is folded into
 * the vertex light colours too).
 */
#ifndef HX_FOG
#define HX_FOG

// out fogAdd: exposed fog radiance * amount, return value: fog amount (0..1)
float computeFog(vec3 playerPos, Frame f, float borderFog, out vec3 fogAdd) {
    float dist = length(playerPos);
    vec3 dir = playerPos / max(dist, 1e-4);
    vec3 fogCol = nightShift(horizonRadiance(dir, f.sunDir), f.night) * (GRADE_TINT * f.exposure);

    float altitude = playerPos.y + cameraPosition.y;
    float density  = FOG_DENSITY * mix(0.0016, 0.0070, rainStrength) * exp2(-max(altitude - 64.0, 0.0) * 0.012);
    density *= 1.0 + NIGHT_FOG * f.night * 6.0 + NIGHT_FOG * (1.0 - hxDay) * 1.5;  // blue night mist
    float fogAmt = 1.0 - exp2(-dist * density * 1.442695);
#ifdef BORDER_FOG
    fogAmt = max(fogAmt, smoothstep(far * 0.70, far, dist) * borderFog);
#endif

    if (isEyeInWater == 1) {                    // underwater
        fogCol = vec3(0.010, 0.060, 0.080) * (luma(f.ambient) + 0.05 * f.exposure);
        fogAmt = 1.0 - exp2(-dist * 0.108);
    } else if (isEyeInWater == 2) {             // lava
        fogCol = vec3(1.2, 0.30, 0.03) * 0.5;
        fogAmt = 1.0 - exp2(-dist * 1.73);
    } else if (isEyeInWater == 3) {             // powder snow
        fogCol = vec3(0.55, 0.62, 0.72) * (luma(f.ambient) + 0.1 * f.exposure);
        fogAmt = 1.0 - exp2(-dist * 1.3);
    }
    fogAmt = max(fogAmt, (1.0 - exp2(-dist * 0.65)) * blindness);
    fogCol *= 1.0 - blindness;
    fogAdd = fogCol * fogAmt;
    return fogAmt;
}

#endif
