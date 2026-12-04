/*
 * OptiShade — aerial perspective + medium fog, evaluated per vertex.
 * (c) 2026 Pottsfield Studio. All rights reserved.
 */
#ifndef OS_FOG
#define OS_FOG

void computeFog(vec3 playerPos, vec3 sunDir, vec3 ambient, float borderFog, out vec3 fogCol, out float fogAmt) {
    float dist = length(playerPos);
    vec3 dir = playerPos / max(dist, 1e-4);
    fogCol = skyRadiance(vec3(dir.x, max(dir.y, 0.0), dir.z), sunDir);

    float altitude = playerPos.y + cameraPosition.y;
    float density  = FOG_DENSITY * mix(0.0011, 0.0065, rainStrength) * exp2(-max(altitude - 64.0, 0.0) * 0.012);
    fogAmt = 1.0 - exp(-dist * density);
#ifdef BORDER_FOG
    fogAmt = max(fogAmt, smoothstep(far * 0.70, far, dist) * borderFog);
#endif

    if (isEyeInWater == 1) {                    // underwater
        fogCol = vec3(0.010, 0.060, 0.080) * (luma(ambient) + 0.05);
        fogAmt = 1.0 - exp(-dist * 0.075);
    } else if (isEyeInWater == 2) {             // lava
        fogCol = vec3(1.2, 0.30, 0.03);
        fogAmt = 1.0 - exp(-dist * 1.2);
    } else if (isEyeInWater == 3) {             // powder snow
        fogCol = vec3(0.55, 0.62, 0.72) * (luma(ambient) + 0.1);
        fogAmt = 1.0 - exp(-dist * 0.9);
    }
    fogAmt = max(fogAmt, (1.0 - exp(-dist * 0.45)) * blindness);
    fogCol *= 1.0 - blindness;
}

#endif
