# Fynx — backend contract

What the NestJS API must expose, derived from the Flutter app as it stands
after phase 1.

The app's domain layer already defines every data operation it needs, as 12
`abstract class …Repository` interfaces in `lib/domain/repositories/`. The
presentation and state layers talk only to those interfaces. So this document
is not a wish list: it is those interfaces, written as HTTP. Build to it and
the Flutter side changes in exactly one place — new data sources under
`lib/data/datasources/`, wired in `lib/app/di.dart`. Blocs, pages, the
pagination controller and the router do not change at all.

Where this document says **must**, the app will break or misbehave otherwise.

---

## 1. Conventions

### 1.1 Response envelope

Every response, success or failure, uses the shape in CLAUDE.md §5:

```json
{
  "success": true,
  "message": "Transactions retrieved successfully",
  "data": { },
  "errors": null
}
```

- `data` is the payload. For a single resource it is the object; for a page
  it is `{ "items": [...], "nextCursor": "..." }`.
- `errors` is `null` on success. On a validation failure it is an object of
  field name → messages: `{ "email": ["Email is required."] }`. The app maps
  these under the matching form inputs, so **field names must match the
  request body's field names**.
- `message` is for logs and developers. The app never shows it to a user: it
  goes into `Failure.debugDetail`. User-facing text comes from the app's own
  `Failure` classes.

### 1.2 Status codes

Already mapped, once, in `lib/data/error/http_error_mapper.dart`. Use these
and nothing else:

| Code | Meaning | App behaviour |
| --- | --- | --- |
| 200 / 201 | Success | — |
| 400, 422 | Validation | Field errors shown under inputs |
| 401 | Token missing, expired or revoked | Refresh once, else sign out |
| 403 | Authenticated but not allowed | "You don't have permission to do that." |
| 404 | No such record | "We couldn't find that." |
| 409 | Conflict (duplicate id, duplicate category name) | "That already exists." |
| 429 | Rate limited | "Too many requests. Please wait a moment." |
| 5xx | Server | "Something went wrong on our side." |

Never return 200 with `success: false`.

### 1.3 Pagination

Keyset (cursor) pagination, not `OFFSET`. The app's contract is
`lib/core/pagination/paginated.dart`:

- Request: `?cursor=<opaque>&limit=<1..50>`. `cursor` absent means first page.
  `limit` defaults to 20. The app clamps it to 50 before sending, and the
  server **refuses** anything above 50 with a 400 rather than quietly serving
  50 — a caller asking for 1000 rows has a bug worth seeing, and silently
  returning a different number than was asked for hides it.
- Response: `data: { "items": [...], "nextCursor": "<opaque>" | null }`.
- **`nextCursor` must be `null` on the last page, and only then.** The app
  derives `hasNextPage` from it; a non-null cursor on an exhausted list makes
  the list spin forever, and a null cursor while rows remain silently
  truncates the list.
- The cursor is opaque to the app — it is passed back verbatim and never
  parsed. Base64 of `(sort_key, id)` is the suggestion; the tie-breaker on
  `id` matters, because transactions share timestamps.
- A filtered page that legitimately comes back empty but has more rows behind
  it is fine: return `items: []` with a non-null `nextCursor` and the app
  keeps fetching.

### 1.4 Identifiers

- Public UUIDs as `String`, never sequential integers, in payloads and
  routes (CLAUDE.md §8).
- **The client generates the id for records it creates** — it has to, because
  entries can be made offline. So `POST` bodies carry `id`. The server must
  accept a client-supplied UUID, validate its format, and return **409** if it
  already exists. Do not silently overwrite, and do not replace it with a
  server-side id: the app has already put that id in its state and its routes.
- A hard-to-guess id is not authorisation. Every query must be scoped by the
  user id from the verified token, never by an id in the body or path.

### 1.5 Dates and money

- All timestamps UTC, ISO-8601 with `Z` (`2026-12-24T09:30:00.000Z`). The app
  converts to local time for display only.
- **Money is an integer count of minor units** — paise, not rupees. `1500`
  means PKR 15.00. No decimal ever appears in a money field, in the JSON or in
  the database, so there is no floating-point rounding anywhere in the stack.
  Decided 2026-12-25; the app's entities are being migrated to match.
