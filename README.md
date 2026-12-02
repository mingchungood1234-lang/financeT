# FinanceT — Automated Malaysian Personal Finance & Money-Flow Tracker

Complete monorepo for **Touch 'n Go eWallet (TNG)**, **CIMB**, **Wise**, and **Hong Leong Bank (HLB)** automated transaction capture, deduplication, and cash-flow analytics.

## Monorepo Layout

- `/backend` — Node.js (TypeScript) + Fastify + PostgreSQL (Prisma ORM) + Zod + Vitest
- `/mobile_app` — Flutter (iOS & Android) Clean Architecture (`feature-first`), Riverpod, GoRouter, Dio + SQLite offline queue, Kotlin `NotificationListenerService`, and iOS Share Extension (`receive_sharing_intent`)
- `docker-compose.yml` — Local PostgreSQL 16 database

## Quick Start

### 1. Start PostgreSQL & Backend
```bash
docker compose up -d
cd backend
cp .env.example .env
npm install
npx prisma migrate deploy
npm run dev
```

Run backend typecheck & unit tests:
```bash
cd backend
npm run typecheck
npm test
```

### 2. Run Flutter Mobile App
```bash
cd mobile_app
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

### 3. Build iOS `.ipa` on GitHub Actions (No Mac Required)
A GitHub Actions workflow is configured at `.github/workflows/ios-ipa-build.yml` (runs on `macos-15` and automatically bootstraps `ios/Runner.xcodeproj` if building from a Windows-authored repo).

#### Option A: Unsigned `.ipa` (Sideloadly / AltStore / SideStore / TrollStore)
No Apple Developer account or secrets required:
1. Push this repo to GitHub.
2. Go to **Actions → Build iOS IPA (FinanceT) → Run workflow**.
3. Keep `build_type: unsigned`, set your `api_base_url`, and click **Run workflow**.
4. Download **`FinanceT-iOS-Unsigned-IPA`** from the workflow run's **Artifacts** section.

#### Option B: Signed `.ipa` (Ad-Hoc / TestFlight / App Store)
Add these Repository Secrets in **Settings → Secrets and variables → Actions**:
- `IOS_BUILD_CERTIFICATE_BASE64`: Base64-encoded `.p12` distribution certificate (`base64 -i cert.p12 | pbcopy`)
- `IOS_P12_PASSWORD`: Password for the `.p12` certificate
- `IOS_PROVISION_PROFILE_BASE64`: Base64-encoded `.mobileprovision` file
- `IOS_PROVISION_PROFILE_NAME`: Exact provisioning profile name from Apple Developer Portal
- `IOS_TEAM_ID`: Your 10-character Apple Developer Team ID

Then run the workflow with `build_type: signed` and choose `ad-hoc` or `app-store-connect`.

