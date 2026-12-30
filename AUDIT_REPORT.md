# Fynx — Read-Only Codebase Audit

**Date:** 2026-12-13
**Scope:** `lib/`, `test/`, `android/`, `ios/`, `functions/`, `supabase/`, `firestore.rules`, `pubspec.yaml`, measured against `CLAUDE.md`.
**Method:** Static read of the working tree (branch `audit/phase-fixes`), plus `flutter analyze` (15 infos, 0 warnings/errors) and `flutter test` (54/54 passing). No code was changed.
**Caveat:** Deployed Firestore rules, Google Cloud API-key restrictions, App Check enforcement and Supabase secret values could not be verified from the repo. Findings about them are inferred from the committed config only.

---

## 1. App overview

Fynx (package name `penny`, bundle id `com.fynx.app`) is an AI-assisted personal finance manager aimed at the Pakistani market (PKR, Urdu/Roman-Urdu voice input, local bank/wallet SMS formats). A signed-in user logs income and expenses four ways — by hand, by scanning a receipt, by forwarding or auto-capturing a bank SMS, or by speaking a voice note — and the app turns those into budgets, savings goals, an internal "credit score", AI coaching and exportable reports.

### Feature areas

| Area | What it does |
| --- | --- |
| Auth | Email/password sign-up with mandatory email verification, login, password reset, resend verification, multi-device session revoke |
| Transactions | Manual expense/income entry, history with search + date/category/source filters, delete with budget reversal |
| Receipts | ML Kit document scanner / gallery pick → Gemini Vision extraction → receipt gallery + auto-logged transaction |
| SMS | Manual "share a bank SMS into the app" flow, plus an opt-in background auto-capture listener that parses and saves headlessly |
| Voice | Up to 120 s recording → Supabase `extract-transaction` Edge Function → Gemini → review screen |
| Budgets | Per-category limits with live `spent` counters and local notifications |
| Vaults | Goal-based savings jars with a liquid-fill painter |
| Debts | Lent/borrowed tracking tied to device contacts, with call/SMS shortcuts |
| Subscriptions | Manual recurring-bill tracking plus AI "subscription radar" detection from transaction patterns |
| Co-Pilot | Financial health score, spending forecast, purchase planner, weekly AI challenges, Onyx reward points |
| Credit score | On-device multi-factor score, monthly snapshots, optional lender-referral consent |
| Insights/Analytics | Rule-based insight engine, category breakdown, monthly trends, spending heatmap, peak-day indicator |
| Chat | Gemini chat with function calling that can add/delete transactions, set budgets and update income |
| Export | CSV/PDF export of history or analytics via the OS share sheet |
| Settings | Theme, currency, categories, financial profile, preferences, SMS toggle, terms/privacy |

### Screens (49 page/screen/modal classes)

`AppSplashScreen` · `OnboardingPage` · `LoginScreen` · `SignupScreen` · `VerifyEmailScreen` · `ForgotPasswordScreen` · `DashboardPage` · `QuickActionsPage` · `AddExpensePage` · `AddIncomePage` · `IncomeOverviewPage` · `BalancePage` · `TransactionHistoryPage` · `ExportPage` · `BudgetPlannerPage` · `ScanReceiptPage` · `ReceiptsGalleryPage` · `ReceiptDetailPage` · `AddSmsTransactionPage` · `SmsHistoryPage` · `VoiceTransactionScreen` · `ReviewExtractedTransactionScreen` · `ChatPage` · `CopilotPage` · `OnyxInsightsPage` · `PurchasePlanPage` · `ChallengeAnalyticsPage` · `AddPurchaseSheet` · `InsightsPage` · `AnalyticsPage` · `CreditScorePage` · `CreditScoreInfoSheet` · `LenderReferralSheet` · `VaultsOverviewPage` · `CreateVaultPage` · `FundVaultModal` · `DebtOverviewPage` · `AddDebtPage` · `SubscriptionRadarPage` · `AddSubscriptionPage` · `ProfilePage` · `EditProfilePage` · `SettingsPage` · `CategoryManagementPage` · `CategoryTabsPage` · `CurrencySettingsPage` · `FinancialProfilePage` · `TermsAndPrivacyPage` · `ComingSoonPage`

Navigation is a 5-tab `IndexedStack` in `lib/app_shell.dart` (Home / Receipts / Co-Pilot / Messages / Profile) with an expandable FAB for the three entry methods. Everything else is reached by `Navigator.push`.

### Codebase size

| Area | Files | Lines |
| --- | --- | --- |
| `lib/presentation/pages` | 73 | 20,601 |
| `lib/core` | 34 | 4,241 |
| `lib/presentation/bloc` | 42 | 3,096 |
| `lib/data` | 28 | 3,097 |
| `lib/domain` | 44 | 2,409 |
| `lib/config` | 5 | 559 |
| `lib/*.dart` (entry) | 3 | 730 |
| **`lib/` total** | **229** | **34,733** |
| `test/` | 15 | 1,300 |
| `supabase/functions` (TS) | 17 | 2,019 |
| `functions/index.js` (JS) | 1 | 338 |

---

## 2. Tech used

**Flutter / Dart.** Toolchain in use: Flutter 3.44.0 stable, Dart >= 3.12.0 (from `pubspec.lock`). `pubspec.yaml` declares `environment: sdk: ^3.10.3` only — the Flutter SDK itself is not pinned.

**Platforms.** Android and iOS are configured. `web/`, `macos/`, `windows/`, `linux/` folders exist and the build scripts are current, but `firebase_options.dart` throws `UnsupportedError` for iOS, macOS, Windows and Linux, so only Android (native `google-services.json`) and web are actually wired to Firebase.

**State management.** `flutter_bloc` ^8.1.6 with `equatable`. One approach throughout — no Provider/Riverpod/GetX mixed in. 14 blocs, all registered globally in `MultiBlocProvider` in `main.dart`.

**Navigation.** None declared. No `go_router`, no router file, no named routes: 49 inline `MaterialPageRoute`s plus a `GlobalKey<NavigatorState>` in `main.dart` for the logout reset and the share-intent push. (`README.md` lists `go_router` as a dependency; it is not in `pubspec.yaml`.)

**Dependency injection.** `MultiRepositoryProvider` with repositories constructed inline inside `FynxTestApp.build()`.

**Key packages**

| Purpose | Package |
| --- | --- |
| State | `flutter_bloc` ^8.1.6, `equatable` ^2.0.5 |
| Firebase | `firebase_core` ^4.4.0, `firebase_auth` ^6.1.4, `cloud_firestore` ^6.1.2, `firebase_app_check` ^0.4.8 |
| Secondary backend | `supabase_flutter` ^2.8.0, `http` ^1.2.2 |
| Local storage | `hive` / `hive_flutter`, `flutter_secure_storage` ^10.3.1, `path_provider` |
| OCR / scanning | `google_mlkit_document_scanner`, `google_mlkit_text_recognition`, `image_picker` |
| SMS / telephony | `another_telephony` ^0.4.1, `receive_sharing_intent`, `android_intent_plus` |
| Voice | `record` ^7.1.1 |
| Charts / UI | `fl_chart` ^0.70.2, `shimmer`, `google_fonts`, `flutter_markdown` |
| Notifications | `flutter_local_notifications` ^22.3.1, `timezone` |
| Export | `csv`, `pdf`, `share_plus` |
| Misc | `uuid`, `intl`, `flutter_dotenv`, `url_launcher`, `permission_handler`, `flutter_contacts` |
| Dev | `flutter_lints` ^6.0.0, `mocktail`, `bloc_test`, `fake_cloud_firestore`, `flutter_launcher_icons`, `flutter_native_splash` |

**Not used, despite `CLAUDE.md` suggesting them:** `dio`, `drift`, `freezed`, `json_serializable`, `go_router`, `get_it`, `flutter_localizations`, `infinite_scroll_pagination`. There is no HTTP client abstraction (raw `http.post` in one place), no code generation, no local SQL database.

---

## 3. Firebase map