- Every money field is named `…Minor` on the wire and `…_minor` in the
  database (`amountMinor`, `limitMinor`, `spentMinor`). The suffix is not
  decoration: it is what stops `1500` from being read as fifteen hundred
  rupees. Dividing by 100 happens once, at the presentation edge, when a
  figure is formatted for display.
- Reject a money value that is not an integer with **422**. Do not round it.

### 1.6 Enum wire values

Send the Dart enum's own name, lowerCamelCase, nothing else:

| Enum | Values |
| --- | --- |
| `TransactionSource` | `manual`, `receipt`, `sms`, `voice` |
| `CategoryType` | `expense`, `income` |
| `BillingCycle` | `weekly`, `monthly`, `yearly` |
| `DebtType` | `lended`, `borrowed` |
| `ForwardedSmsStatus` | `parsed`, `pendingApproval`, `notTransaction`, `failed` |
| `MessageRole` | `user`, `model` |
| `CreditFactorType` | `incomeRegularity`, `spendingDiscipline`, `savingsRate`, `billReliability`, `debtExposure` |

Note for the migration: Firestore currently stores these stringified, as
`"TransactionSource.manual"`. The new API must not. An unknown value must be
rejected with 422 rather than coerced to a default.

### 1.7 Auth

- `Authorization: Bearer <access token>` on every authenticated request.
- Short-lived access token plus a refresh token. The app stores both in
  `flutter_secure_storage` (Keychain / Keystore), never in
  `SharedPreferences` (CLAUDE.md §4). One dio interceptor attaches the token;
  401 is handled in one place — refresh once, otherwise sign out and clear.
- `POST /auth/refresh` must be idempotent enough for two concurrent 401s to
  resolve safely.
- Email verification is required before sign-in succeeds. An unverified
  account returns **403** with `code: "email_not_verified"`, which the app
  maps to `EmailNotVerifiedFailure` and turns into its "resend" screen.
- `POST /auth/password-reset` **must return 200 for any well-formed address**,
  whether or not an account exists, so the endpoint cannot be used to
  enumerate registered emails.

---

## 2. Endpoints

Each table lists the Dart method the endpoint serves, so you can check
coverage against `lib/domain/repositories/`.

### 2.1 Auth and profile — `AuthRepository`

| Method | Path | Serves |
| --- | --- | --- |
| POST | `/auth/signup` | `signUp` — body `{id, email, password, fullName}`; creates the account, sends verification, does **not** return a session |
| POST | `/auth/login` | `signIn` — returns `{accessToken, refreshToken, user}` |
| POST | `/auth/logout` | `signOut` — revokes this device's refresh token |
| POST | `/auth/refresh` | token rotation |
| POST | `/auth/password-reset` | `sendPasswordResetEmail` |
| POST | `/auth/resend-verification` | `resendVerificationEmail` |
| POST | `/auth/revoke-all` | `revokeAllSessions` — "log out of all devices" |
| GET | `/me` | the `user` stream's payload |
| PATCH | `/me` | `updateProfile` — any of `fullName`, `phoneNumber`, `bio` |
| PATCH | `/me/financial-profile` | `updateFinancialProfile` — `monthlyIncome`, `currency` |
| PATCH | `/me/preferences` | `updatePreferences` — `currency`, `autoScanReceipts`, `pushNotifications`, `emailReports` |
| PATCH | `/me/email` | `updateEmail` — body `{newEmail, password}`; re-authenticates, then sends a confirmation to the new address |
| POST | `/me/onyx-points` | `awardOnyxPoints` — see below |

`PATCH` endpoints apply only the fields present in the body. The app sends
just what changed.

**The two links, and the two pages they open.** The app sends people to their
inbox and nothing more — the forgot-password screen says "check your inbox" —
so the link has to do the work itself. There is no web front end and no
deep-link handler, so the server serves those two pages:

| Method | Path | What it does |
| --- | --- | --- |
| GET | `/verify-email?token=` | Redeems the token, confirms the address, renders a page |
| GET | `/reset-password?token=` | Renders the form. **Never** resets anything: a link scanner fetches this URL |
| POST | `/reset-password` | Form-encoded. Sets the password, revokes every session, renders a page |

