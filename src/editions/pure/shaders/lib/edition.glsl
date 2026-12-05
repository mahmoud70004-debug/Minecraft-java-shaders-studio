// Harvex Pure — edition look parameters. (c) 2026 Pottsfield Studio. All rights reserved.
// "Golden realism": warm low-angle sunlight, soft blue-tinted shadows, deep blue moonlit nights.
// Other editions override only this file (+ optionally shaders.properties).
#ifndef HX_EDITION
#define HX_EDITION

#define EDITION_PURE
const float GRADE_CONTRAST   = 1.06;   // linear contrast around mid-grey
const float GRADE_SCURVE     = 0.25;   // filmic S-curve: deeper blacks, brighter highlights, same mid-tones
const float GRADE_SATURATION = 1.12;
const float GRADE_LIFT       = 0.005;  // black floor (lower = deeper blacks)
const vec3  GRADE_TINT       = vec3(1.04, 1.00, 0.95);
const vec3  SUN_TINT         = vec3(1.00, 0.91, 0.76);
const vec3  NIGHT_COLOR      = vec3(0.40, 0.64, 1.50);  // moonlit night colour shift (blue)

#endif