Four Firebase services are used. **Storage, Messaging, Analytics, Crashlytics, Remote Config and Cloud Functions (client SDK) are not used at all** — `firebase_storage`, `firebase_messaging`, `firebase_analytics`, `firebase_crashlytics` and `cloud_functions` are absent from `pubspec.yaml`, even though `functions/index.js` contains deployable Cloud Functions and `google-services.json` names a storage bucket.

### 3.1 Firebase Auth (`firebase_auth`)

| File | Use |
| --- | --- |
| `lib/main.dart` | `Firebase.initializeApp`, auth-instance smoke check, `setPersistence(Persistence.LOCAL)` on web, `currentUser == null` guard on the share-intent handler |
| `lib/data/repositories/auth_repository_impl.dart` | The whole auth surface: sign-up (+ `updateDisplayName`, `sendEmailVerification`, forced sign-out until verified), sign-in (+ `reload`, `emailVerified` gate), sign-out, password reset, resend verification, `reauthenticateWithCredential` + `verifyBeforeUpdateEmail`, and the `authStateChanges()` → `UserEntity` stream |
| All 11 `lib/data/repositories/firestore_*.dart` + `receipt_repository_impl.dart` + `forwarded_sms_repository_impl.dart` + `chat_repository_impl.dart` | `FirebaseAuth.instance.currentUser?.uid` to scope every Firestore path |
| `lib/data/services/supabase_functions_client.dart` | `getIdToken()` to authenticate Edge Function calls |
| `lib/data/services/voice_extraction_service.dart` | `getIdToken()` for `extract-transaction` |
| `lib/presentation/pages/voice/review_extracted_transaction_screen.dart` | `currentUser?.uid` sent as `firebase_uid` to `log-voice-transaction` |

### 3.2 Cloud Firestore (`cloud_firestore`)

| File | Use |
| --- | --- |
| `firestore_transaction_repository.dart` | CRUD on `transactions`, `orderBy('date')` |
| `firestore_budget_repository.dart` | CRUD on `budgets`, `FieldValue.increment` on `spent` |
| `firestore_category_repository.dart` | `snapshots()` live stream on `categories` + batch seeding of defaults + batch reset |
| `firestore_debt_repository.dart` | CRUD on `debts` |
| `firestore_vault_repository.dart` | CRUD on `vaults` |
| `firestore_subscription_repository.dart` | CRUD on `subscriptions` |
| `firestore_copilot_repository.dart` | CRUD on `planned_purchases` and `challenges` |
| `firestore_credit_score_repository.dart` | `credit_score_history` (month-keyed upsert, `limit(months)`) and `lender_referrals` |
| `receipt_repository_impl.dart` | CRUD on `receipts` |
| `forwarded_sms_repository_impl.dart` | CRUD on `forwarded_sms` |
| `chat_repository_impl.dart` | `chat_sessions` + nested `messages`; also executes the AI tool calls |
| `auth_repository_impl.dart` | The `users/{uid}` profile doc |
| `lib/data/models/category_model.dart` | `DocumentSnapshot` → `CategoryEntity` |
| `lib/presentation/pages/profile/edit_profile_page.dart` | **Direct** read/`update` of `users/{uid}` from a widget |
| `lib/presentation/pages/settings/settings_page.dart` | **Direct** read/`update` of `users/{uid}.preferences` from a widget |

Security is enforced by `firestore.rules`: `users/{userId}` is readable/writable only by its owner, with `onyxPoints`, `subscriptionTier` and `subscriptionExpiresAt` locked against direct client writes (diff-based), a create rule that forces their initial values, a subcollection wildcard deliberately scoped to require one explicit segment, and a catch-all deny. `firestore.indexes.json` is empty.

### 3.3 Firebase App Check (`firebase_app_check`)

Only `lib/main.dart`. Activated with the debug provider in debug builds and Play Integrity / App Attest in release, wrapped in a `try/catch` that never blocks startup. Enforcement in the Firebase console is unverified; the code comments say it is not yet turned on.

### 3.4 Cloud Functions (deployed code, no client SDK)

`functions/index.js` holds four Blaze-plan functions — `generateGeminiContent` (auth-gated Gemini relay with a 30/hour per-user limit), `pruneUnverifiedAccounts` (daily), `revokeSessions`, `revokeSessionsForPasswordReset` (3/day per account), `awardOnyxPoints` — and `functions/test/auth-gate.test.js`. **The app never calls them.** Because the Firebase project is on Spark, every one of them was re-implemented as a Supabase Edge Function, and the app calls those instead via plain HTTPS.

### 3.5 Supabase Edge Functions (the de facto Firebase-Functions replacement)

Nine functions in `supabase/functions/`, all with `verify_jwt = false` except `log-voice-transaction`, each verifying a Firebase ID token itself against Google's JWKS in `_shared/google-auth.ts` and acting as the Admin SDK would through the Firestore/Identity Toolkit REST APIs (`_shared/firebase-rest.ts`), authenticated by a service account.

| Function | Called from | Purpose |
| --- | --- | --- |
| `generate-gemini-content` | `gemini_client.dart` → chat, receipts, SMS, copilot | Server-side Gemini key; 30 calls/hour/user |
| `extract-transaction` | `voice_extraction_service.dart` | Voice → Gemini; verified-email gate, 3 MiB body cap, MIME allow-list, audio signature check, 30/h + 150/day Postgres-backed limits, fails closed |
| `award-onyx-points` | `auth_repository_impl.awardOnyxPoints` | Fixed server-side point amounts, one claim per challenge |
| `revoke-sessions` | `auth_repository_impl.revokeAllSessions` | "Log out of all devices" |
| `revoke-sessions-password-reset` | `auth_repository_impl.sendPasswordResetEmail` (fire-and-forget) | Unauthenticated, enumeration-safe, 3/day per account |
| `log-voice-transaction` | `review_extracted_transaction_screen.dart` | Mirrors a voice transaction into Supabase Postgres |
| `prune-unverified-accounts` | pg_cron (migration 0002) | `x-cron-secret`-gated daily cleanup |
| `safepay-webhook` | Safepay servers | HMAC-verified; the only path allowed to set `subscriptionTier` |
| `create-subscription-checkout`, `check-usage-limit` | legacy app versions | Now stubs returning 410 / unconditional `allowed: true` (uncommitted paywall removal) |

Supabase also provides three Postgres migrations: a `transactions` mirror table with RLS and no client policies, the pg_cron schedule, and the `consume_rate_limit` service-role RPC.

### 3.6 Secrets posture

Clean. `.env` (only `SUPABASE_URL` / `SUPABASE_ANON_KEY`, both public by design) and `functions/.secret.local` are gitignored and were **never committed** — verified across all 1,298 objects in history. No service-account private key is in history. The Gemini key was moved server-side. The only keys in the repo are the Firebase `apiKey` values in `lib/firebase_options.dart` and `android/app/google-services.json`, which Firebase documents as project identifiers rather than secrets — their protection is the Firestore rules plus Google Cloud API-key restrictions.

---

## 4. Data model

Firestore is organised as one document per user with eleven subcollections. There are no root-level collections other than `users`, and no cross-user references — every relationship is a string id stored on a sibling document.

```
users/{uid}
├── transactions/{transactionId}
├── budgets/{budgetId}
├── categories/{categoryId}
├── receipts/{receiptId}
├── forwarded_sms/{recordId}
├── debts/{debtId}
├── vaults/{vaultId}
├── subscriptions/{subscriptionId}
├── planned_purchases/{purchaseId}
├── challenges/{challengeId}
├── credit_score_history/{yyyy-MM}
├── lender_referrals/{autoId}
├── chat_sessions/{sessionId}
│   └── messages/{autoId}
└── _rateLimits/{gemini|passwordResetRevoke}
```

### `users/{uid}`