Both sit outside the `/api/v1` prefix, so a link a person is asked to trust
reads `https://…/verify-email?token=…`, and both answer with HTML rather than
the envelope — the one exception in the server, marked with `@RawResponse()`.

Rules these follow:

- **One message for every failure.** Unknown, expired and already-used all
  render "that link didn't work". A page that distinguishes them tells whoever
  holds the link whether the address is registered.
- **Single use, claimed in one statement.** The token is found and marked used
  by the same conditional `UPDATE`, because mail clients and corporate link
  scanners fetch a URL more than once and two fetches must not both succeed.
- **Only the hash is stored**, so reading the database cannot mint a link.
- **The purpose is part of the claim**, so a verification token cannot be
  spent to reset a password.
- **A reset revokes every session.** Someone resetting a password is often
  doing it because another person has the old one.
- **The link is built from `PUBLIC_APP_URL`**, never from the request's Host
  header, which a forged header would otherwise redirect.

With `SMTP_URL` empty the link is printed to the server console instead of
being sent, so the flows can be walked with no mail account. That transport
refuses to run in production: a verification link in a log file is a way into
an account for anyone who can read logs.

`AuthRepository.user` is a `Stream<UserEntity>`. There is no WebSocket
requirement: the data source will poll `GET /me` on sign-in and after each
mutation, and push the result into a `BehaviorSubject`. If you later add
server-sent events for it, the interface does not change.

**`POST /me/onyx-points` is security-critical (audit H9).** Body is
`{reason: "challenge_accepted" | "challenge_completed", challengeId}`. The
server decides the point value — the client never sends an amount — and
performs the challenge's state transition (`isAccepted` / `isCompleted`) in
the same database transaction. `onyx_points`, `is_accepted` and
`is_completed` must be rejected on any client-supplied write path.

### 2.2 Transactions — `TransactionRepository`

| Method | Path | Serves |
| --- | --- | --- |
| POST | `/transactions` | `addTransaction` |
| GET | `/transactions` | `getTransactionPage` |
| GET | `/transactions/between` | `getTransactionsBetween` |
| GET | `/transactions/recent` | `getRecentTransactions` |
| GET | `/transactions/totals` | `getTotalsBetween` |
| DELETE | `/transactions/:id` | `deleteTransaction` |

**`GET /transactions`** takes `cursor`, `limit`, and the whole of
`TransactionFilter`, server-side:

```
?cursor=&limit=20&search=&category=&source=&from=&to=
```

- `search` matches **merchant, category and payment method**, case-insensitive,
  substring. That is exactly what `TransactionFilter.matches` does today, and
  the app's debounced search field sends it on a 300 ms delay.
- Newest first (`date_time DESC, id DESC`).
- Every filter is `AND`ed. An empty filter means everything, newest first.

This one endpoint closes the biggest compromise in the app right now: without
composite indexes, Firestore cannot filter and order together, so the data
layer filters each page after fetching it — which means a page can come back
short while rows still match. Doing it in SQL makes that correct.

**`GET /transactions/between?from=&to=&isIncome=&limit=`** — the window the
dashboard, insights, analytics, the co-pilot and the credit score read. Not
paginated; `limit` caps it (the app passes 200–500). `isIncome` optional.

**`GET /transactions/recent?limit=`** — the newest *n*, for the dashboard
strip and the AI's context.

**`GET /transactions/totals?from=&to=`** — returns `TransactionTotals`:

```json
{ "incomeMinor": 12500000, "expenseMinor": 8340050,
  "byCategoryMinor": { "food": 2100000, "transport": 830000 },
  "count": 142 }
```

`byCategory` is expenses only, income excluded. This is one `GROUP BY`; it
exists so screens stop holding thousands of rows in memory to add them up.

**`POST /transactions` must be atomic (audit C5).** In one database
transaction: insert the row, and move the matching budget's `spent_minor` by
the transaction's budget impact (`0` when `isIncome` is true, otherwise
`amountMinor`). The app does this today with a Firestore `WriteBatch` and has
a test pinning it. The server computes the impact itself from `isIncome` and
`amountMinor` — it must not trust a client-sent figure. No matching budget is
a no-op, not an error.

