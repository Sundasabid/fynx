# FYNX — Personal Finance Manager

A personal finance app for Pakistan, built in Flutter against our own REST API.
FYNX tracks spending, reads bank SMS alerts, scans receipts, sets budgets and
plans savings. Amounts are handled as whole paise, never as floating point.

---

## Features

- **Email + password auth** — sign up, verify by email, sign in, reset password
- **Bank SMS auto-sync** — reads bank alert messages and parses them into transactions
- **Receipt scanner** — scans a receipt with the camera; the server extracts amount, merchant and category
- **Manual entry** — quick expense and income logging with category selection
- **Category budgets** — monthly limits with live gauges and local notifications
- **AI co-pilot** — financial health score, spending forecast, purchase planner, subscription radar
- **Saving vaults** — goal-based jars with a liquid-fill animation
- **Debts** — money lent and borrowed, per person
- **Spending heatmap** — a calendar of daily spending intensity
- **Onyx rewards** — points for healthy financial habits, awarded by the server
- **AI chat** — ask in plain language; changes it proposes are confirmed by you before they are written

---

## Project timeline

See [TIMELINE.md](TIMELINE.md) for the full feature release timeline.

---

## Tech stack

| Layer | Technology |
| --- | --- |
| Framework | Flutter 3.44 · Dart 3.12 (Android & iOS) |
| State management | `flutter_bloc` + `equatable` — one approach, no Riverpod |
| Navigation | `go_router`, one route table with an auth redirect |
| HTTP | `dio` — one auth interceptor, per-request timeouts, `CancelToken` |
| Dependency injection | `get_it`, wired in `lib/app/di.dart` |
| Models | `freezed` + `json_serializable`, read through `ApiResponse<T>` |
| Backend | Our own API: NestJS 11 + Prisma 6 + Postgres (`backend/`) |
| Database | Neon (serverless Postgres), pooled endpoint for the API |
| AI | Google Gemini, called **only** from the server (`gemini-flash-latest`, falling back to `gemini-2.0-flash`) |
| Mail | Resend over SMTP |
| On-device storage | Hive for cache · `flutter_secure_storage` for tokens |
| Scanning | Google ML Kit document scanner and text recognition |
| Crash reporting | Sentry |

The app holds no API keys. Gemini, the database and mail credentials live in
`backend/.env` and never ship inside the bundle. The only thing the app is
told at build time is the API base URL:

```bash
flutter run --dart-define=FYNX_API_BASE_URL=http://10.0.2.2:3000
```

---

## Architecture

FYNX follows **Clean Architecture**, feature-first, with one path per feature:
**UI → Bloc → Use case → Repository → Data source**.

```
lib/
  app/          router, routes, DI
  core/         network, error (Result/Failure), money, pagination, shared widgets
  data/         DTOs, repository implementations, remote data sources
  domain/       entities, repository interfaces, use cases
  presentation/ blocs, pages, widgets
```

- **Domain** is pure Dart — no Flutter, no `dio`, no JSON annotations.
- **Data** turns DTOs into entities and exceptions into typed `Failure`s, so no
  bloc or widget ever sees a `DioException`.
- Swapping the backend means changing `lib/data`, nothing above it. That is how
  Firestore was replaced with this REST API.

---

## AI capabilities

Every AI call is a server endpoint. The app sends data and reads a result; it
never holds the key or the prompt.

- **Receipt OCR** — the server's Gemini vision call parses merchant, amount, date and category
- **SMS parsing** — the server extracts transaction data from raw bank SMS text
- **Co-pilot** — health score, weekly challenges and purchase path planning
- **Chat** — proposes changes as structured actions; the app shows a confirmation sheet before anything is written
- **Fallback chain** — model fallback with exponential backoff

---

## Backend

The API lives in [`backend/`](backend/). See [`backend/SETUP.md`](backend/SETUP.md)
for what it needs and how to run it, and [`BACKEND_CONTRACT.md`](BACKEND_CONTRACT.md) for the response
envelope every endpoint returns:

```json
{ "success": true, "message": "…", "data": { }, "errors": null }
```

---

## Key packages

```yaml
dependencies:
  flutter_bloc        # state
  go_router           # navigation
  dio                 # HTTP
  get_it              # DI
  freezed_annotation  # models
  json_annotation
  hive_flutter        # cache
  flutter_secure_storage
  google_mlkit_document_scanner
  google_mlkit_text_recognition
  another_telephony   # bank SMS
  flutter_local_notifications
  fl_chart
  sentry_flutter
```

---

## Running the tests

```bash
flutter analyze && flutter test        # the app
cd backend && npm test                 # the API
```

Both run in CI on every push and pull request.
