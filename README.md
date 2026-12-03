# DiffMate — Android text & file comparison utility

DiffMate is a local-first Flutter Android app with a Node.js API for required email/password sign-in. Version 1 focuses on a usable text comparison workflow: compare text, import text files from your computer/emulator, view line changes, edit/recompare, swap inputs, merge, copy/export, automatically save local history, and see Free/Pro billing plans.

## Features implemented in this starter
- Flutter/Dart Android client organized by feature and shared layers
- Text compare with line-level LCS-based diff and word-level changed spans for paired changed lines
- Image comparison with a pixel difference map and changed-pixel percentage, processed locally
- Side-by-side and unified result modes
- Ignore case / whitespace options, hide unchanged lines
- Import text-based files, compare images pixel-by-pixel, extract selectable text from PDFs and paragraphs from Word `.docx` files, compare Excel `.xlsx` cell values across worksheets, and locally OCR images or scanned PDF pages via Android document picker (`file_picker`); legacy `.doc`/`.xls` files are not supported
- Automatically save comparisons to local history (SQLite via sqflite), delete history, reopen saved entries
- Merge changed text by choosing Original or Revised, copy/share results, and export a `.txt` diff through Android's Save As dialog
- Required email/password registration and sign-in against API; no Google login
- Free and Pro ($10/month) plan UI and Google Play Billing wiring scaffold
- Node/TypeScript REST API, JWT auth, PostgreSQL/Prisma schema, health, account, and Pro-gated comparison sync endpoints

## Not yet production-configured
Google Play product ID, Play Console subscription product, signing, server secrets, deployed HTTPS API URL, PostgreSQL instance, and Play purchase verification must be configured by you. Cloud sync is opt-in and requires the authenticated account's server-side plan to be `PRO`; the client cannot grant that plan. Purchase UI wiring uses the Flutter `in_app_purchase` plugin, but server-side purchase verification is not implemented yet, so a Play purchase will not activate Pro until that verification is added and configured. Do not deploy cloud sync over plain HTTP.

## Run backend
1. Install Node.js 20+ and PostgreSQL.
2. `cd backend && cp .env.example .env` and fill values.
3. `npm install`
4. `npm run db:generate && npx prisma migrate dev`
5. `npm run dev`
6. The API defaults to `http://localhost:4000`; Android emulator uses `http://10.0.2.2:4000` for development. Configure a public HTTPS API URL for release builds.

## Run Flutter
1. Install Flutter stable and Android SDK.
2. From `frontend`, run `flutter pub get`.
3. For emulator, API base URL defaults to `http://10.0.2.2:4000`. For a physical phone, use your computer's LAN IP during development. For release builds, pass the deployed HTTPS endpoint with `--dart-define=API_BASE_URL=https://your-api.example`.
4. `flutter run`

## Files from your computer
The app uses Android's system picker through `file_picker`. It imports text files, compares PNG/JPEG/WebP images pixel-by-pixel, extracts selectable text from PDFs and paragraphs from Word `.docx` files, compares cell values from Excel `.xlsx` worksheets, and runs on-device OCR on images and scanned PDF pages. OCR supports Latin, Chinese, Devanagari, Japanese, and Korean scripts; OCR input is limited to 30 MB, 8 megapixels per image, and 50 PDF pages. The difference map marks changed pixels in magenta; comparisons are exact and do not account for visual similarity or alignment. It does not compare spreadsheet formatting or calculate formulas; legacy `.doc`/`.xls` files are not supported. Excel import is limited to 250,000 cells. On an emulator, files can be selected from the emulator's Downloads or shared locations. To move PC files into emulator storage, drag a file onto the running emulator or use Android Studio Device Explorer, then use Import in DiffMate and select the file from Downloads. The app cannot directly browse the host PC's filesystem (Android sandbox limitation).

## Free vs Pro
- Free: local text comparisons, image pixel comparison, OCR for images and scanned PDF pages, import text files and selectable PDF/Word text, compare Excel `.xlsx` cell values, line/word differences, options, local history, merge, copy/export/share.
- Pro ($10/month planned): opt-in cloud synchronization of saved comparisons across devices; cloud sync uploads comparison text and syncs deletions. AI explanations remain planned.
- Cloud sync is implemented in the app and API but is locked unless the server confirms the account's plan is `PRO`. Google Play purchase verification is not yet implemented; configure it before expecting subscriptions to unlock sync.
- Billing product ID placeholder: `diffmate_pro_monthly`. Create it in Play Console and update `mobile/lib/core/config/app_config.dart`.

## API security notes
Use a strong JWT secret and HTTPS in production. The backend uses password hashing, validation, rate limiting, helmet, and token expiration. Do not expose secrets in the mobile app. Add server-side Google Play purchase verification before production entitlements.