**`DELETE /transactions/:id`** reverses the same two writes atomically. The
app's interface currently passes `category` and `budgetImpact` because its
callers (deleting a receipt or a forwarded SMS) hold that record rather than
the transaction. **Derive both from the stored row instead and ignore the
body** — the server knows them, the client shouldn't be authoritative about
them, and the interface can be narrowed to just the id once this lands.

### 2.3 Budgets — `BudgetRepository`

| Method | Path | Serves |
| --- | --- | --- |
| GET | `/budgets` | `getBudgets` |
| PUT | `/budgets/:id` | `saveBudget` (upsert) |
| PATCH | `/budgets/by-category/:category/spent` | `updateSpentAmount` |
| DELETE | `/budgets/:id` | `deleteBudget` |

Not paginated: a person has a handful, and every screen that lists them also
totals them. Cap the result at 200 all the same.

`updateSpentAmount` exists for recomputation and manual correction. Prefer
making it set an absolute figure derived from the transactions table rather
than an increment — the increment path is what can drift, and the backend is
the first place able to recompute the truth.

### 2.4 Categories — `CategoryRepository`

| Method | Path | Serves |
| --- | --- | --- |
| GET | `/categories` | `getCategories` |
| POST | `/categories` | `addCategory` |
| PATCH | `/categories/:id` | `updateCategory` |
| DELETE | `/categories/:id` | `deleteCategory` |
| POST | `/categories/reset` | `resetToDefaults` |

The repository exposes a `Stream`, backed by polling plus refetch-after-write
in the data source. A new user must be seeded with the 11 defaults the app
declares in `lib/domain/entities/category.dart` (`isDefault: true`) — either
on signup or on first `GET`. Duplicate name for the same user and type → 409.

### 2.5 Receipts — `ReceiptRepository`

| Method | Path | Serves |
| --- | --- | --- |
| POST | `/receipts` | `saveReceipt` |
| GET | `/receipts` | `getReceiptPage` (paginated) |
| GET | `/receipts/:id` | `getReceiptById` — the detail route is reached by id |
| DELETE | `/receipts/:id` | `deleteReceipt` |
| POST | `/receipts/images` | image upload, multipart; answers `{url}` |
| GET | `/receipts/images/:file` | the stored photo's bytes |
| POST | `/ai/receipts/extract` | `scanReceipt`'s second half — see §3 |

**This is audit H10.** `ReceiptEntity.imagePath` used to hold a device-local
file path, so every receipt image was lost on reinstall, cache clear or a new
phone, leaving a row pointing at nothing.

It now holds a **relative reference** — `receipts/images/<uuid>.<ext>` — not
an absolute URL, so moving the server to another host does not invalidate
every receipt already saved.

- **The bytes decide the format, not the upload.** The first bytes are
  sniffed and the file is stored and served as what it actually is, so a PNG
  uploaded as `image/jpeg` does not end up as a file whose contents and
  content type disagree. SVG is refused: it is a document that can carry
  script, and it would be served from this server's own origin.
- **The server names the file**, never the upload: a client-supplied filename
  is the other way files end up stored as something they are not.
- **Ownership is structural.** A photo lives under its owner's user id, and
  the serve route only ever looks inside the authenticated caller's folder —
  so an id belonging to someone else is simply not found, and there is no
  ownership check to forget. An unguessable id would not have been enough on
  its own (CLAUDE.md §8).
- **No request path is ever joined onto the storage root.** Every segment is
  either the authenticated user's id or an id the server generated, and both
  are checked against a UUID pattern before the filesystem is touched.
- **Deleting a receipt deletes its photo**, best effort: the row has already
  gone, and failing the delete would leave the user looking at a receipt they
  asked to remove.
- **The app fetches a photo through its HTTP client**, not by handing a URL to
  an image widget: the route is authenticated and the access token rotates, so
  the one place that knows about tokens stays the interceptor.

The extractor reads the stored photo and passes it to the model as image data.
The app therefore uploads once and extracts by reference, so a photo taken
once is sent once however many times it is read.

`pickReceiptImage` and `extractTextFromReceipt` stay on the device — they are
the image picker and on-device OCR.

Also add `GET /receipts/totals` for the gallery's lifetime count and sum,
which the app currently cannot compute without reading every receipt.

