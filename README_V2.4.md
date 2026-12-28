# DeskFlow V2.4 — Upgrade Pack

This is an overlay for the existing repository `mosnbgcgfhd/Deskflow-2.2`, not a standalone app.
Copy the contents of `deskflow/` into the existing `deskflow/` folder and replace matching files.
Do not delete the existing project or unrelated files.

## Included
- Brevo-based `invite-user` Edge Function (Resend is no longer used by this function).
- Animated branded startup/loading screen.
- Password visibility controls on sign-in, organization sign-up, and invitation join forms.
- Full in-app notification centre with unread filter, mark-read, mark-all-read, and realtime refresh.
- AI conversation history UI using the existing `ai_conversations` and `ai_messages` tables and service.
- Settings upgrades: language, light/dark/system theme, account password update, notification preferences.
- User preference migration for notification settings.
- AI Edge Function source patch to keep GitHub source aligned with the deployed provider-compatibility fix.

## Required Supabase Secrets
- `BREVO_API_KEY`
- `BREVO_FROM_EMAIL` — must be an approved/verified sender in Brevo.
- `OPENROUTER_API_KEY`
- `OPENROUTER_MODEL` (optional; current project uses `openrouter/free`)

`DESKFLOW_APP_URL` is optional until you publish the web app. The invite function no longer requires it.

## Supabase changes already applied
- `invite-user` was deployed to Supabase as version 17 and now sends via Brevo.
- `deskflow-ai` was deployed to Supabase as version 12 with improved OpenRouter response parsing.
- The `notification_preferences` column was added to `user_preferences`.
- Notification category storage and a database trigger now enforce the recipient's notification preferences, including when notifications are inserted server-side.
- The SQL migration is included for source-control history and is safe to re-run.

## Keep AI source in sync
The file `AI_FUNCTION_V12.patch` updates the repository copy of `deskflow-ai/index.ts`.
From the repository root, apply it with:
`git apply AI_FUNCTION_V12.patch`

If you do not use Git locally, open `deskflow/supabase/functions/deskflow-ai/index.ts` in GitHub and make the same three changes described by the patch. Do not redeploy the old source over the live V12 function.

## Deploy Edge Function
The production `invite-user` function is already on version 17. The included source is for GitHub/local source synchronization. Deploy it after you confirm the Brevo sender is verified.

## Build and test
From `deskflow/flutter_app`:
- `flutter pub get`
- `flutter analyze`
- `flutter test`
- `flutter build windows`
- `flutter build apk`

Important: this environment did not have the Flutter SDK, so a Windows build, Android build, and device-level test have NOT been run here. Test on both targets before distributing the release.
