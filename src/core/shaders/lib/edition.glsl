// Harvex Shaders — edition look parameters (overridden by src/editions/<id>/shaders/lib/edition.glsl)
#ifndef HX_EDITION
#define HX_EDITION

#define EDITION_CORE
const float GRADE_CONTRAST   = 1.00;
const float GRADE_SCURVE     = 0.00;                    // filmic S-curve amount
const float GRADE_SATURATION = 1.00;
const float GRADE_LIFT       = 0.00;                    // display-space black lift (film look)
const vec3  GRADE_TINT       = vec3(1.00, 1.00, 1.00);  // white balance applied before the tonemap
const vec3  SUN_TINT         = vec3(1.00, 1.00, 1.00);  // colour of direct sunlight
const vec3  NIGHT_COLOR      = vec3(0.55, 0.75, 1.30);  // scotopic (moonlit) colour shift

#endif
