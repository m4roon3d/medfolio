# medfolio — notes for Claude

Flutter app (Android + web) for keeping blood tests, scans and other medical reports, with AI explanations. Lab reports (`Report.isLab`) feed the marker trends; scans and other reports keep findings, impression and a plain-language summary. Code lives in `lib/`; `android/` and `web/` are generated in CI by `tool/setup_platforms.sh` and are not committed.

- State: `lib/store.dart` (shared_preferences, on-device only). Never add a server or analytics.
- AI: `lib/ai.dart` calls Gemini or Claude directly with the user's own key.
- Never commit health data, backups, keystores or keys.

## Ship
target: android-apk + github-pages
merge: direct-to-main
checks: flutter analyze --no-fatal-infos --no-fatal-warnings; flutter test (CI, after tool/setup_platforms.sh)
release: each push to main publishes GitHub release build-N with the APK and deploys the web app to Pages
- Icon: the Pulse ring art lives in `tool/brand/pulse_ring.py`; run it (needs cairosvg) to rewrite every PNG in `assets/brand/`. `MedfolioLogo` in `lib/brand.dart` shows it in the app.