| Field | Type | Written by | Notes |
| --- | --- | --- | --- |
| `email` | string | `signUp`, `updateEmail` | |
| `fullName` | string | `signUp` | **This is the field `AuthRepositoryImpl.user` reads for `displayName`** |
| `displayName` | string | `edit_profile_page.dart` | Written but never read back — see H3 |
| `phoneNumber`, `bio` | string | `edit_profile_page.dart` | Not on `UserEntity` |
| `createdAt`, `updatedAt` | serverTimestamp | signup / profile edits | |
| `monthlyIncome` | double | `updateFinancialProfile` | Default `0.0` |
| `currency` | string | `updateFinancialProfile` | Default `'USD'` |
| `onyxPoints` | int | **Edge Function only** (rules block client writes) | |
| `requiresEmailVerification` | bool | `signUp` | Legacy accounts lack it and skip the gate |
| `preferences.{autoScanReceipts,pushNotifications,emailReports}` | bool | `settings_page.dart` | Nested map, written with dotted paths |
| `subscriptionTier`, `subscriptionExpiresAt` | string / timestamp | `safepay-webhook` only | Rules block client writes; **no client code reads them any more** |

### Subcollections

| Collection | Doc id | Fields |
| --- | --- | --- |
| `transactions` | app-supplied | `id`, `merchant`, `amount` (num), `date` (Timestamp), `isIncome` (bool), `category`, `paymentMethod`, `source` (`"TransactionSource.manual\|receipt\|sms\|voice"`), `receiptId?`, `smsRecordId?`, `voiceRecordId?` |
| `budgets` | auto or app | `category`, `limit`, `spent`, `period` (`Monthly`/`Weekly`) |
| `categories` | auto | `name`, `iconName`, `colorHex`, `type` (expense/income), `isDefault` |
| `receipts` | app-supplied | `id`, `imagePath` (**device-local file path**), `merchantName`, `amount`, `category`, `dateTime` |
| `forwarded_sms` | UUID v4 | `id`, `rawText`, `status` (parsed/notTransaction/failed), `merchantName?`, `amount?`, `category?`, `isIncome?`, `dateTime`, `transactionId?` |
| `debts` | UUID v4 | `id`, `personName`, `phoneNumber?`, `amount`, `dateTime`, `type` (`"DebtType.lended\|borrowed"`), `isSettled` |
| `vaults` | UUID v4 | `name`, `targetAmount`, `savedAmount`, `colorHex`, `iconName`, `createdAt` |
| `subscriptions` | UUID v4 | `name`, `amount`, `nextDueDate`, `cycle` (BillingCycle), `category` |
| `planned_purchases` | timestamp id | `name`, `amount`, `targetDate`, `createdAt`, `aiAdvice?` |
| `challenges` | timestamp id | `id`, `title`, `description`, `weekStart`, `isAccepted`, `isCompleted`, `completedAt?`, `savingsAmount?`, plus `rewardedAccept`/`rewardedComplete` set by the Edge Function |
| `credit_score_history` | `yyyy-MM` | `overallScore` (int), `savedAt` |
| `lender_referrals` | auto | `score`, `band`, `consentedAt` |
| `chat_sessions` | auto | `title`, `updatedAt`, `isPinned` |
| `chat_sessions/{id}/messages` | auto | `text`, `role` (user/model), `timestamp` |
| `_rateLimits` | `gemini`, `passwordResetRevoke` | `windowStart` (ms epoch), `count` |

### Relationships

- **transaction ↔ receipt** — `transactions.receiptId` → `receipts/{id}`, and the transaction's own id is `"tx_{receiptId}"`. Deleting a receipt cascades to the transaction and reverses the budget (`DeleteReceiptUseCase`).
- **transaction ↔ forwarded SMS** — `transactions.smsRecordId` → `forwarded_sms/{id}`, `forwarded_sms.transactionId` back (a true bidirectional pair), transaction id `"tx_{recordId}"`. Same cascade via `DeleteForwardedSmsUseCase`.
- **transaction ↔ voice** — `transactions.voiceRecordId` holds a UUID that exists **only** in the Supabase `transactions` mirror table, not in Firestore. One-way, unenforced.
- **transaction → budget** — joined by the `category` *string*, not an id. `AddTransactionUseCase`/`DeleteTransactionUseCase` increment/decrement `budgets.spent` for the matching category name. Renaming a category silently orphans the link.
- **transaction → category** — also by name string; `categories` docs are display metadata only and nothing validates that a transaction's category still exists.
- **challenge → onyxPoints** — `award-onyx-points` reads `challenges/{id}`, checks `isAccepted`/`isCompleted`, sets `rewardedAccept`/`rewardedComplete` and increments `users/{uid}.onyxPoints` in one transaction.
- **Supabase `transactions`** — a flat mirror keyed by `firebase_uid` (a plain string column, no FK, no RLS policy for clients), written only by `log-voice-transaction` with the service-role key.
- **Local (Hive)** — box `settings` (`theme_mode`, `currency`, `has_seen_onboarding`, `sms_auto_capture_enabled`) and box `sms_pending_capture_queue` (retry queue of `{sender, body, receivedAt}`). The last-used login email lives in `flutter_secure_storage`, migrated out of Hive on startup. No local mirror of any Firestore data and no schema/migration mechanism.

---

## 5. Problems compared to CLAUDE.md

**42 findings: 5 Critical · 12 High · 15 Medium · 10 Low.**

### Critical

