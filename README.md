# DiffMate — Android Text & File Comparison Utility

DiffMate is a local-first Flutter Android app backed by a Node.js API with required email/password sign-in. It provides a complete text, document, spreadsheet, image, and OCR comparison workflow: compare text, import files from your computer or emulator, inspect line and word changes, edit and recompare, swap inputs, merge changes, copy/export/share results, automatically save local history, sync across devices in Pro, generate AI change explanations, and manage Free/Pro billing plans.

---

## Features

* **Architecture:** Flutter/Dart Android client organized by feature and shared layers, paired with a Node.js/TypeScript REST API using JWT authentication, PostgreSQL/Prisma, rate limiting, and Helmet.
* **Text & Diff Engine:** Line-level LCS diffing with word-level changed spans on paired lines, side-by-side and unified result views, ignore case/whitespace options, and a toggle to hide unchanged lines.
* **Multi-Format File & Image Comparison:** Import text files, compare PNG/JPEG/WebP images pixel-by-pixel with a magenta difference map and changed-pixel percentage, extract selectable text from PDFs and paragraphs from `.docx` files, compare `.xlsx` cell values across worksheets, and run on-device OCR on images and scanned PDF pages via Android's document picker (`file_picker`). Legacy `.doc` and `.xls` files are not supported.
* **Editing, Merging & History:** Edit and recompare inline, swap inputs, merge changed text by choosing Original or Revised, copy/share results, export `.txt` diffs via Android's Save As dialog, and automatically save or reopen entries in local SQLite (`sqflite`) history.
* **Authentication, Pro Features & Billing:** Required email/password registration and sign-in (no Google sign-in), Free and Pro ($10/month) plan UI with Google Play Billing (`in_app_purchase`), opt-in cloud comparison sync for `PRO` accounts, and Pro-gated AI change explanations powered by Gemini 3.5 Flash-Lite through the authenticated backend.

---

## Setup & Configuration

### Backend Setup

1. Install **Node.js 20+** and **PostgreSQL**.
2. Copy the environment template and fill in your values:
   ```bash
   cd backend && cp .env.example .env
   ```
3. Install dependencies:
   ```bash
   npm install
   ```
4. Generate the Prisma client and run migrations:
   ```bash
   npm run db:generate && npx prisma migrate dev
   ```
5. Start the development server:
   ```bash
   npm run dev
   ```
   The API defaults to `http://localhost:4000` (use `http://10.0.2.2:4000` from the Android emulator during local development, and configure a public HTTPS URL for release builds).
6. **Gemini API configuration:** For local AI testing with synthetic, non-sensitive text only, set `GEMINI_API_KEY` and `GEMINI_API_DATA_TIER=free-dev` in `backend/.env`. For production, use an active-billing Gemini API project, set `GEMINI_API_DATA_TIER=paid`, and set `GEMINI_API_AUDIENCE_CONFIRMED=true` only after confirming the service is not directed to or likely accessed by users under 18. Configure provider quotas and billing alerts, and keep API keys out of Flutter.

### Flutter Setup

1. Install **Flutter (stable)** and the **Android SDK**.
2. Install Flutter dependencies:
   ```bash
   cd frontend && flutter pub get
   ```
3. Point the app at your backend API:
   * **Emulator:** Defaults to `http://10.0.2.2:4000`.
   * **Physical device (dev):** Use your computer's LAN IP.
   * **Release builds:** Pass your HTTPS endpoint with `--dart-define=API_BASE_URL=https://your-api.example`.
4. Run the app:
   ```bash
   flutter run
   ```

---

## Files & Limits

Because Android sandboxes apps from browsing the host computer's filesystem directly, move files from your PC into the emulator's Downloads or shared storage (by dragging onto the running emulator or using Android Studio Device Explorer), then pick them via **Import** (`file_picker`).

* **OCR:** Supports Latin, Chinese, Devanagari, Japanese, and Korean scripts on images and scanned PDF pages. Limited to **30 MB**, **8 megapixels** per image, and **50 PDF pages**.
* **Images:** Exact pixel-by-pixel comparison for PNG, JPEG, and WebP with changed pixels highlighted in magenta (does not measure visual similarity or alignment).
* **Spreadsheets (`.xlsx`):** Compares cell values across worksheets up to **250,000 cells**. Does not evaluate formulas or compare cell formatting.

---

## Free vs. Pro

* **Free:** Local text comparison, line/word diffs, display/ignore options, local SQLite history, merge, copy/export/share, text/PDF/Word imports, Excel `.xlsx` cell comparison, image pixel comparison, and on-device OCR.
* **Pro ($10/month):** Everything in Free, plus **opt-in cloud synchronization** of saved comparisons across devices for server-verified `PRO` accounts and **AI change explanations**. Before requesting an explanation, the user confirms sending up to **20 changed-line excerpts** (up to **400 characters** each) via the authenticated backend; unchanged text and full documents are never sent. Always verify AI output against the highlighted diff.
* **Billing & Entitlements:** Configure your Play Console subscription product (placeholder ID: `diffmate_pro_monthly` in `mobile/lib/core/config/app_config.dart`), app signing, server secrets, HTTPS API hosting, PostgreSQL, and server-side Google Play purchase verification. Cloud sync and Pro entitlements are enforced server-side—never trust client-side state or serve cloud sync over plain HTTP.

| Feature | Free | Pro ($10/month) |
| :--- | :---: | :---: |
| Text & offline comparisons | ✓ | ✓ |
| Import text files | ✓ | ✓ |
| Local history (`sqflite`) | ✓ | ✓ |
| Copy, export & share | ✓ | ✓ |
| Ignore case / whitespace & hide unchanged | ✓ | ✓ |
| PDF & Word (`.docx`) comparison | ✓ | ✓ |
| Excel (`.xlsx`) comparison | ✓ | ✓ |
| Image pixel comparison | ✓ | ✓ |
| On-device OCR comparison | ✓ | ✓ |
| Cloud synchronization | — | ✓ |
| AI change explanations | — | ✓ |

---

## Security Notes

* **Auth & Transport:** Use strong JWT secrets, enforce HTTPS in production, and never store backend secrets or Gemini API keys inside the Flutter client.
* **API Hardening:** Uses password hashing, input validation, rate limiting, and Helmet. The AI endpoint limits each IP to **10 requests/minute** and **300 output tokens** per response—set provider quotas and billing alerts separately for hard spending limits.
* **Data & Compliance:** Never send real or sensitive text on the unpaid Gemini tier (`free-dev`), where submitted content may be used for service improvement and human review. Keep production AI gated until `GEMINI_API_AUDIENCE_CONFIRMED=true` and age/audience requirements are verified, and complete server-side Play receipt verification before granting production `PRO` access.