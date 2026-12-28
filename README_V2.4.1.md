# DeskFlow V2.4.1 — Corrective Upgrade Pack

This is a small corrective overlay for `mosnbgcgfhd/Deskflow-2.2`, branch `main`.
It is NOT a complete project. Merge the folders into the existing `deskflow/` folder and replace only matching paths.

## Files included
- `deskflow/supabase/functions/deskflow-ai/index.ts`
  - Removes the strict JSON response-format requirement that some OpenRouter routed models reject.
  - Reads both string and multipart text content.
  - Handles fenced JSON and plain-text model responses safely.
  - Returns clearer provider/model errors without exposing secrets.
  - Preserves organization-scoped context, conversation history, usage tracking, rate limiting, and approval-only task proposals.
  - Default model is `openrouter/free`; an existing `OPENROUTER_MODEL` secret overrides it.
- `deskflow/flutter_app/pubspec.yaml`
  - Updates the application version to `2.4.1+24`.
- Three auth screens:
  - Sign in
  - Create organization
  - Join organization
  - Visible labels and common errors switch between Arabic and English based on the app language.

## Installation
1. Download and extract this ZIP.
2. Open the extracted `deskflow` folder.
3. Merge it into the existing repository's `deskflow` folder.
4. Replace the four matching files at their exact paths.
5. Delete the old root-level `AI_FUNCTION_V12.patch` from GitHub; it is obsolete.
6. Do not delete unrelated files or the existing `pubspec.lock`.

## Dependency lock file
The Flutter SDK was not available while preparing this package, so `pubspec.lock` has intentionally NOT been fabricated.
After merging, run from `deskflow/flutter_app`:
- `flutter pub get`
- `flutter analyze`
- `flutter test`

Commit the regenerated `pubspec.lock` only after `flutter pub get` completes successfully.

## Supabase deployment
The deployed Supabase `deskflow-ai` function is separate from the source file in GitHub.
After reviewing the replacement file, deploy it to the existing `deskflow-ai` function with JWT verification enabled.
Keep these secrets in Supabase only:
- `OPENROUTER_API_KEY`
- `OPENROUTER_MODEL` (optional; defaults to `openrouter/free`)

Never put API keys in Flutter source, GitHub, ZIP files, or chat messages.

## Release builds
After analysis and tests pass:
- `flutter build windows`
- `flutter build apk`

A successful ZIP integrity check is not a substitute for Flutter compilation or real Windows/Android testing. Those builds have not been run in this environment.