### 2.6 Vaults, debts, subscriptions — the small collections

| Method | Path | Serves |
| --- | --- | --- |
| GET POST PATCH DELETE | `/vaults[/:id]` | `VaultRepository` |
| GET POST PATCH DELETE | `/debts[/:id]` | `DebtRepository` |
| GET POST PATCH DELETE | `/subscriptions[/:id]` | `SubscriptionRepository` |

All three follow the same shape: `GET` returns the list newest first (capped
at 200, not paginated), `POST` takes a client-supplied `id`, `PATCH` applies
the fields given, `DELETE` by id.

### 2.7 Forwarded SMS — `ForwardedSmsRepository`

| Method | Path | Serves |
| --- | --- | --- |
| POST | `/sms` | `saveForwardedSms` |
| GET | `/sms` | `getForwardedSmsPage` (paginated) |
| DELETE | `/sms/:id` | `deleteForwardedSms` |
| POST | `/ai/sms/parse` | `parseWithAI` — see §3 |

`raw_text` is the user's own bank SMS. It must never be logged, never appear
in an error message, and never be sent to a third party beyond the AI call it
exists for. The app already enforces this on its side (audit L9).

### 2.8 Co-pilot — `CopilotRepository`

| Method | Path | Serves |
| --- | --- | --- |
| GET POST DELETE | `/purchases[/:id]` | `getPlannedPurchases`, `savePlannedPurchase`, `deletePlannedPurchase` |
| GET POST DELETE | `/challenges[/:id]` | `getChallenges`, `saveChallenge`, `deleteChallenge` |

`is_accepted` and `is_completed` on a challenge are **server-owned**
(audit H9). A client `POST`/`PATCH` that sets them must be rejected; they
change only through `POST /me/onyx-points`.

### 2.9 Credit score — `CreditScoreRepository`

| Method | Path | Serves |
| --- | --- | --- |
| PUT | `/credit-score/snapshots/:monthKey` | `saveSnapshot` (upsert by `yyyy-MM`) |
| GET | `/credit-score/snapshots?months=` | `getRecentSnapshots` |
| POST | `/credit-score/referral-consent` | `saveReferralConsent` |

The score itself is calculated in the app
(`lib/domain/usecases/credit_score/`), and the snapshot is what gets stored.
Moving the calculation server-side is a good later step (audit M8) but is not
needed for the swap.

### 2.10 Chat — `ChatRepository`

| Method | Path | Serves |
| --- | --- | --- |
| GET | `/chat/sessions` | `getSessionPage` (paginated) |
| POST | `/chat/sessions` | `createSession` |
| PATCH | `/chat/sessions/:id` | `updateSessionTitle`, `updateSessionPinStatus` |
| DELETE | `/chat/sessions/:id` | `deleteSession` |
| GET | `/chat/sessions/:id/messages` | `getMessagePage` (paginated, oldest first) |
| POST | `/chat/sessions/:id/messages` | `saveMessage` |
| POST | `/ai/chat` | `getChatResponse` — see §3 |

**Session ordering must be pinned first, then newest** (`is_pinned DESC,
updated_at DESC`). Firestore cannot order on two fields like that without an
index, so the app currently sorts each page after fetching, which is wrong
across page boundaries. SQL fixes it.

Messages are oldest first within a session, and the app pages *backwards*
through them with a "load older" control — so the cursor for messages walks
from newest to oldest while the items within a page read oldest to newest.

---

## 3. AI endpoints

Every Gemini call goes through the server, so the API key never ships in the
app, and prompt assembly, the model fallback chain, JSON cleaning and
validation all live there too.

| Method | Path | Replaces |
| --- | --- | --- |
| POST | `/ai/chat` | `ChatRepositoryImpl.getChatResponse` |
| POST | `/ai/receipts/extract` | `extractDetailsWithAI` |
| POST | `/ai/sms/parse` | `parseWithAI` |
| POST | `/ai/voice/extract` | the `extract-transaction` Edge Function |
| POST | `/ai/insights/coach-note` | `getInsightCoachNote` |
| POST | `/ai/tips/daily` | `getDailyFinancialTip` |
| POST | `/ai/purchase-plan` | `getPurchasePlan` |
| POST | `/ai/challenges/weekly` | `generateWeeklyChallenge` |

