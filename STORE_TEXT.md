# [LiteTerrain on the Godot Asset Store](https://store.godotengine.org/asset/alsahly/lite-terrain/)

[Source](https://github.com/shadialsahli/godot-lite-terrain) · MIT · Godot 4.7.1 – 4.8

## LiteTerrain 0.4.3

### Expand a map without stretching your work

In **Generate terrain**, select a larger size and leave **Keep heights when expanding** enabled. Going from 64 to 128 or 256 meters adds land along local +X and +Z. The original ground, collision surface, painted layers and plants stay in place. New land starts with the first texture and blends into the generated heights over the first 16 meters.

Turn the option off to regenerate heights across the whole map. Downsizing still scales paint and plant positions to fit. This update cannot reconstruct a map stretched and saved in an older version.

### Replace terrain textures

Choose **Edit images → Choose image** under the layer you want to replace. The swatches and painted areas update together, including after reimporting an image under the same name. An invalid image leaves the previous texture in place and shows a message. Texture changes and expansion support undo and redo.

### Installing the update

Back up your project, close Godot, replace `addons/lite_terrain` and reopen the project. The GitHub package now includes the missing plugin entry script. Tested on Windows with Godot 4.7.1, 4.7.2 and 4.8, including full-map and player-following collision. Android hardware remains untested.

---

### توسيع الخريطة مع الحفاظ على عملك

من «توليد تضاريس» اختر حجمًا أكبر واترك «حفظ الارتفاعات عند التوسيع» مفعّلًا. عند الانتقال من 64 إلى 128 أو 256 مترًا، تُضاف أرض جديدة باتجاه المحورين المحليين ‎+X و‎+Z. تبقى ارتفاعات الأرض القديمة وتصادمها والطلاء والنباتات في أماكنها. تبدأ المساحة الجديدة بالخامة الأولى وتتدرّج الارتفاعات في أول 16 مترًا منها.

ألغِ الخيار لإعادة توليد ارتفاعات الخريطة بالكامل. عند التصغير، يبقى الطلاء والنباتات موزّعين نسبيًا على الحجم الأصغر. إذا حفظت خريطة متمدّدة بإصدار سابق، استخدم نسخة احتياطية لاستعادة شكلها الأصلي.

### تبديل صور الخامات

من «تعديل الصور» اضغط «اختيار صورة» تحت الخامة المطلوبة. تتحدّث المعاينة والمناطق المرسومة معًا، حتى بعد إعادة استيراد صورة بالاسم نفسه. إذا تعذّر تحميل الصورة تظهر رسالة وتبقى الخامة السابقة. يمكنك التراجع عن تبديل الصور والتوسيع وإعادتهما.

### تثبيت التحديث

خذ نسخة احتياطية، أغلق Godot، استبدل مجلد `addons/lite_terrain` وأعد فتح المشروع. أضفنا ملف تشغيل الإضافة المفقود إلى حزمة GitHub. اختبرنا التحديث على Windows في Godot 4.7.1 و4.7.2 و4.8، بما في ذلك التصادم على كامل الخريطة وحول اللاعب. لم نختبره على هاتف Android فعلي.
