# بروتوكول الاختبار على الموبايل

> التطوير بيتم بعيد عن الجهاز، والاختبار على جهازك. عشان كل دورة تطوير تكون مفيدة، محتاجين **نفس المشهد ونفس الإعدادات** في كل مرة.

## 1. التجهيز (مرة واحدة)

**Mojo Launcher**
- إصدار **Fabric 1.20.4**.
- الـ Renderer: جرّب **LTW** الأول (متخصص في الشيدرز). لو ما اشتغلش، جرّب **Zink** (عن طريق إضافة Mali).
- الذاكرة: حوالي نص رام الجهاز.
- لو فيه خيار **Resolution scale** في الـ launcher: ابدأ بـ 60%. ده أقوى إعداد بيرفع الفريمات.

**المودات (فولدر mods)**
- Fabric API (لـ 1.20.4)
- Sodium **0.5.8**
- Iris **1.7.2**
- اختياري لتخفيف الحِمل على المعالج (ضيفهم واحد واحد): FerriteCore و ModernFix و ImmediatelyFast و EntityCulling و Lithium

**إعدادات اللعبة**
- Render distance: **6** · Simulation distance: **5**
- Clouds: Fast · Particles: Decreased · Entity shadows: Off
- Max framerate: Unlimited · VSync: Off

**تثبيت الشيدر:** حط ملف `OptiShade-Pure-v0.1.0-mc1.20.4.zip` جوه فولدر `shaderpacks`، من غير ما تفك الضغط.

## 2. مشهد الاختبار الثابت

1. اعمل عالم جديد: **Seed = `optishade`**، النوع Default، و **Cheats ON**.
2. نفّذ الأوامر دي:
   ```
   /gamerule doDaylightCycle false
   /weather clear
   /tp @s 0 ~ 0
   ```
3. لكل حالة، ثبّت الكاميرا ناحية الشمس وخد Screenshot بالـ F3 (عشان يبان رقم الـ FPS):

| # | الأمر | الحالة |
|---|---|---|
| A | `/time set 6000` | الضهر |
| B | `/time set 12000` | الغروب (الأهم لأشعة الشمس والسماء) |
| C | `/time set 18000` | الليل |
| D | `/time set 6000` + بص على مية أو بحر | الماء |
| E | كهف أو تحت شجر كثيف | الظلال والإضاءة الداخلية |

## 3. قياس الأداء

اقرأ الـ FPS بعد **15 ثانية** من الوقوف في المكان (عشان الرقم يستقر)، في الحالة A:

| الإعداد | FPS |
|---|---|
| من غير شيدر (Shaders OFF) | |
| OptiShade — LITE | |
| OptiShade — BALANCED | |
| OptiShade — CINEMATIC | |

> ⚠️ الموبايل بيسخن وبيبطّأ نفسه (thermal throttling). قيس والجهاز بارد، ومش على الشاحن.

## 4. لو الشيدر ما اشتغلش أو ظهرت ألوان غلط

- ابعت ملف `logs/latest.log` من فولدر `.minecraft` بتاع الـ launcher. أخطاء ترجمة الشيدر بتتسجل فيه.
- لو بتستخدم MobileGlues، فيه كمان `/sdcard/MG/latest.log`.
- جرّب **Debug View** من إعدادات الشيدر:
  - **Sun shaft mask:** يعرض قناع أشعة الشمس بس.
  - **Lighting only:** يعرض الإضاءة والظلال من غير ألوان الـ textures.

## 5. نموذج التقرير (انسخه وابعته)

```
Build: OptiShade Pure v0.1.0
Renderer: LTW / Zink / MobileGlues
Resolution scale: __%   Render distance: __
FPS — OFF: __ | LITE: __ | BALANCED: __ | CINEMATIC: __
اشتغل؟ نعم/لا  — لو لا: (أرفق latest.log)
مشاكل بصرية: (مع صور A–E)
ملاحظات على الشكل مقارنة بالمراجع:
```
