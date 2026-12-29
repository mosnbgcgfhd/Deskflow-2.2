# DeskFlow — Additive Features Overlay

هذه الحزمة مصممة كإضافة فقط. لا تستبدل مجلد `lib` بالكامل ولا تحذف أي ملف من المشروع الأصلي.

## محتويات الحزمة
- `lib/services/deskflow_connectors_service.dart`: عميل Flutter للـ Edge Function الحالية `deskflow-connectors` (Version 14).
- `lib/screens/connectors/connectors_screen.dart`: واجهة ربط Google Calendar وGoogle Drive وGitHub وTelegram.
- `lib/services/openrouter_model_service.dart`: جلب قائمة موديلات OpenRouter عبر Edge Function آمنة.
- `lib/widgets/ai_model_picker.dart`: عنصر اختيار موديل قابل لإعادة الاستخدام.
- `supabase/functions/openrouter-models/index.ts`: Edge Function جديدة تعرض قائمة الموديلات دون كشف مفتاح OpenRouter.
- `supabase/migrations/20261230090000_ai_conversation_model.sql`: migration إضافية لحفظ الموديل على مستوى المحادثة.
- `INTEGRATION_NOTES_AR.md`: خطوات دمج محافظة على كل الميزات الموجودة.

## مهم قبل الدمج
هذه الملفات إضافية ولا تستبدل `AppShell` أو `DeskFlowAiScreen` أو `SettingsScreen`. يجب إضافة عنصر Connectors إلى قائمة التنقل الموجودة، وإضافة عنصر اختيار الموديل إلى شاشة AI الحالية حسب تعليمات الدمج. لا يوجد أي حذف أو استبدال لميزات قديمة داخل هذه الحزمة.

تمت مواءمة أسماء الـ Edge Function الحالية مع `deskflow-connectors` الموجودة على Supabase. لم يتم تعديل Supabase أو نشر Edge Function من هذه الحزمة.
