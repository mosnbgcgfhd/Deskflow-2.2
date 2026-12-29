# خطوات الدمج الآمن

## 1) إضافة الملفات
انسخ محتويات `lib/` إلى نفس المسارات داخل:
`deskflow/flutter_app/lib/`

لا تستبدل أي مجلد كامل.

## 2) Connectors
في `AppShell` الحالي:
- أضف route باسم `connectors` إلى قائمة عناصر التنقل، مع أيقونة `Icons.link_outlined`.
- أضف ترجمة عربية للعنوان: `الربط والتكاملات`.
- اسمح بفتح الشاشة حسب صلاحية `org.settings.manage` أو صلاحية تكاملات مخصصة إن كانت موجودة في permission catalog.
- اربط route بالشاشة:
  `ConnectorsScreen()`
- لا تحذف أو تعِد ترتيب عناصر التنقل الحالية، ولا تغيّر منطق الـ bottom navigation.

الشاشة تستخدم `deskflow-connectors` actions الموجودة في Version 14:
`status`, `start`, `disconnect`, `telegram-configure`.
OAuth يفتح رابط التفويض الذي يرجع من السيرفر باستخدام `url_launcher`.
Telegram يحتاج Chat ID فقط؛ Bot Token يظل في Supabase Secrets.

## 3) اختيار موديل AI
- أضف `AiModelPicker` في شريط عنوان `DeskFlowAiScreen` الحالي، بجوار سجل المحادثات.
- استخدم `OpenRouterModelService` لتحميل الموديلات.
- عند بدء محادثة جديدة، مرّر الموديل المختار مع أول رسالة إلى `deskflow-ai` باسم `model`.
- عند فتح محادثة سابقة، اقرأ `model` من `ai_conversations` وثبّته لهذه المحادثة.
- لا تغيّر الموديل المحفوظ لمحادثة قائمة عند تغيير الاختيار الافتراضي في Settings.
- لا تضع `OPENROUTER_API_KEY` في Flutter إطلاقًا.

**ملاحظة تنفيذية مهمة:** Edge Function `deskflow-ai` المنشورة حاليًا Version 23 لا تقرأ `model` من body، بل تستخدم `OPENROUTER_MODEL`. لذلك اختيار الموديل لن يؤثر على الطلبات حتى يتم تحديث function لتتحقق من الموديل وتستخدمه وتخزنه على المحادثة. لا تنشر تعديلًا غير مراجع فوق Version 23.

## 4) إعدادات الموديل
أضف `AiModelPicker` داخل قسم DeskFlow AI في `SettingsScreen` كاختيار افتراضي للمحادثات الجديدة. لا تستبدل شاشة الإعدادات أو تزيل اللغة/المظهر/الإشعارات/كلمة المرور.

## 5) Dark Theme / Navigation Drawer
في `AppShell._navigation` استخدم ألوان الثيم بدل الاعتماد على لون افتراضي غير مضمون:
- لون النص: `Theme.of(context).colorScheme.onSurface`
- لون الأيقونة: `Theme.of(context).colorScheme.onSurfaceVariant`
- العنصر المحدد: `Theme.of(context).colorScheme.primary`
- خلفية Drawer: `Theme.of(context).colorScheme.surface`

تأكد من ضبط `ListTileThemeData` داخل ThemeData إن لزم. هذا يجعل نصوص القائمة والأيقونات واضحة في الثيمين.

## 6) Migration
Migration الموجودة تضيف `model` فقط إلى `ai_conversations` باستخدام `IF NOT EXISTS`. لا تطبقها قبل مراجعة اسم الجدول/العمود مع schema الحالي. لا يوجد تغيير في RLS أو الصلاحيات.