### 3.1 The three extraction answers

`/ai/receipts/extract`, `/ai/sms/parse` and `/ai/voice/extract` share one
answer shape, because all three ask the same question — "is there a
transaction in this, and what is it?" — and all three have the same three
possible answers:

```json
{ "status": "extracted",       "record": { … } }
{ "status": "notATransaction" }
{ "status": "rejected",        "problems": ["The amount could not be read."] }
```

`notATransaction` is a normal answer, not a failure: plenty of bank messages
are balance alerts, and people do tap record by mistake. `rejected` means
something was read but did not survive validation; the `problems` are for the
log, and the app shows its own wording.

Receipts and SMS return a finished record — `merchant`, `category`,
`amountMinor`, `dateTime`, `isIncome`, each one validated — because the result
is offered as a transaction.

A voice note returns more, and promises less:

```json
{
  "transcript": "paanch sou ka khana khaya",
  "amountMinor": 50000,
  "merchant": "Student Biryani",
  "category": "Dining",
  "paymentMethod": "easypaisa",
  "dateTime": null,
  "isIncome": false,
  "notes": null,
  "confidence": 0.9
}
```

Only `amountMinor` is guaranteed; every other field may be null, meaning
"nothing was said about this". That is deliberate. A voice note always goes
to the review screen, where the person sees each field and picks the category
from their own list, so refusing the whole recording because the model said
"khana" rather than "Food" would throw away a paid transcription to no end.
The amount stays strict, because it is the one figure someone would confirm
without re-reading it.

The recording itself is checked before the model is called — format
allow-list, base64, size bounds and a container signature — since that call is
billed per request and `audio/aac` is a label, not a guarantee. It is held in
memory for one request and stored nowhere.

### 3.2 Requirements that are not optional

- **Validate every extracted field server-side (audit H4).** Amount: finite,
  greater than zero, under a sane cap. Category: must be one of *this user's*
  categories. Date: within a plausible range. Reject rather than coerce. The
  app does this for chat tool calls already
  (`lib/domain/usecases/chat/validate_ai_action.dart`); the receipt and SMS
  paths do not, and that is a live bug.
- **Build the transaction context server-side and cap it (audit H12).** The
  app currently serialises 30 days of merchants and amounts into every chat
  turn, re-sent for every model in the fallback chain, with no size limit.
  The server has the data — it should select and cap it, not receive it.
- **Treat merchant text and SMS bodies as data, never as instructions.** The
  app fences the transaction context and says so in the system prompt
  (audit C2); keep that fence on the server.
- **A tool call that changes the user's data returns a proposal, not a
  result (audit C2).** `POST /ai/chat` answers with `{text}` or with
  `{text, proposal}`; the two never arrive together, since a proposal is
  described by the confirmation sheet and model prose beside it would be a
  second, unchecked description of the same change. Nothing is written
  server-side: the app shows Confirm/Cancel and, on approval, calls the
  ordinary write endpoint, so an approved proposal meets the same rules as
  anything a person typed.

  A proposal carries minor units as integers and the tool's own name:

  ```json
  { "tool": "add_transaction", "amountMinor": 50000,
    "category": "Dining", "isIncome": false, "merchant": "Student Biryani" }
  ```

  The four tools are `add_transaction`, `delete_transaction`, `add_budget`
  and `update_income`. Each is checked server-side before it is proposed at
  all: a category must be one of this user's, resolved to *their* spelling;
  a transaction id must be one of their rows, and the amount and merchant
  shown are the row as stored, never as the model described it. A refusal
  comes back as ordinary assistant text, because a reason the user can read
  is more use than a silent nothing.

  Why this is stricter than a confirmation dialog usually is: the prompt
  carries the user's own transaction history, and merchant names in it come
  from AI-parsed SMS and receipts — text the user never typed. A tool call is
  therefore reachable from text someone else wrote, so "the model asked for
  it" is not consent.

  An approved `add_transaction` is written with `source: "ai"`, kept distinct
  from `manual` so the row stays identifiable after the fact.
- Rate-limit per user. Auth on every route — the voice function was reachable
  with a body-supplied uid before phase 0 (audit H1); don't rebuild that.
