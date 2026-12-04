# OptiShade — معمارية المحرك

> المحرك مشترك بين كل الإصدارات. الإصدار (Pure وغيره) بيغيّر **الشكل** بس: ملف `edition.glsl` وملف الخصائص، وأحيانًا تأثير خاص بيه. الأداء ثابت في كل الإصدارات.

## 1. القيود الحقيقية للجهاز المرجعي

| العنصر | القيمة | تأثيرها على التصميم |
|---|---|---|
| المعالج | Helio G99 (2×A76 + 6×A55) | الـ CPU هو عنق الزجاجة: Java + طبقة الترجمة + عدد الـ draw calls |
| كارت الشاشة | Mali-G57 MC2 (Valhall، tile-based) | الـ bandwidth أغلى من الحسابات. كل pass على الشاشة كلها مكلف جدًا |
| الـ API | OpenGL 3.2 مترجم إلى GLES 3.x (LTW / MobileGlues) | ممنوع compute shaders و SSBO و image load/store و textureGather |
| الإصدار | Iris 1.7.2 + Sodium 0.5.8 على 1.20.4 | آخر إصدار Iris متاح للنسخة دي |

## 2. قواعد الأداء (إلزامية لكل كود جديد)

1. **Forward فقط:** مفيش G-buffer ولا deferred pass. كل بكسل بيتلوّن مرة واحدة ويتكتب مرة واحدة في target واحد بصيغة `R11F_G11F_B10F` (4 بايت).
2. **إضاءة محسوبة في الـ Vertex shader (Vertex-hoisted lighting):** ألوان الشمس والسماء والمشاعل والضباب كلها بتتحسب لكل vertex. وجوه البلوكات مسطحة وعرضها بلوك واحد، فالنتيجة مطابقة بصريًا للحساب لكل بكسل. الـ fragment shader للتضاريس = قراءة texture واحدة + قراءة ظل واحدة بس.
3. **مفيش `discard` في التضاريس الصلبة:** البرنامج `gbuffers_terrain_solid` بيحافظ على early-Z، وده مهم جدًا لكروت الموبايل.
4. **الظلال:** shadow map واحدة مع distortion و hardware PCF (قراءة واحدة = فلترة 2×2 مجانية). تحويل الإحداثيات لفضاء الظل والـ normal-offset bias بيتعملوا في الـ vertex. وكمان `shadowDistanceRenderMul = 1` عشان يترسم في الظل بس الـ chunks اللي جوه مسافة الظلال، ومفيش entities في الظل (ما عدا اللاعب).
5. **أشعة الشمس (God rays) بربع عدد البكسلات:** `scale.composite=0.5`. الـ pass ده بيقرأ الـ depth بس ويكتب قناة 8-bit واحدة. اللون بيتضاف في الـ final.
6. **التعريض التلقائي (auto-exposure) من غير pass إضافي:** بيتحسب في الـ vertex shader بتاع final (٤ vertices بس)، من `eyeBrightnessSmooth` ونموذج السماء التحليلي.
7. **سماء تحليلية من غير ray marching ولا LUT:** Rayleigh + Mie + أوزون بمعادلات مغلقة. السماء بتترسم بهندسة السماء العادية نفسها ("sky cone"). مفيش pass على الشاشة كلها للسماء.
8. **أي ميزة تقيلة لازم يبقى ليها مفتاح** يقفلها بالكامل (`program.X.enabled`)، مش مجرد تخفيف لجودتها.

## 3. ترتيب الـ Passes (بروفايل BALANCED)

```
shadow       (depth فقط، 1024², 48 بلوك، تضاريس + اللاعب)          ← بيتشال بالكامل في LITE
gbuffers_*   (forward: السماء ← التضاريس ← الكيانات ← الماء/الزجاج ← السحب/المطر)
composite    (أشعة الشمس @ 0.5×0.5 viewport، قراءة depth فقط)     ← بيتشال بالكامل في LITE
final        (لون الأشعة + التعريض + ACES + التدريج + vignette + dither)
```

إجمالي الـ passes على الشاشة كلها: **1.25** (composite بربع المساحة + final).

## 4. الملفات

| الملف | الدور |
|---|---|
| `lib/settings.glsl` | كل خيارات المستخدم (Iris بيقراها وبيعمل منها قائمة الإعدادات) |
| `lib/atmosphere.glsl` | نموذج السماء والإضاءة الطبيعية. **متزامن** مع `tools/preview/atmosphere_preview.py` |
| `lib/lighting.glsl` | ألوان الشمس/القمر/السماء لكل frame، ومنحنى المشاعل |
| `lib/shadows.glsl` | الـ distortion والـ bias والـ PCF |
| `lib/fog.glsl` | الضباب الجوي، وضباب الماء والحمم والثلج |
| `programs/forward.glsl` | التضاريس والكيانات واليد والماء (حسب الـ defines) |
| `programs/sky.glsl` | السماء + قرص الشمس + النجوم |
| `programs/godrays.glsl` | قناع أشعة الشمس |
| `programs/final.glsl` | الصورة النهائية |
| `block.properties` | أرقام البلوكات (نباتات، أوراق، ماء، بلوكات مضيئة) |

## 5. إضافة إصدار جديد

```
src/editions/<id>/edition.json
src/editions/<id>/shaders/lib/edition.glsl       ← التدريج اللوني والهوية
src/editions/<id>/shaders/shaders.properties     ← (اختياري) بروفايلات مختلفة
```

أي ملف في الـ overlay بيستبدل الملف اللي بنفس الاسم في الـ core. وأمر `python3 tools/build.py` بيبني كل الإصدارات مرة واحدة.

## 6. معروف ومؤجل (v0.1)

- النذر والإند بيستخدموا إضاءة العالم الأساسي مؤقتًا (مؤجل حسب الخطة).
- مفيش انعكاسات SSR ولا bloom لحد ما نقيس الأداء الحقيقي على الجهاز.
- مفيش دعم PBR ولا Distant Horizons.