| # | Problem | File(s) | Fix idea |
| --- | --- | --- | --- |
| C1 | **No pagination anywhere.** `getTransactions()` fetches the entire `transactions` collection with `orderBy('date')` and no `limit`, and `TransactionBloc` holds all of it in memory; `getReceipts`, `getDebts`, `getVaults`, `getSubscriptions`, `getForwardedSms`, `getChallenges`, `getPlannedPurchases` and `getMessages` do the same. Dashboard, history, insights, analytics, copilot and credit score all read from that one list. A long-term user pays for and parses thousands of documents on every cold start. Breaks `CLAUDE.md` never-ignore rules #2 and #9 and all of §6. | `lib/data/repositories/firestore_transaction_repository.dart:48`, `receipt_repository_impl.dart:43`, `firestore_debt_repository.dart:14`, `firestore_vault_repository.dart:14`, `firestore_subscription_repository.dart:48`, `forwarded_sms_repository_impl.dart:71`, `firestore_copilot_repository.dart:19`, `chat_repository_impl.dart:126` | Add `limit(20)` + `startAfterDocument` cursor paging to the repository interfaces, and one reusable paginated list controller/widget that every list screen uses. |
| C2 | **AI chat executes financial mutations with no validation and no confirmation.** `add_transaction`, `delete_transaction`, `add_budget` and `update_income` tool calls are run straight from the model's output: `args['amount'] as num` (no range check), `args['category'] as String` (no clamp to the user's category list), unchecked casts that throw on an unexpected type, and no "are you sure?" step. The prompt also embeds 30 days of merchant names, which can originate from an SMS an attacker sent the user or a receipt they handed over — an indirect prompt-injection path to `delete_transaction`/`update_income`. Note the SMS path *does* clamp its AI output (`forwarded_sms_repository_impl.dart:38`); the chat path does not. | `lib/data/repositories/chat_repository_impl.dart:302-360`, `:452` | Validate and clamp every tool argument (positive bounded amount, category ∈ user's list, id ∈ loaded transactions), require explicit in-UI confirmation for write/delete tools, and fence the injected context so merchant text can't read as instructions. |
| C3 | **No global error handling and no crash reporting.** `FlutterError.onError`, `PlatformDispatcher.instance.onError`, `ErrorWidget.builder` and `runZonedGuarded` are all absent, and neither Crashlytics nor Sentry is a dependency. An uncaught error in release produces a grey/blank screen and no report reaches you. Breaks §9 and §13. | `lib/main.dart:185` | Wrap `runApp` in `runZonedGuarded`, set the three handlers, add `ErrorWidget.builder` for a friendly fallback, and wire `firebase_crashlytics` or Sentry before the next release. |
| C4 | **Android release builds are not shrunk, not obfuscated, and fall back to debug signing.** `buildTypes.release` declares `proguardFiles` but never sets `isMinifyEnabled`/`isShrinkResources`, so R8 is off and the ProGuard rules are dead config. No `--obfuscate`/`--split-debug-info` is documented, and with no `keystore.properties` the release build is signed with the debug key. There are also no dev/staging/prod flavors. Breaks §13. | `android/app/build.gradle.kts:71-88` | Set `isMinifyEnabled = true` and `isShrinkResources = true`, create and commit the keystore config path (not the keystore), add flavors, and build with `--obfuscate --split-debug-info=`. |
| C5 | **Transaction and budget writes are not atomic.** `AddTransactionUseCase` writes the transaction, then separately increments `budgets.spent`. If the second call fails (offline, timeout, no matching budget doc) the transaction is saved and the budget silently drifts — permanently, since nothing ever recomputes `spent` from the transactions. `DeleteTransactionUseCase` has the mirror problem. | `lib/domain/usecases/transaction/add_transaction.dart:12`, `delete_transaction.dart:12` | Do both writes in one Firestore `WriteBatch`/`runTransaction` inside the repository, or derive `spent` from a query instead of storing it. |

### High

| # | Problem | File(s) | Fix idea |
| --- | --- | --- | --- |
| H1 | **`log-voice-transaction` trusts `firebase_uid` from the request body.** It is the one function left on Supabase's default JWT check, which the app's public anon key satisfies — so anyone who unzips the APK can insert rows attributed to any uid. The file documents this itself. | `supabase/functions/log-voice-transaction/index.ts:30`, `supabase/config.toml` | Call `requireFirebaseUser(req)` like every sibling function and use `user.uid` instead of the body field; set `verify_jwt = false`. |
| H2 | **Raw exception text is shown to users; there is no `Result`/`Failure`/`ApiResponse<T>` layer at all.** Repositories throw bare `Exception(String)`, blocs store `e.toString()`, and `AppShell` renders it verbatim: `AppToast.error(context, 'Error: ${state.errorMessage}')`. `gemini_receipt_processor` goes further and appends the upstream error: `"$userFriendlyMessage (Details: $lastError)"`. Chat surfaces "check your usage on the Google AI Studio dashboard" to end users. Breaks never-ignore rules #10 and #11 and all of §5/§9. | `lib/app_shell.dart:39`, `lib/presentation/bloc/transaction_bloc.dart:43`, `lib/data/services/gemini_receipt_processor.dart:96`, `lib/data/repositories/chat_repository_impl.dart:400` | Introduce `Failure` subtypes + `Result<T>`, map Firebase/HTTP errors once in the repository layer, and render only mapped messages. |
| H3 | **Profile name edits never take effect.** `edit_profile_page` writes `displayName`, but `AuthRepositoryImpl.user` reads `data['fullName']` (which only `signUp` ever writes). The save toast says success and nothing changes anywhere in the app. | `lib/presentation/pages/profile/edit_profile_page.dart:75` vs `lib/data/repositories/auth_repository_impl.dart:57` | Standardise on one field name, migrate existing docs, and move the write behind `AuthRepository`. |
| H4 | **Receipt AI output is passed into the state layer as an unvalidated raw `Map`.** `extractDetailsWithAI` returns whatever `jsonDecode` produced, and `ReceiptProcessHelper` does `result['imagePath'] as String` (throws if the key is missing) with no amount clamp and no category allow-list — so a bad parse writes a wrong transaction *and* corrupts the budget counter. Breaks never-ignore rule #10 and §5. | `lib/core/utils/receipt_process_helper.dart:23-38`, `lib/data/services/gemini_receipt_processor.dart:66` | Parse into a typed model, clamp the amount and category exactly as `parseWithAI` already does, and reject implausible values before saving. |
| H5 | **Receipt images are read and base64-encoded on the UI isolate, uncompressed.** `File.readAsBytes()` + `base64Encode` on a multi-megabyte photo runs on the main isolate — guaranteed jank — and the MIME type is hardcoded to `image/jpeg` regardless of what the picker returned. No `compute()`/`Isolate.run()` exists anywhere in the codebase. Breaks §1. | `lib/data/services/gemini_receipt_processor.dart:8-46` | Compress/resize before upload, move the encode into `Isolate.run()`, and derive the real MIME type. |
| H6 | **16 screens build long lists with `ListView(children: [...])` instead of a builder**, including transaction history, which renders every filtered transaction at once. No `itemExtent`/`prototypeItem` and no `ValueKey` on list rows anywhere. Breaks §1. | `transaction_history_page.dart:87,184`, `analytics_page.dart:89`, `credit_score_page.dart:63`, `income_overview_page.dart:84`, `copilot_page.dart:46`, `balance_page.dart:90`, `insights_page.dart:92`, + 9 more | Convert to `ListView.builder`/`SliverList` with `ValueKey(tx.id)`. |
| H7 | **History search filters the whole in-memory list and rebuilds the entire screen per keystroke.** `_searchCtrl.addListener(() => setState(() {}))` with no debounce, and `_applyFilters` re-`where`s + re-`sort`s every transaction on every rebuild. Filters and search are never sent to the server. Breaks §1 and §6. | `lib/presentation/pages/transaction_history_page.dart:37,46` | Debounce ~300 ms, push search/category/date filters into the Firestore query, and keep the filtered result in bloc state instead of recomputing in `build`. |
| H8 | **Test coverage leaves the UI and most of the state layer untested.** 54 tests pass, but they cover only validators, two aggregators, the voice model, `AuthRepositoryImpl` and three blocs' narrow paths. There are no tests for 11 of 14 blocs, no repository tests besides auth, no widget tests asserting loading/data/empty/error for any main screen, no integration tests, and `test/widget_test.dart` is still the `expect(true, isTrue)` placeholder. None of §12's required cases (offline, 401/403/404/409/422/500, token expiry, backgrounding, double-tap, large font, dark mode) is exercised. | `test/widget_test.dart:4`, `test/` | Add widget tests per screen state, bloc tests for the remaining blocs, and an `integration_test` for login → add → list → logout. |
| H9 | **The 100-point reward is self-grantable.** `firestore.rules` leaves `isAccepted`/`isCompleted` on `challenges` client-writable under the open subcollection rule, so a modified client can mark its own challenge complete and then legitimately claim the points once. The function's own comment admits this. | `firestore.rules:49`, `supabase/functions/award-onyx-points/index.ts:44` | Move challenge completion server-side (validate against real spending) or lock those two fields the way `onyxPoints` is locked. |
| H10 | **Receipt images are stored as device-local file paths in Firestore.** No Firebase Storage upload exists, so every receipt image is lost on reinstall, cache clear or a new device, leaving a Firestore doc pointing at a dead path. | `lib/data/repositories/receipt_repository_impl.dart:31`, `lib/domain/entities/receipt.dart:3` | Upload to Firebase Storage (or Supabase Storage) and persist the remote URL alongside a local cache path. |
| H11 | **Resolved.** Widgets reached past the state layer and called a repository themselves, in more places than the two this row first named. Settings and Edit Profile awaited three `AuthRepository` calls inside dialog `onPressed` handlers — no spinner was possible and a second tap sent a second request — and now go through `AccountActionsCubit`. The receipt detail screen loaded its receipt from its own `initState` with three `setState` fields; it is now `ReceiptDetailCubit` behind a 90-line shell, which also drops the invented “PAYMENT METHOD: CASH” row — a receipt carries no payment method, so the screen was stating a fact about someone's money that nothing supported. `ReceiptPhoto` held a process-wide LRU cache inside its own widget state, so the gallery and the detail screen cached the same photo twice; that is now `ReceiptImageCache` in the data layer, consulted by `ApiReceiptRepository` and emptied when the session ends. | `lib/presentation/bloc/account/account_actions_cubit.dart`, `lib/presentation/bloc/receipt/receipt_detail_cubit.dart`, `lib/data/datasources/receipt_image_cache.dart` | Done. |
| H12 | **Every chat turn ships the user's transaction history to Gemini, uncapped.** `_buildTransactionContext` serialises 30 days of merchants and amounts plus totals into the prompt, re-sent on every message and on every model in the fallback chain, with no size cap and no user-visible disclosure at the point of use. | `lib/data/repositories/chat_repository_impl.dart:452`, `:261` | Cap and summarise the context (aggregates, not raw rows), send it once as `systemInstruction` rather than per turn, and disclose the data sharing in-product. |
| H13 | **Resolved — found after the audit, not in it.** Every entity holds its timestamp in UTC (the DTOs end in `.toUtc()`), and nothing converted back. Two kinds of fault followed. Display: every transaction row, receipt card, debt, chat session, credit-score stamp and exported CSV named the UTC date, so east of UTC anything entered after 7 p.m. local read as the next day — and the exported file the person keeps for their records was wrong the same way. Arithmetic: `dashboard_aggregations._dateOnly` and the insight engine read `.year/.month/.day` off a UTC `DateTime` and compared them against a local month, so a transaction entered in the first hours of the 1st was counted in the month before, the daily cash-flow chart filed this morning's spending under yesterday, and the “days in a row” streak broke on a day it should not have. Verified under `TZ=Asia/Karachi`: a 1 Dec 00:30 local expense bucketed as 30 Nov before the fix. Display now goes through `LocalDates`, which converts once and caches each pattern; grouping goes through `LocalDates.startOfLocalDay` and a local month comparison. The seven-day buckets are also built from calendar fields rather than by subtracting a `Duration`, which lands an hour either side of midnight where the clocks change. | `lib/core/utils/local_dates.dart`, `lib/core/utils/dashboard_aggregations.dart`, `lib/core/utils/insight_engine.dart`, `lib/core/utils/export_service.dart`, `lib/core/widgets/transaction_item.dart`, + 6 screens | Done. |
| H14 | **Resolved — found after the audit, not in it.** Switching automatic SMS capture off did not switch it off. The Settings toggle registered the `another_telephony` listener and wrote a Hive flag; turning it off wrote the flag back and nothing else, and `handleIncomingSms` never read that flag. The platform listener has no removal API and outlives the toggle, and Android keeps the background receiver registered across launches, so the app went on reading bank and wallet messages and writing them as transactions after the person had turned the feature off. Switching it off and on again also registered a second listener, so one message could be captured twice — a duplicate transaction the person has to find in their own history to undo. The flag is now read at `handleIncomingSms`, the one door both the foreground and the background handler come through, and `SmsCaptureSwitch` registers the listener at most once per process. | `lib/data/services/sms_auto_capture_service.dart`, `lib/data/services/sms_capture_switch.dart` | Done. |
| H15 | **Resolved — found after the audit, not in it.** The purchase-plan screen stated four figures about someone's money that nothing supported. Its `build` parsed the AI's reply for `DAILY_TARGET:`, `WEEKLY_TARGET:`, `CATEGORICAL_CUTS:` and `STRATEGY_POINTS:` lines — and the server's prompt asks for none of them, only brief prose — so `advice.contains('DAILY_TARGET:')` was false on every plan ever opened: **DAILY TARGET and WEEKLY GOAL both read `0 PKR` every time**, the “CATEGORY TRIMMING PLAN” always showed “AI analyzing details…”, and “ACTION STEPS” was always an empty card. The “TIMELINE PROGRESS” bar was a hardcoded `value: 0.25`, so it read a quarter done on the day a plan was made and on the day it was due, and `targetDate.difference(now).inDays.abs()` made an overdue plan count back up as “N Days Remaining”. The two targets and the bar are arithmetic on the amount and the dates, which the app already holds: they are now `SavingsPlan`, pure Dart with 11 tests, and the targets are absent rather than zero once the date has gone. The two sections that could never fill are gone and the advice is shown as the paragraph it is. The parsing — `split(':')[1]` and index arithmetic over untrusted model output, re-run on every rebuild — is gone with them (never-ignore rule 3, §5, §1). | `lib/domain/entities/savings_plan.dart`, `lib/presentation/pages/copilot/widgets/purchase_plan_view.dart` | Done. |
| H16 | **Resolved — found after the audit, not in it.** Two things the Challenge Hub stated about someone's record were not read from it. The Onyx card printed a fixed `'GOLD TIER'` — a rank the app has no notion of — beside every point total, shown alike at 0 points and at 5,000, and contradicting the Onyx screen one tap away, which computed `STRATEGIST` / `VISIONARY` / `FINANCIAL LEGEND` from the same number. And the “COMPLETION TREND” chart was capped at `maxY: 5, // Static max for now`, so a month with seven finished challenges was drawn as five and read as five, understating the person's best month; its buckets came from `c.weekStart.month == month`, **with no year**, so last December's challenges were counted in this December's bar, and off a UTC field rather than the local month (H13 again). The level rule is now `OnyxLevel` and the buckets `ChallengeMonth`, both pure Dart with tests, and both screens read them; the ceiling follows the data with a floor of 4. The card was a bare `GestureDetector`: no ripple, and nothing told a screen reader it could be tapped. | `lib/domain/entities/onyx_level.dart`, `lib/domain/entities/challenge_month.dart`, `lib/presentation/pages/copilot/widgets/` | Done. |
| H17 | **Resolved — found after the audit, not in it.** The receipts gallery stated the pages it had loaded as lifetime figures. Its header read `Receipts 20` and `Total Spend PKR 4,500` off `state.items`, which since paging (C1) holds only what has been fetched, so an account with three hundred receipts was told its total spend was the first twenty — the figure a person would check against their own budget. The API returns no count with a page, so the header now says what the numbers are: `Receipts loaded` / `Spend loaded` with a trailing `+` while pages remain, spelled out in full for a screen reader, and the plain words once everything is in. Three faults in the same screen came out with it: `ReceiptPhoto` drew `Image.memory` with no `cacheWidth`, decoding a ~3,000 px camera photo at full size (about 36 MB) for each 180 px tile, twelve at a time (§1); the first-page skeleton and the empty view were a `GridView` and a `Center` inside `SliverFillRemaining(hasScrollBody: false)`, and a scrollable there asserts “RenderViewport does not support returning intrinsic dimensions” in debug and collapses to nothing in release, so the skeleton never appeared; and the tile's fixed `childAspectRatio: 0.78` left ~48 px for three lines of text, which overflowed by 74 px at twice the system font — the amount unreadable on every card. The detail screen said `Rs.` for the one figure the gallery labelled `PKR`. | `lib/presentation/pages/receipts/`, `lib/presentation/widgets/receipts/receipt_photo.dart` | Done. |
| H18 | **Resolved — found after the audit, not in it.** Settings offers thirty currencies and saves the choice to the server, and seven screens read it — while twenty-nine other places wrote `PKR` (or `Rs.`) straight into the string. An account set to dirhams saw `د.إ` on the dashboard and its transaction list, and `PKR` on the same figures in receipts, the budget planner, analytics, the purchase planner, the forecast, the insight feed, the scan and SMS review forms, the CSV and PDF export, and the prompt sent to the model — which was told the wrong unit for the person's money and answered in it. One canned challenge named a threshold of “500 PKR” outright. `Money.format` already took a `symbol:`, so there was no formatter to write: the sites now read the account's currency, through one `BuildContext` extension that also replaced the seven copies of `CurrencyHelper.getSymbol(context.select(…))`. The three pure-Dart consumers take it as a parameter, since `InsightEngine` runs on another isolate and `ExportService` and the Copilot prompt builder are not widgets; the two blocs keep the latest value from the auth stream, because both also regenerate on their own when a transaction lands. **Not addressed, and needing a decision:** switching currency relabels existing amounts rather than converting them, and minor units stay hundredths, which is wrong for the zero-decimal currencies in that list (JPY, KRW). A per-transaction currency and an FX rate are the real fix. | `lib/presentation/widgets/account_currency.dart` and 29 call sites | Done, bar the conversion question. |
| H19 | **Resolved — found after the audit, not in it.** Add Debt refused a form without saying so, and could save a figure nobody typed. `_submit` returned on a blank amount, on a blank typed name and on no contact chosen, each without a word, so SAVE ENTRY did nothing and explained nothing. An unreadable amount was not refused at all: it fell through `Money.tryParse(_amountController.text) ?? 0` and **saved a debt of zero**, a record of money owed that says the amount is nothing. A failed save was never shown either — `DebtState` carries a typed `failure` and the page listened only for `addSuccess` — so the person stayed on the form with no word and tapped again, and two taps made two entries with two UUIDs the server cannot tell apart. The form is now a `Form` with `Validators.amount` and `Validators.name`, validating as the person types; who the entry is with is answered beside the field; the button holds and spins while a save is in flight; and a failure is said and the button released. Three more: a refused contacts permission came back from `ContactHelper` as an empty list, which no screen can tell from an empty address book, so Add Debt showed a search box over nothing for ever — it now says so and offers Settings, and opens on the typed fields; the lent/borrowed pair were `GestureDetector`s, with no ripple and nothing announced, on the control that decides whether the person is owed money or owes it; and the contact list sat in a coloured `Container`, so no row ever rippled (Flutter says so in debug, and nothing was running to hear it). 539 lines → 261, over four widget files, with 14 widget tests. | `lib/presentation/pages/debt/`, `lib/core/utils/contact_helper.dart` | Done. |

| H20 | **Resolved — found after the audit, not in it.** The voice screen could spin for ever, and said nothing when recording would not start. `_processRecording` read the file and called the extraction service inside a `try` that had **only a `finally`** — no `catch` — so a recording that could not be read threw straight past the screen: `_isProcessing` was never cleared, and the person was left watching a spinner with no message, no retry and no way back but the system back gesture (CLAUDE.md §3: no screen may stay on an endless spinner). Starting the recording was worse. `_recorder.start(...)` was tried with AAC and, on a throw, with Opus inside a bare `catch (_)`; when the second also threw — a phone whose encoders both refuse — the exception escaped an `async` callback with nothing awaiting it, so Flutter logged it where no user can see and **the screen simply did not change**: the mic sat there, tapped and dead. Both paths now end in the app's own words — "This phone could not start recording. Try typing it instead." and "That recording could not be read. Please try again." — beside Try Again and Type Instead, with the cause logged through `AppLogger` for us and never shown to them (§11). Three more: the pulse, ripple and dial `AnimationController`s were started with `repeat()` in `initState` and ran for the whole life of the screen, rebuilding sixty times a second to apply `scale: 1.0` while the screen sat idle, and ignored the system's "remove animations" entirely — they now run only while recording, and not at all when animations are off; the mic was an unlabelled `GestureDetector`, so the one control on the screen was invisible to a screen reader and never rippled — it is now a labelled button that says whether it will start or stop; and the service was built in the State (`VoiceExtractionService(VoiceRemoteDataSource(di<ApiClient>()))`), an API client assembled inside a widget, now resolved from `get_it` and injectable for tests (§2, §15 rule 3). Two races in the code it moved were closed on the way: the stage stayed `idle` for as long as the microphone dialog was up, so an impatient second tap started a second recording and left the first `Timer.periodic` ticking for the life of the screen, calling `setState` on a screen that had moved on; and the two-minute cap and a tap could stop the recorder twice on the same frame. The two-minute cap now warns at fifteen seconds left instead of cutting off without warning. 490 lines → 304 over four widget files, with 16 widget tests. | `lib/presentation/pages/voice/`, `lib/app/di.dart` | Done. |
| H21 | **Needs a product decision — found after the audit, not in it.** The Onyx screen offers a rewards catalogue that nothing behind it can honour. `_buildRewardsGrid` promises, in the app's own voice, "Onyx Cashback — Convert to 5,000 PKR" for 2,000 Onyx points, a "Premium Tee — Limited Edition Fynx Merch", and a "Glass Theme". There is no redemption endpoint in the backend, no `redemptions` table, no fulfilment of any kind, no merchandise, and no such theme anywhere in the app. A person who saves 2,000 points is being told the app will pay them real money, and it cannot. This is a promise of money and goods, so it is not mine to quietly delete or quietly keep: either the catalogue comes out until there is something behind it, or the three rewards are marked plainly as not yet available, or redemption gets built (endpoint, ledger, fulfilment, and a decision about who pays). Flagged, not changed. | `lib/presentation/pages/copilot/onyx_insights_page.dart:324-345` | Waiting on Hadeeq. |

| H22 | **Resolved — found after the audit, not in it.** Add Subscription refused itself with one vague sentence, closed before it knew whether the save worked, and wrote to its own state from `build`. A blank service name, a blank amount and an amount of nothing all ended in the same five words, "Please enter valid details!", beside no field in particular, so the person was told something was wrong and not what (CLAUDE.md §9). It is now a `Form` with `Validators.name` and `Validators.amount`, validating as they type, with the message under the field it belongs to. `Navigator.pop(context)` fired on the line after the event was dispatched, so a save that failed closed the form, added nothing, and said nothing at all — a subscription the person believes they set up and the app has no record of. It now holds, spins, and either closes on `actionSuccess` or says what went wrong and releases the button, which also means two quick taps can no longer make two subscriptions with two ids the server cannot tell apart (§12). Three more: `build` assigned to `_selectedCategory` whenever the loaded categories did not hold the current value — a write to state during layout, in a method §1 requires to be pure — now computed and never stored; the next-due-date row and the save button were bare `GestureDetector`s, so neither rippled, neither was announced, and the date row had no minimum height — both are now labelled buttons; and "ACTIVATE RADAR" overflowed a small phone at twice the font size. The full-screen `BackdropFilter` behind the form is unchanged, but its two orbs now sit in their own `const` widget behind a `RepaintBoundary`, so the blur is not re-rasterised on every keystroke. 456 lines → 173 over six widget files, with 15 widget tests. | `lib/presentation/pages/subscriptions/` | Done. |

| H23 | **Resolved — found after the audit, not in it.** The screen that writes a spoken transaction into someone's ledger had a notes box that threw away what was typed in it. `_notesController` was filled from the extraction, shown as a three-line field under "Notes (optional)", and never read again: `TransactionEntity` has no notes field, so every word anyone ever typed there was discarded on save, silently. The box is gone — what was said is already shown above it, word for word, in the transcript card, so nothing is lost — and a real notes field is left as an entity → DTO → Prisma change rather than a field that pretends. Two more, both on the one screen that commits a guess to someone's accounts: the `BlocListener` watched `addSuccess` alone, so a write that failed left the person sitting on a form they had already recorded, reviewed and confirmed, with the button ready again and not a word about what happened; and the date came from the model, which can answer with one in the future ("I'll pay next Friday"), while `showDatePicker` asserts that the initial date is not after the last — so opening the picker on such a guess **threw in debug and would crash in release**. The date is now clamped to the range the picker accepts, both on the way in and when it opens. The amount and the name were checked with toasts beside no field in particular, and are now validated in the `Form` as they type; the amount field shows the account's own currency; the save button holds and spins, so two taps cannot write two transactions; and "Expense"/"Income" side by side in `Expanded`s overflowed a small phone at twice the font size, which is now a `Wrap`. 349 lines → 168 over five widget files, with 13 widget tests. | `lib/presentation/pages/voice/` | Done. |

| H24 | **Resolved — found after the audit, not in it.** Fund Vault moved money and closed before it knew whether the move had landed. `Navigator.pop(context)` ran on the line after `UpdateVaultRequested` was dispatched, and `VaultState` had no success flag at all, so a deposit the server refused looked exactly like one it accepted: the sheet slid away, the figure the person had just set was gone, and nothing was said. The same was true of "Empty Vault (Withdraw All)", which popped the dialog and the sheet on the same line and could leave a vault's whole balance where it was while telling the person it had been handed back. `VaultState` now carries `actionSuccess`, emitted by `VaultBloc._mutate` before the reload, and the sheet holds, spins, and either closes on the write or says what went wrong and lets them try again. Three more: `_colorFromHex` was copied into three vault files with three different behaviours — one returned blue on a malformed value, one returned blue only on an empty one, and the third, on Create Vault, let `int.parse` throw, which would have taken the screen down; there is now one `colorFromHex` in `core/utils` that falls back rather than throwing, and reads `0xAARRGGBB` as well. The 72-point figure and its currency symbol sat side by side in a `Row` and overflowed at twice the system font size, the sheet could not scroll when it grew taller than the room a bottom sheet is given, and the slider read out "1250.5" to a screen reader rather than an amount of money. 371 lines → 181 over three widget files, with 15 widget tests. | `lib/presentation/pages/vault/`, `lib/presentation/bloc/vault/`, `lib/core/utils/hex_color.dart` | Done. |

| H25 | **Resolved — found after the audit, not in it.** Settling every debt left a blank screen rather than the empty state. The list walked `state.debts` — all of them, settled included — and rendered each settled one as a `SizedBox.shrink()`, while the empty check asked whether there were any debts *at all*. So someone who paid off or was paid back everything they had recorded got a header reading "ACTIVE DEBTS — 0 Items" over nothing, and never "NO ACTIVE DEBTS": the one moment the screen had good news was the one moment it looked broken. The active list is now worked out once and used for the count, the rows and the empty state alike. Two more: SETTLE wrote `isSettled: true` on a single tap, and nothing anywhere in the app can un-settle a debt, so a mis-tap removed the record of money owed for good, with no question asked and no way back — it now asks, naming the person and which way the money went; and a settle the server refused said nothing at all, because the screen only ever showed `errorMessage` in place of an empty list, so the row stayed exactly as it was and the person had no idea the write had not happened. Not one figure on this screen carried a currency either (audit H18): both summary cards and every row read as bare numbers. 368 lines → 226 over two widget files, with 17 widget tests. | `lib/presentation/pages/debt/` | Done. |

| H26 | **Resolved — found after the audit, not in it.** The Co-Pilot's error state was a dead end: `Center(child: Text(state.message))`, the message and nothing to do about it — no Retry, on a screen whose whole content comes from one load that had just failed. Worse, the `builder` ended in `return const SizedBox.shrink()`, so any state it did not match showed a blank screen with no spinner, no message and no way forward, which is exactly what CLAUDE.md §3 forbids. Both now go through the shared `AppErrorView` and `AppLoadingView`, so a failure offers Retry and a load says what it is doing to a screen reader. Two more: "+ Plan", the only way to plan a purchase, was a `GestureDetector` — no ripple, nothing announced, and 32 logical pixels tall against the 48 §11 asks for — and it sat in a `Row` with its heading, which together are wider than a small phone at a large font, as were the rocket and "Your AI financial advisor" in the title block. `_CopilotView` was also a `StatefulWidget` with no state of any kind: no fields, no `initState`, no `dispose`. 362 lines → 34 for the page and 233 for the view it provides, over five more widget files, with 8 widget tests — the first this tab has had. | `lib/presentation/pages/copilot/` | Done. |

### Medium

| # | Problem | File(s) | Fix idea |
| --- | --- | --- | --- |
| M1 | `CategoryBloc` never overrides `close()`, so its Firestore `snapshots()` subscription is never cancelled — and the file ends in a block of unresolved "what should I do here" comments. Breaks never-ignore rule #12. | `lib/presentation/bloc/category/category_bloc.dart:10,95-107` | Override `close()` to cancel `_categorySubscription`; delete the leftover comments. |
| M2 | Four `StatefulWidget`s create `TextEditingController`s and never dispose them. | `create_vault_page.dart`, `settings/category_management_page.dart`, `debt/add_debt_page.dart`, `budget/budget_planner_page.dart` | Add `dispose()` overrides. |
| M3 | No router: 49 inline `MaterialPageRoute`s, no named routes, no auth redirect/guard, no deep links. `CLAUDE.md` §11 asks for a single router file; `README.md` claims `go_router` is already used. | `lib/` (49 sites), `lib/app_shell.dart` | Introduce `go_router` with one route table, a logged-in redirect, and id-based paths. |
| M4 | Form validation is ad-hoc. Only `edit_profile_page.dart` uses `Form`/`TextFormField` validators; everywhere else (login, signup, add expense, add income, add debt, vaults, subscriptions) validates with `if` checks inside `onPressed` and a toast. Server field errors are never mapped back to inputs. Breaks §9. | `login_page.dart:205`, `signup_page.dart:193`, `add_expense.dart:55`, `income/add_income_page.dart`, + others | Wrap each form in `Form` + `TextFormField` with the shared `Validators`, and surface per-field server errors. |
| M5 | Ten id generation sites use `DateTime.now().millisecondsSinceEpoch`/`microsecondsSinceEpoch` instead of a UUID, even though `uuid` is already a dependency and used elsewhere. Two rapid saves or two offline devices can collide. Breaks §8. | `add_expense.dart:67`, `income/add_income_page.dart:51`, `copilot_bloc.dart:93,259,283,289,295`, `chat_repository_impl.dart:329,337`, `receipt_process_helper.dart:23` | Use `const Uuid().v4()` consistently. |
| M6 | Four repositories fall back to `_userId = "anonymous"` when signed out and then silently return `[]` or `return;` instead of surfacing an error — so a signed-out bug looks like empty data. | `receipt_repository_impl.dart:21`, `forwarded_sms_repository_impl.dart:22`, `firestore_copilot_repository.dart:12`, `chat_repository_impl.dart:93` | Throw a typed `UnauthorizedFailure` instead of substituting a fake uid. |
| M7 | No `freezed`/`json_serializable`. Every one of the 12 Firestore repositories hand-writes the same `(data['x'] as num?)?.toDouble() ?? 0.0` / `Timestamp?` / enum-from-`toString()` parsing, and `source`/`type` are persisted as `"TransactionSource.manual"`-style stringified enums that break if the enum is renamed. Breaks §5. | `lib/data/repositories/*.dart` | Generate DTOs with `freezed` + `json_serializable`; persist enums by `.name`. |
| M8 | No `compute()`/`Isolate.run()` anywhere, while `InsightEngine` (475 lines of repeated `where`/`fold` over the full transaction list), `CreditScoreCalculator` and the CSV/PDF export all run synchronously on the UI isolate. | `lib/core/utils/insight_engine.dart`, `lib/domain/usecases/credit_score/calculate_credit_score.dart`, `lib/core/utils/export_service.dart` | Move the heavy aggregations off the main isolate and memoise per transaction-list identity. |
| M9 | **In progress.** Screens far exceeded the §10 budgets (≈300 lines/file, ≈80 lines/`build`). Split so far, each into a shell over small widget classes rather than `Widget _buildX()` helpers: `balance_page` 838, `chat_page` 797, `dashboard` 762, `budget_planner_page` 656, `add_expense` 625, `signup_page` 640→210, `scan_receipt_page` 614→26, `edit_profile_page` 605→225, `login_page` 489→203, `add_sms_transaction_page` 296→226, `receipt_detail_page` 370→99, `settings_page` 513→207, `purchase_plan_page` 590→73, `challenge_analytics_page` 577→36, `receipts_gallery_page` 523→158, `add_debt_page` 539→261, `voice_transaction_screen` 490→304, `add_subscription_page` 456→173, `review_extracted_transaction_screen` 349→168, `fund_vault_modal` 371→181, `debt_overview_page` 368→226, `copilot_page` 362→34. Each split has turned up real faults in the code it moved — an animation that never stopped, a field that accepted a name of spaces, a camera button that swallowed the tap — so the remaining files are being read rather than mechanically chopped. Still over budget: `onyx_insights_page` 414, and ten more between 300 and 340. | `lib/presentation/pages/` | Continue; nothing new may be written over the budget. |
| M10 | Lint config is bare `flutter_lints` with no rules added; 15 analyzer infos are outstanding, including 4 `use_build_context_synchronously` (a `BuildContext` used after `await` behind the wrong `mounted` check), 2 deprecated APIs and a `WillPopScope`. §10 asks for zero analyzer warnings and strict rules. | `analysis_options.yaml`, `edit_profile_page.dart:165-173`, `transaction_history_page.dart:272`, `chat_page.dart:47` | Adopt `very_good_analysis`, fix the context-after-await sites with `context.mounted`, migrate to `PopScope`. |
| M11 | No build flavors and no `--dart-define`. Config is a `.env` file shipped as a Flutter asset, and there is one Firebase project for every environment. Breaks §4 and §13. | `pubspec.yaml:68`, `lib/main.dart:108`, `android/app/build.gradle.kts` | Add dev/staging/prod flavors fed by `--dart-define-from-file`, one Firebase project each. |
| M12 | Accessibility is largely unaddressed: 6 `Semantics`/`tooltip` uses across 73 page files, icon-only buttons throughout the dashboard/FAB/nav with no labels, and `textScaler` never consulted. §11 requires labels, 48×48 targets and text that scales. | `lib/presentation/pages/`, `lib/core/widgets/` | Add `Semantics`/`tooltip` to icon-only controls and test at 200% font scale. |
| M13 | Responsiveness relies on fixed sizes: only 2 `LayoutBuilder`/`MediaQuery.sizeOf`/`textScaler` uses in all of `lib/`, against 46 three-digit hardcoded `width:`/`height:` literals. No tablet layout. | `lib/presentation/pages/` | Replace fixed sizes with `Flexible`/`Expanded`/`LayoutBuilder`, verify on small phone, large phone and tablet. |
| M14 | **Resolved.** SMS auto-capture saved AI-parsed transactions headlessly with no review step -- every other AI entry path has one. One bad parse silently became a transaction *and* a budget increment, from a background isolate where errors are invisible. Capture now has a mode, chosen in Settings: *Ask me first* (the default) holds the record as `pendingApproval`, writes nothing, and raises a notification carrying Approve and Delete; *Log it straight away* keeps the old behaviour. An answer tapped on the notification is queued in Hive by the background isolate and carried out by `SmsApprovalService` in the app's own isolate, so a tap is never lost and never half-applied. The same two answers are on the Messages screen for anyone who dismissed the notification. | `lib/data/services/sms_auto_capture_service.dart`, `lib/data/services/sms_approval_service.dart`, `lib/core/services/sms_approval_queue.dart` | Done. |
| M15 | `CreditScoreBloc` and `CopilotBloc` are app-root singletons that subscribe to four and one bloc streams respectively and recompute on every emission, including during the startup burst when five load events fire at once. They stay alive and recomputing even when their screens are closed. Breaks §3's "keep state close to where it is used". | `lib/presentation/bloc/credit_score/credit_score_bloc.dart:38-49`, `copilot_bloc.dart:35`, `lib/main.dart:476` | Scope them to their routes, or debounce/coalesce the recompute trigger. |

### Low

| # | Problem | File(s) | Fix idea |
| --- | --- | --- | --- |
| L1 | Eight 1-byte placeholder Dart files remain despite a commit that claimed to remove them. | `data/models/subscription/{subscription_model,subscription_status_model}.dart`, `domain/usecases/subscription/{upgrade_to_pro,cancel_subscription,check_subscription_status}.dart`, `pages/subscription_upgrade/{payment_page,widgets/feature_comparison}.dart`, `pages/profile/widgets/subscription_badge.dart` | Delete them. |
| L2 | `ReceiptGridItem` and `ReceiptImageViewer` are never referenced, and both call `Image.network(imageUrl)` on what is actually a local file path — they would always fall through to the error builder. | `pages/receipts/widgets/receipt_grid_item.dart:43`, `receipt_image_viewer.dart:26` | Delete, or fix to `Image.file` and wire them up. |
| L3 | Test/stub code ships in `lib/`: `InMemoryTransactionRepository` lives in `main.dart`, and `firestore_source.dart` / `local_data_source.dart` are TODO stubs the app never uses. | `lib/main.dart:301`, `lib/data/data_sources/remote/firestore_source.dart`, `local/local_data_source.dart` | Move the fake into `test/`, delete the stubs. |
| L4 | 230 hardcoded `Color(0x…)` literals, 207 of them outside `app_colors.dart`, plus `isDark ? x : y` branches in widgets instead of theme-driven colours. Breaks §10/§11. | `dashboard.dart` (20), `receipts_gallery_page.dart` (12), `onyx_insights_page.dart` (11), + others | Move every colour into `ColorScheme`/`ThemeExtension`. |
| L5 | `lib/l10n/app_en.arb` and `app_ur.arb` are both 0 bytes, `flutter_localizations` is not a dependency, and all user-facing text is hardcoded English — including an Urdu greeting ("Assalam-o-Alaikum") baked into the dashboard. | `lib/l10n/`, `dashboard.dart:119` | Either wire up ARB localisation properly or drop the empty files. |
| L6 | `README.md` documents `go_router`, `google_generative_ai`, `telephony` and `SharedPreferences` as dependencies and claims Gemini 1.5/2.0-flash — none of which match `pubspec.yaml` or the code (models used are `gemini-flash-latest` / `gemini-3.8-flash`). | `README.md` | Update to match reality. |
| L7 | `environment: sdk: ^3.10.3` while the lock resolved `>=3.12.0`, and the Flutter SDK version is not pinned anywhere. §"project settings" asks for it pinned. | `pubspec.yaml:8` | Pin both, and record the Flutter version in the settings table. |
| L8 | `android/app/google-services.json` still carries a stale `com.example.app` client entry alongside `com.fynx.app`, and `firestore.indexes.json` is empty despite several `orderBy` + `where` queries. | `android/app/google-services.json`, `firestore.indexes.json` | Regenerate the config; declare the composite indexes you need before they fail in production. |
| L9 | 61 `debugPrint` calls, many unguarded by `kDebugMode`, several logging parsed SMS bodies and raw AI responses (`SmsParsingService: Received response from $modelName: $text`). §4 says remove debug logs in release and never log personal data. | `sms_parsing_service.dart:81`, `gemini_receipt_processor.dart:68`, `voice_extraction_service.dart`, + 20 more files | Route through a logger that is a no-op in release and never logs message bodies. |
| L10 | `USE_BIOMETRIC` (Android) and `NSFaceIDUsageDescription` (iOS) are declared and the manifest comments describe an "App Lock" feature, but no biometric package or code exists. §13 says ask only for permissions the app actually uses. | `android/app/src/main/AndroidManifest.xml:21`, `ios/Runner/Info.plist:52` | Remove the permission and the usage string, or build the feature. |

### What is already in good shape

Worth recording, so these do not get "fixed" backwards: the auth repository's enumeration-safe error mapping and verified-email gate (with tests that assert both); the Gemini key living server-side behind an auth-gated, rate-limited proxy; `extract-transaction`'s layered validation that fails closed; Firestore rules that lock `onyxPoints`/`subscriptionTier` against client writes and correctly avoid the `{document=**}` zero-segment overlap; payment entitlement granted only by a signature-verified webhook; secrets genuinely absent from git history; `flutter_secure_storage` for the one PII value kept on device; `AppConstants.networkTimeout` applied to auth and transaction calls; and a clean `flutter analyze` / green test suite.

---

## 6. Top 10 problems, in order

1. **C1 — No pagination anywhere.** Every list loads its whole collection; the transaction list feeds six other screens. This is the single change with the largest effect on speed, battery, mobile data and Firestore bill, and it gets harder the longer it waits.
2. **C2 — AI chat mutates financial data with unvalidated arguments and no confirmation.** A model (or text injected into its context through an SMS or receipt) can delete transactions and rewrite the user's monthly income. Highest-severity correctness-and-trust issue in the app.
3. **C5 — Transaction and budget writes are not atomic.** Budget totals drift permanently on any partial failure, and nothing recomputes them. In a finance app, wrong numbers are the worst failure mode.
4. **C3 — No global error handling or crash reporting.** You are shipping v1.0.1 with no way to learn that anything broke, and users get a blank screen when it does.
5. **H2 — Raw exception strings reach users and there is no failure-type layer.** Breaks two never-ignore rules, makes every error message a leak risk, and is the prerequisite for fixing error handling anywhere else.
6. **C4 — Release build is unshrunk, unobfuscated and debug-signed.** Blocks a proper Play Store release and ships readable Dart symbols.
7. **H4 + H5 — The receipt pipeline is both unvalidated and janky.** Raw AI `Map` straight into state with an unchecked cast and no amount clamp, plus multi-megabyte base64 encoding on the UI isolate.
8. **H8 — No UI or integration test coverage.** 54 green tests cover almost none of the 73 page files or 11 of the 14 blocs, so every fix above lands without a safety net.
9. **H1 + H9 — Two server-side trust gaps.** `log-voice-transaction` accepts a caller-supplied `firebase_uid`, and challenge-completion flags are client-writable so reward points are self-grantable.
10. **H3 — Profile name edits silently do nothing** (`displayName` written, `fullName` read). A small bug, but it is user-visible on a core screen and signals the broader field-naming drift in the `users` document.