- The coach note, the daily tip, the purchase plan and the weekly challenge
  all fall back to canned text rather than failing, so they return 200 with a
  fallback body when the model is unavailable.

---

## 4. Database schema

Postgres. Every table carries `user_id` and every query is scoped by the
token's user — enforce it in a guard or a row-level policy, not by
remembering to add a `WHERE` clause.

```sql
create table users (
  id              uuid primary key,
  email           citext      not null unique,
  email_verified  boolean     not null default false,
  password_hash   text        not null,
  full_name       text,
  phone_number    text,
  photo_url       text,
  bio             text,
  monthly_income_minor bigint,
  currency        text        not null default 'PKR',
  onyx_points     integer     not null default 0,   -- server-owned
  token_version   integer     not null default 0,   -- bumped by revoke-all
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create table user_preferences (
  user_id            uuid primary key references users on delete cascade,
  auto_scan_receipts boolean not null default true,
  push_notifications boolean not null default true,
  email_reports      boolean not null default false
);

create table categories (
  id              uuid primary key,
  user_id         uuid not null references users on delete cascade,
  name            text not null,
  icon_code_point text not null,
  color_hex       text not null,
  type            category_type not null,          -- expense | income
  is_default      boolean not null default false,
  unique (user_id, type, lower(name))
);

create table transactions (
  id              uuid primary key,
  user_id         uuid not null references users on delete cascade,
  merchant        text not null,
  category        text not null,
  amount_minor    bigint not null check (amount_minor > 0),
  date_time       timestamptz not null,
  payment_method  text not null,
  source          transaction_source not null,     -- manual|receipt|sms|voice
  is_income       boolean not null,
  receipt_id      uuid references receipts on delete set null,
  sms_record_id   uuid references forwarded_sms on delete set null,
  voice_record_id uuid,
  created_at      timestamptz not null default now()
);

create table budgets (
  id       uuid primary key,
  user_id  uuid not null references users on delete cascade,
  category text not null,
  limit_minor bigint not null check (limit_minor > 0),
  spent_minor bigint not null default 0,
  period   text not null,                          -- 'Monthly' | 'Weekly'
  unique (user_id, category, period)
);

create table receipts (
  id            uuid primary key,
  user_id       uuid not null references users on delete cascade,
  image_path    text not null,                     -- durable URL, not a device path
  merchant_name text not null,
  amount_minor  bigint not null,
  category      text not null,
  date_time     timestamptz not null
);

create table vaults (
  id            uuid primary key,
  user_id       uuid not null references users on delete cascade,
  name          text not null,
  target_amount_minor bigint not null check (target_amount_minor > 0),
  saved_amount_minor  bigint not null default 0,
  color_hex     text not null,
  icon_name     text not null,
  created_at    timestamptz not null
);

create table debts (
  id           uuid primary key,
  user_id      uuid not null references users on delete cascade,
  person_name  text not null,
  phone_number text,
  amount_minor bigint not null check (amount_minor > 0),
  date_time    timestamptz not null,
  type         debt_type not null,                 -- lended | borrowed
  is_settled   boolean not null default false
);

create table subscriptions (
  id            uuid primary key,
  user_id       uuid not null references users on delete cascade,
  name          text not null,
  amount_minor  bigint not null check (amount_minor > 0),
  next_due_date timestamptz not null,
  cycle         billing_cycle not null,            -- weekly|monthly|yearly
  category      text not null
);

create table forwarded_sms (
  id             uuid primary key,
  user_id        uuid not null references users on delete cascade,
  raw_text       text not null,                    -- never logged
  status         forwarded_sms_status not null,
  merchant_name  text,
  amount_minor   bigint,
  category       text,
  is_income      boolean,
  date_time      timestamptz not null,
  transaction_id uuid references transactions on delete set null
);

create table planned_purchases (
  id          uuid primary key,
  user_id     uuid not null references users on delete cascade,
  name        text not null,
  amount_minor bigint not null check (amount_minor > 0),
  target_date timestamptz not null,
  created_at  timestamptz not null,
  ai_advice   text
);

create table challenges (
  id             uuid primary key,
  user_id        uuid not null references users on delete cascade,
  title          text not null,
  description    text not null,
  week_start     timestamptz not null,
  is_accepted    boolean not null default false,   -- server-owned
  is_completed   boolean not null default false,   -- server-owned
  completed_at   timestamptz,
  savings_amount_minor bigint
);

create table credit_score_snapshots (
  user_id       uuid not null references users on delete cascade,
  month_key     text not null,                     -- 'yyyy-MM'
  overall_score integer not null check (overall_score between 0 and 100),
  saved_at      timestamptz not null,
  primary key (user_id, month_key)
);

create table chat_sessions (
  id         uuid primary key,
  user_id    uuid not null references users on delete cascade,
  title      text not null,
  is_pinned  boolean not null default false,
  updated_at timestamptz not null
);

create table chat_messages (
  id         uuid primary key,
  session_id uuid not null references chat_sessions on delete cascade,
  role       message_role not null,                -- user | model
  text       text not null,
  created_at timestamptz not null
);

create table refresh_tokens (
  id         uuid primary key,
  user_id    uuid not null references users on delete cascade,
  token_hash text not null,
  expires_at timestamptz not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);

create table onyx_points_ledger (
  id           uuid primary key,
  user_id      uuid not null references users on delete cascade,
  reason       text not null,
  challenge_id uuid references challenges on delete set null,
  points       integer not null,
  created_at   timestamptz not null default now(),
  unique (user_id, reason, challenge_id)   -- the same award cannot land twice
);
```

