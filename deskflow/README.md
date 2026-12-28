# DeskFlow — V2 foundation (Flutter + Supabase)

DeskFlow is a multi-tenant project and team workspace for Windows and Android.

## Current implemented modules

- Authentication and first-organization onboarding.
- Three fixed roles: admin, manager, employee.
- Projects and project membership.
- Task creation, assignment, Kanban status updates, and in-app notifications.
- Team directory, presence, and expiring invitations.
- Private project documents with signed download URLs.
- Activity feed and basic operational reports.
- Supabase Realtime for task, activity, notification, and profile updates.

## Security model

PostgreSQL RLS is the enforcement layer; UI role checks are only for usability.
Tenant checks cover organization membership and relationships between projects,
members, tasks, documents, and notification recipients. Storage paths use:

`{organization_id}/{project_id}/{generated_filename}`

The `documents` bucket is private. Do not make it public or ship a service-role
key in the Flutter application.

## Project layout

- `supabase/migrations/001_initial_schema.sql` — base schema, RLS, helper functions, Realtime.
- `supabase/migrations/002_storage.sql` — private Documents bucket and initial policies.
- `supabase/migrations/003_v2_foundation_onboarding.sql` — invitation schema and onboarding RPCs.
- `supabase/migrations/004_v2_security_and_onboarding.sql` — tenant relationship hardening and RPC reconciliation.
- `supabase/migrations/005_invite_policy_cleanup.sql` — legacy invitation policy cleanup.
- `supabase/migrations/006_invite_sender_cleanup.sql` — manager/admin invitation rollback permission.
- `supabase/functions/invite-user/index.ts` — authenticated server-side invitation creation.
- `flutter_app/` — Flutter application source.

## Setup

1. Back up an existing Supabase database.
2. For a fresh database, apply migrations `001` through `006` in numeric order.
   The connected DeskFlow project reviewed for this package already has the
   V2 hardening migrations applied.
3. Deploy the Edge Function:
   `supabase functions deploy invite-user`
4. Configure these Supabase Edge Function secrets (never put them in Flutter):
   - `RESEND_API_KEY` — API key from Resend.
   - `RESEND_FROM_EMAIL` — sender address on a domain verified in Resend, e.g. `DeskFlow <noreply@example.com>`.
   - `DESKFLOW_APP_URL` — the real hosted DeskFlow application URL.
5. Redeploy `invite-user` after configuring the secrets. The function creates the
   invitation and sends its email server-side through Resend; the Flutter app never
   receives the Resend API key.
6. Run `flutter pub get`, `flutter analyze`, and `flutter test`, then build
   Windows and Android using the instructions in `DESKFLOW_WINDOWS_ANDROID_GUIDE.md`.

## Scope and validation

This package is a Projects/Tasks/Team/Documents/Activity/Reports foundation.
It is not yet a complete ERP, CRM, HR, or Finance platform.

Source changes and database policy/function presence were reviewed. The current
execution environment does not contain Flutter/Dart, Android SDK, or Windows
build tools, so Flutter compilation, tests, and native release builds have not
been run here. Complete end-to-end checks with separate users in two
organizations before production rollout.
