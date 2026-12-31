# medfolio

Keep blood tests, scans, ECGs and other medical reports in one place. See which lab markers are out of range and how each one changed, get scan findings explained in plain words, and ask AI why results may have moved and what could help.

- **Android app** — download the latest APK from [Releases](../../releases/latest).
- **Web app** — https://m4roon3d.github.io/medfolio/

## Features

- Five tabs: **Overview** (summary and body-system grid, what changed), **Attention** (out-of-range markers, worst first), **Markers** (searchable table with trends), **AI insights** (health brief and chat), **Records** (lab tests, scans and other reports).
- Add any record from a **PDF, photo or pasted text**: the AI recognises lab tests (every value and reference range) and scans/other reports (findings, impression, plain-language summary, points to discuss); you check and save.
- Per-marker trend chart with the normal range shaded, plus **Why & fixes** explanations.
- **AI provider switch**: Gemini (free tier) or Claude (paid per use), with your own API key.
- **Private by design**: reports and keys stay on the device. Export/import a backup file to move data between phone and web.
- **Units that line up**: results in mg/dL and mmol/L (and other common pairs) join one trend; unknown units are placed by their own lab range or kept apart.
- **Fix misread values**: correct a value, unit or range before saving or on any saved report.
- **Multi-page reports**: add several photos or files and read them as one record.
- **Tests due**: when each test group is due again, from common recheck gaps and advice printed on your reports.
- **Doctor visit summary**: one PDF with results outside range, trends, recent scans, tests due and questions to ask, to print, save or share.
- **Protected backups**: optional passphrase (PBKDF2 + AES-256-GCM); backups include AI chats.
- **App lock** (Android): fingerprint, face or phone PIN to open the app.
- Light and dark themes.

medfolio is for understanding results, not for diagnosis. Always confirm with a doctor.

## Develop

Flutter (stable). Platform folders are generated, not committed:

```bash
bash tool/setup_platforms.sh   # flutter create + icons + signing patch
flutter run -d chrome          # or an Android device
flutter test
```

## Ship
target: android-apk + github-pages
merge: direct-to-main
checks: flutter analyze, flutter test (run in CI after tool/setup_platforms.sh)
release: every push to main builds the APK (GitHub release `build-N`) and deploys the web app to Pages

Release signing uses the `KEYSTORE_B64` and `KEYSTORE_PASSWORD` repository secrets, so new APKs install over old ones without losing data.