Two notes on the schema:

- `transactions.category` is a text name, not a foreign key to `categories`,
  because that is how the app models it today and renaming a category must not
  rewrite history. Keep it text; validate against the user's categories on
  write.
- `ChatMessage` has no id in the app. Give messages one in the database
  anyway — the app's message rows currently cannot carry a stable widget key
  because of it.

### Indexes

```sql
create index on transactions (user_id, date_time desc, id desc);
create index on transactions (user_id, category, date_time desc);
create index on transactions (user_id, source, date_time desc);
create index on transactions (user_id, is_income, date_time desc);
create index on receipts (user_id, date_time desc, id desc);
create index on forwarded_sms (user_id, date_time desc, id desc);
create index on chat_sessions (user_id, is_pinned desc, updated_at desc);
create index on chat_messages (session_id, created_at desc, id desc);
create index on budgets (user_id, category);
```

For `search`, start with `ILIKE '%term%'` over merchant/category/payment
method. If it gets slow, add a `tsvector` column or a `pg_trgm` GIN index —
don't build that up front.

---

## 5. What changes on the Flutter side

For the record, so the scope of the swap is clear:

**New** — `lib/data/datasources/*_remote_data_source.dart` (dio, one
interceptor for the token, timeouts and `CancelToken` per CLAUDE.md §1), a
generic `ApiResponse<T>`, freezed + json_serializable DTOs (audit M7), and
`*_api_repository.dart` implementations of the same 12 interfaces.

**Already written and reused as-is** —
`lib/data/error/http_error_mapper.dart` (built in phase 1 for exactly this),
`lib/core/error/failures.dart`, `lib/core/error/result.dart`,
`lib/core/pagination/paginated.dart`.

**One line each** — `lib/app/di.dart` registrations point at the new
implementations. Keep the Firestore ones until the REST ones pass the same
tests, then delete them along with the Firebase packages.

**Unchanged** — every bloc, every page, `PaginatedListCubit`,
`PaginatedListView`, `lib/app/router.dart`, and all 164 existing tests except
the fakes' import paths.

---

## 6. Non-negotiables

A mobile app can be decompiled; anything inside it is public. These rules live
on the server or they do not exist:

1. Every query scoped by the user id from the **verified token** — never from
   a request body, a path or a header.
2. `onyx_points`, `challenges.is_accepted` and `challenges.is_completed`
   change only through the server's own award endpoint.
3. `budgets.spent_minor` moves only inside the same transaction as the ledger
   row it belongs to.
4. Amount, category and date validated on every AI-extracted record, not just
   on the ones the app happens to check.
5. Password reset reveals nothing about whether an account exists.
6. `raw_text`, merchant names and amounts never appear in logs or error
   responses.
7. HTTPS only; cleartext off on Android in release.
8. Rate limits on auth and every AI route.
