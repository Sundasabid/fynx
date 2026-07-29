# Penny — Pre-Launch Auth & Security Audit

**Date:** 2026-07-13
**Scope:** `lib/` (Flutter app), `android/`, Firebase Auth + Firestore usage, working tree as of the current uncommitted changes on `main` (commit `959fa75` + pending edits).
**Method:** Static review of the actual source (no live Firebase console access — anything about deployed Firestore/Storage rules is flagged as *unverified* below, not assumed safe). 7 automated tests were added and run against the real repository code; results are cited inline.

> ⚠️ The working tree currently has **large uncommitted deletions** (`encryption_service.dart`, `secure_storage.dart`, `validators.dart`, `verify_biometric.dart`, old SMS-reading services, several widgets). This audit reflects the **current working-tree state**, not the last commit. Several of the "missing" controls below turned out to have been empty 0-byte stub files even before deletion — see the Appendix note.

---

## Remediation Update (2026-07-13, same day)

All code-level fixes that could be made directly in this repo were applied and verified (`flutter analyze` clean, `flutter test` — **15/15 passing**, up from 5/7 in the original audit). Items requiring your Firebase/Play Console access, a backend deployment, or a product decision (bundle ID, biometric UX) were **not** applied automatically — see the "Needs your action" column below.

| # | Fixed in this session? | Notes |
|---|---|---|
| 1 (rules) | ⚠️ Not deployable by me | Added `firestore.rules` + `firebase.json` + `firestore.indexes.json` + `.firebaserc` to the repo. **You must run `firebase deploy --only firestore:rules` yourself** (requires your Firebase login) and check the current console rules before launch. |
| 2 (login enumeration) | ✅ Fixed | `_mapFirebaseError` no longer distinguishes `user-not-found`. |
| 3 (reset enumeration) | ✅ Fixed | `sendPasswordResetEmail` now swallows `user-not-found`/`invalid-email` instead of surfacing them. |
| 4 (Gemini key bundled) | ⚠️ Not fixed | Requires a backend/Cloud Function decision — see §5.2. Not something I can safely do without knowing your backend hosting plan. |
| 5 (unverified account squatting) | ⚠️ Not fixed | Requires a scheduled Cloud Function (needs deployment access) — code sample given in §1.2. |
| 6 (signup password oracle) | ✅ Fixed | Removed `_tryResumeInterruptedSignup`; `email-already-in-use` is now a normal error with no side-channel sign-in attempt. |
| 7 (leaked key in git history) | ⚠️ Not fixed | Rewriting git history is destructive and affects anyone else with a clone — **did not do this without your explicit go-ahead**. Recommend rotating the key in Firebase Console regardless (cheap, effective immediately). |
| 8 (share-intent bypasses auth) | ✅ Fixed | Added a `FirebaseAuth.instance.currentUser == null` guard in `main.dart`'s share handler and in `parseWithAI`. |
| 9 (applicationId) | ⚠️ Not fixed | Needs your choice of real bundle ID, then `flutterfire configure` with your Firebase login — didn't want to guess your branding or break your local Firebase registration. |
| 10 (logout nav stack) | ✅ Fixed | `profile_page.dart` now uses the same `pushAndRemoveUntil` pattern as `settings_page.dart`. |
| 11 (multi-device logout) | ⚠️ Not fixed | Needs a Cloud Function (deployment access) — sample given in §3.4. |
| 12 (biometric/PIN lock) | ⚠️ Not fixed | This is a new feature (dependency + UI + settings toggle), not a bug fix — flagging for your go-ahead rather than half-building it silently. |
| 13 (weak password policy) | ✅ Fixed | Recreated `lib/core/utils/validators.dart`; signup now requires 8+ chars with upper/lower/number. |
| 14 (web persistence) | ✅ Fixed | Explicit `Persistence.LOCAL` set for web in `main.dart` (documents the choice; a "remember me" toggle is a further optional enhancement). |
| 15 (onyxPoints client-writable) | ⚠️ Not fixed | Needs a Cloud Function + rule change to lock the field down — flagged, not applied, since it changes how rewards are earned. |
| 16 (password in widget memory) | ⚠️ Not fixed | Low severity, deferred. |
| 17 (no email format validation) | ✅ Fixed | `Validators.isValidEmail` wired into signup, login, and forgot-password pages. |
| 18 (unvalidated AI output) | ✅ Fixed | `parseWithAI` now clamps `category` to the offered list and rejects non-positive/implausible `amount`. |
| 19 (dead files) | ✅ Fixed | Deleted the empty `register_page.dart`. |

---

## Summary Table

| # | Issue | Severity | File(s) | Status |
|---|-------|----------|---------|--------|
| 1 | Firestore/Storage security rules not found anywhere in repo — cannot verify server-side authorization | **Critical (unverified)** | `firestore.rules` (added, not yet deployed) | ⚠️ You must deploy + verify in Firebase Console |
| 2 | Login leaks account existence via different error messages (`user-not-found` vs `wrong-password`) | **High** | `lib/data/repositories/auth_repository_impl.dart:21-38` | ✅ Fixed — passing test |
| 3 | Password-reset flow leaks account existence ("No user found with this email.") | **High** | `lib/data/repositories/auth_repository_impl.dart:257-270` | ✅ Fixed — passing test |
| 4 | Gemini API key shipped inside the app bundle (extractable from APK/IPA) | **High** | `pubspec.yaml:59`, `lib/main.dart:245,271` | ⚠️ Needs backend — not fixed |
| 5 | Unverified accounts can permanently squat a victim's email (no expiry/cleanup) | **High** | `lib/data/repositories/auth_repository_impl.dart:78-96` | ⚠️ Needs Cloud Function — not fixed |
| 6 | Signup flow performs a real sign-in attempt with attacker-supplied password against existing accounts | **Medium-High** | `lib/data/repositories/auth_repository_impl.dart` (removed) | ✅ Fixed — oracle removed |
| 7 | `google-services(1).json` (Android API key) committed to git history | **Medium-High** | `android/.kotlin/google-services(1).json` (commit `935b470`) | ⚠️ Needs your decision on history rewrite + key rotation |
| 8 | Share-intent deep link reaches an app screen (and fires a paid AI call) without checking auth state | **Medium-High** | `lib/main.dart:150-183`, `lib/data/repositories/forwarded_sms_repository_impl.dart:19-46` | ✅ Fixed — auth guard added |
| 9 | `applicationId` still the Flutter template default `com.example.app` | **Medium** | `android/app/build.gradle.kts:50` | ⚠️ Needs your bundle ID decision |
| 10 | Logout doesn't clear the navigation stack on the Profile-page path (inconsistent with Settings-page path) | **Medium** | `lib/presentation/pages/profile/profile_page.dart` | ✅ Fixed — passing test |
| 11 | No custom multi-device "log out everywhere" / token revocation | **Medium** | *(missing feature)* | ⚠️ Needs Cloud Function — not fixed |
| 12 | No app lock (biometric/PIN) despite handling financial data | **Medium** | *(missing feature)* | ⚠️ New feature — needs your go-ahead |
| 13 | Password policy is length-only (≥6 chars), no complexity requirement | **Medium** | `lib/core/utils/validators.dart` (new), `signup_page.dart:194-217` | ✅ Fixed |
| 14 | No explicit `FirebaseAuth` persistence policy (web builds default to indefinite `LOCAL` session) | **Medium** | `lib/main.dart:134-141` | ✅ Fixed (explicit LOCAL; SESSION/toggle optional) |
| 15 | `onyxPoints` reward balance incremented directly by the client with no server-side validation | **Medium** | `lib/data/repositories/auth_repository_impl.dart` | ⚠️ Needs Cloud Function — not fixed |
| 16 | Passwords held in plaintext widget fields/constructors longer than needed | **Low** | `lib/presentation/pages/auth/signup_page.dart` | ⚠️ Deferred (low severity) |
| 17 | No client-side email format validation (relies on Firebase server error) | **Low** | `signup_page.dart`, `login_page.dart`, `forgot_password_page.dart` | ✅ Fixed |
| 18 | SMS text is interpolated directly into the Gemini prompt; parsed output (amount/category) isn't validated before use | **Low-Medium** | `lib/data/repositories/forwarded_sms_repository_impl.dart:19-46` | ✅ Fixed |
| 19 | Dead/empty files (`register_page.dart`, and previously `validators.dart`, `secure_storage.dart`, `encryption_service.dart`, `verify_biometric.dart`) | **Low / Info** | see Appendix | ✅ `register_page.dart` deleted |
| ✅ | No plaintext password/token ever written to Firestore | Verified safe | `auth_repository_impl.dart` | ✅ Passing test |
| ✅ | `signOut()` correctly calls Firebase, propagates to `unauthenticated` state | Verified safe | `auth_repository_impl.dart` | ✅ Passing test |
| ✅ | No `READ_SMS`/`RECEIVE_SMS` permission — SMS feature uses OS Share sheet only | Verified safe | `android/app/src/main/AndroidManifest.xml` | ✅ Confirmed |
| ✅ | All Firestore data is scoped under `/users/{uid}/...`, uid always sourced from `FirebaseAuth.currentUser`, never client-input | Verified safe (client-side) | all `firestore_*_repository.dart` | ✅ Confirmed — but still needs rules deployed (see #1) |
| ✅ | Email verification is implemented and enforced before login | Verified working | `auth_repository_impl.dart` | ✅ Confirmed |

**Note:** the line numbers cited in §1–§5 below (the original detailed findings) reflect the *pre-fix* code and are kept as-is for historical/before-after reference; the Remediation Update table above reflects current state.

---

## 1. Signup Flow

**1.1 — Weak password policy (Medium)**
`lib/presentation/pages/auth/signup_page.dart:206-211` only checks `password.length < 6` — no uppercase/lowercase/number/symbol requirement. This is Firebase's bare server-side minimum, so the client adds nothing on top of it. `lib/core/utils/validators.dart` existed as an empty (0-byte) stub and has now been deleted — there was never a real shared validator.

*Fix* — recreate `lib/core/utils/validators.dart`:
```dart
class Validators {
  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9.!#$%&*+/=?^_`{|}~-]+@[a-zA-Z0-9]'
    r'(?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?'
    r'(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$',
  );

  static bool isValidEmail(String email) => _emailRegex.hasMatch(email.trim());

  /// Returns null when [password] meets the bar, else a user-facing reason.
  static String? passwordStrengthError(String password) {
    if (password.length < 8) return 'Password must be at least 8 characters.';
    if (!password.contains(RegExp(r'[A-Z]'))) return 'Add an uppercase letter.';
    if (!password.contains(RegExp(r'[a-z]'))) return 'Add a lowercase letter.';
    if (!password.contains(RegExp(r'[0-9]'))) return 'Add a number.';
    return null;
  }
}
```
Then in `signup_page.dart:194-211`, replace the inline `password.length < 6` check with `Validators.passwordStrengthError(password)` and add `if (!Validators.isValidEmail(email)) { ...show error...; return; }` before the existing empty-field check.

**1.2 — Unverified accounts can permanently squat a victim's email (High)**
`signUp()` (`auth_repository_impl.dart:76-162`) creates the Firebase Auth account and Firestore profile *before* the user proves they own the email. If verification is never completed, the account is never expired or cleaned up anywhere in the codebase. Since Firebase Auth enforces unique emails, this lets an attacker permanently block the real owner of `victim@example.com` from ever signing up — a live pre-launch blocker for a finance app.

*Fix* — add a scheduled Cloud Function that deletes Auth users where `emailVerified == false` and `metadata.creationTime` is older than, say, 24–48h:
```js
exports.pruneUnverifiedAccounts = functions.pubsub.schedule('every 24 hours').onRun(async () => {
  const cutoff = Date.now() - 48 * 60 * 60 * 1000;
  let nextPageToken;
  do {
    const { users, pageToken } = await admin.auth().listUsers(1000, nextPageToken);
    const stale = users.filter(u => !u.emailVerified && new Date(u.metadata.creationTime).getTime() < cutoff);
    await Promise.all(stale.map(u => admin.auth().deleteUser(u.uid)));
    nextPageToken = pageToken;
  } while (nextPageToken);
});
```

**1.3 — Signup form doubles as a password-guessing oracle against existing accounts (Medium-High)**
`_tryResumeInterruptedSignup()` (`auth_repository_impl.dart:170-197`), invoked whenever `signUp` hits `email-already-in-use` (line 90-99), calls `_auth.signInWithEmailAndPassword` with the **attacker-supplied password** against the **real existing account**. Functionally this exists to resume a signup interrupted between Auth-account-creation and Firestore-profile-write — a reasonable UX idea — but its side effect is that the "Create Account" button silently performs a genuine login attempt against any target email the attacker chooses, using whatever password they submit. This:
- Lets an attacker probe passwords for existing accounts through a form that likely isn't covered by the same monitoring/rate-limiting as the actual login screen.
- Can trigger Firebase's temporary account lockout (`too-many-requests`) on the *victim's* account purely via repeated signups (a lockout DoS vector).

*Fix* — don't blindly retry sign-in for every `email-already-in-use`. Add a marker so this path only fires for accounts your own signup created (e.g., check `createdAt` is recent and `requiresEmailVerification == true` via a Firestore read *before* attempting sign-in, or better, use a dedicated Cloud Function endpoint for "resume my own interrupted signup" instead of overloading `signInWithEmailAndPassword`), and add the same rate limiting/App Check to the signup endpoint as the login endpoint.

**1.4 — No client-side email format validation (Low)**
`signup_page.dart:190-199` and `login_page.dart:203-214` only check `.isEmpty`; malformed input is only caught by Firebase's `invalid-email` server error. Low impact (server does validate), but poor UX and inconsistent with the audit ask. Fixed by the `Validators.isValidEmail` addition above.

**1.5 — Passwords held in plaintext across widget boundaries longer than necessary (Low)**
`signup_page.dart:172-176` passes the raw password into `VerifyEmailScreen(password: ...)` (`signup_page.dart:433-436`), which keeps it in a `StatelessWidget` field and reuses it later for "I've Verified" (`:496-501`) and "Resend Email" (`:526-528`). Functionally necessary given the current design (Firebase requires re-authentication to check verified status), but consider re-deriving it via a short-lived credential/session instead of carrying the raw string through the navigation stack, and ensure `_passwordController` is disposed immediately after use (it already is in `dispose()`, but the *copy* passed into `VerifyEmailScreen` is not zeroed).

**1.6 — No sensitive data leaked into Firestore (verified safe)**
Confirmed by test: the profile document written in `signUp()` (`auth_repository_impl.dart:113-121`) only ever contains `email`, `fullName`, `createdAt`, `monthlyIncome`, `currency`, `onyxPoints`, `requiresEmailVerification` — never a password or token.

**1.7 — Email verification: implemented correctly.** `sendEmailVerification()` is called on signup (`:134-144`), the account is deleted if the email couldn't be sent (`:139-144`, preventing orphaned unverifiable accounts), and `signIn()` (`:199-245`) blocks unverified users and forces sign-out (`:232-236`). Good implementation.

**1.8 — Rate limiting on signup: none custom.** Relies entirely on Firebase's built-in abuse protection. Recommend enabling **Firebase App Check** (with Play Integrity / DeviceCheck) on both signup and login before launch — this is the standard mitigation and costs no extra backend code.

**1.9 — Dead file:** `lib/presentation/pages/auth/register_page.dart` is a 1-line empty file, unused and unreferenced. Delete it.

---

## 2. Login Flow

**2.1 — Email enumeration via login error messages (High — reproduced by failing test)**
`_mapFirebaseError()` (`auth_repository_impl.dart:21-39`):
```dart
case 'user-not-found':
  return 'No user found with this email.';
case 'wrong-password':
case 'invalid-credential':
  return 'Incorrect email or password.';
```
This actively defeats Firebase's own "Email Enumeration Protection" setting (if enabled) by branching on `user-not-found` separately. An attacker can distinguish "this email isn't registered" from "this email exists, wrong password" — enabling targeted phishing and credential-stuffing lists.

*Fix:*
```dart
String _mapFirebaseError(firebase_auth.FirebaseAuthException e) {
  switch (e.code) {
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Incorrect email or password.';
    case 'email-already-in-use':
      return 'An account already exists for this email.'; // see §1.2/§1.3 re: signup-specific handling
    case 'invalid-email':
      return 'The email address is badly formatted.';
    case 'weak-password':
      return 'The password is too weak.';
    case 'too-many-requests':
      return 'Too many login attempts. Please try again later.';
    default:
      return e.message ?? 'An unknown error occurred.';
  }
}
```
Verify: `flutter test test/data/repositories/auth_repository_impl_test.dart` — the "wrong-password and user-not-found currently return DIFFERENT messages" test should go from failing to passing.

**2.2 — Password-reset flow leaks account existence (High — reproduced by failing test)**
`sendPasswordResetEmail()` (`auth_repository_impl.dart:257-265`) reuses `_mapFirebaseError`, so a `user-not-found` throw surfaces "No user found with this email." directly in the UI (`forgot_password_page.dart:41-47`). This is the single most common enumeration vector in real-world apps.

*Fix* — always show the same message regardless of outcome, and don't even distinguish success from failure at this call site:
```dart
Future<void> sendPasswordResetEmail(String email) async {
  try {
    await _auth.sendPasswordResetEmail(email: email.trim());
  } on firebase_auth.FirebaseAuthException catch (e) {
    if (e.code == 'user-not-found' || e.code == 'invalid-email') {
      return; // swallow — UI shows the same "check your inbox" message either way
    }
    throw Exception("Failed to send reset email.");
  } catch (e) {
    throw Exception("Failed to send reset email.");
  }
}
```
And in `AuthBloc._onForgotPasswordRequested` (`auth_bloc.dart:101-112`), always emit `AuthState.passwordResetSuccess` for this flow (don't emit `AuthState.error` for `user-not-found`/`invalid-email`).

**2.3 — No custom account lockout (Medium, acceptable baseline)**
No app-level brute-force counter exists; the app relies solely on Firebase's built-in `too-many-requests` throttling (`auth_repository_impl.dart:34-35`). This is a reasonable baseline for Firebase Auth but should be paired with App Check (see §1.8) before launch.

**2.4 — Login persistence / session-hijack risk on web (Medium)**
No `setPersistence()` call exists anywhere in `lib/` (verified by repo-wide grep). Firebase Auth's default web persistence is `Persistence.LOCAL` — sessions survive browser close indefinitely until explicit logout. Since this app also ships a web target (`firebase_options.dart` has a `web` config block, `web/` directory exists), a user on a shared/public computer who forgets to log out stays signed in indefinitely.

*Fix* — in `main.dart`, before/after Firebase init for web:
```dart
if (kIsWeb) {
  await FirebaseAuth.instance.setPersistence(Persistence.LOCAL); // or SESSION, or wire to a "Remember me" checkbox
}
```
On mobile, Firebase Auth's native persistence (Keychain/Keystore-backed) is the standard, acceptable behavior — no change needed there.

**2.5 — Token refresh: verified working, no crash risk.** ID token refresh is handled transparently by the Firebase Auth SDK. The one place the app manually touches this — `firebaseUser.reload()` in `signIn()` (`auth_repository_impl.dart:213`) — is wrapped by the outer try/catch (`:237-244`), so a reload failure surfaces as a normal error message rather than crashing.

**2.6 — Biometric/PIN lock: not implemented (Medium, recommendation)**
`local_auth` is not a pubspec dependency, and `lib/domain/usecases/auth/verify_biometric.dart` was an empty (0-byte) stub, now deleted, with no UI toggle referencing biometrics or a PIN anywhere in `lib/presentation`. There is currently no bypass risk simply because there is no lock to bypass — but for a finance app holding transaction/balance data, an app-resume biometric/PIN gate is a standard, expected control.

*Fix* — add `local_auth: ^2.3.0`, gate `AppShell` behind a `LocalAuthentication().authenticate(...)` check on cold start and on `AppLifecycleState.resumed` after backgrounding, with a settings toggle to enable/disable it (default **on** for a finance app).

---

## 3. Logout Flow

**3.1 — `signOut()` correctly calls Firebase (verified).** `auth_repository_impl.dart:247-254` calls `_auth.signOut()`; confirmed end-to-end via `test/presentation/bloc/auth/auth_bloc_logout_test.dart` (authenticated → unauthenticated transition passes).

**3.2 — Local storage: nothing sensitive left behind (verified safe).** The only local persistence outside Firebase itself is `SettingsService` (`lib/core/services/settings_service.dart`): a Hive box for `theme_mode`/`currency`/`has_seen_onboarding` (non-sensitive prefs) and `flutter_secure_storage` for `last_email` only (`:46-54`) — deliberately kept after logout to prefill the login form, and it's PII-only, never a password or token. A repo-wide grep found no other `Hive.*`/`SharedPreferences` usage, so there's no stray cached transaction/balance data left on-device for a next user to see.

**3.3 — Inconsistent navigation-stack clearing on logout (Medium — reproduced by test)**
- `settings_page.dart:430-435` does it right:
  ```dart
  context.read<AuthBloc>().add(AuthLogoutRequested());
  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (route) => false,
  );
  ```
- `profile_page.dart:187-191` does not:
  ```dart
  Navigator.pop(dialogContext);
  context.read<AuthBloc>().add(AuthLogoutRequested());
  ```
  It relies purely on the root `BlocBuilder<AuthBloc, AuthState>` in `main.dart:407-434` swapping `home` to `LoginScreen`. That swap only changes what the **base** route renders — any route the user had already pushed on top of it (e.g. from `EditProfilePage`, `CategoryManagementPage`, any pushed sub-screen) is untouched and remains reachable by pressing back, because it sits above the base route in the same `Navigator`.

*Fix* — make `profile_page.dart` use the same pattern as `settings_page.dart`:
```dart
onPressed: () {
  Navigator.pop(dialogContext);
  context.read<AuthBloc>().add(AuthLogoutRequested());
  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (route) => false,
  );
},
```
Better yet, centralize this: add a single `BlocListener<AuthBloc, AuthState>` near the root (in `AppView`, `main.dart`) that calls `pushAndRemoveUntil` whenever `state.status == AuthStatus.unauthenticated`, so no individual page has to remember to do it and this class of bug can't reappear at a third call site later.

Verified via `test/presentation/pages/settings/logout_navigation_test.dart`: the Settings-page pattern clears the stack (`canPop()` becomes `false`); the Profile-page pattern leaves the previously pushed screen fully present and visible.

**3.4 — No multi-device logout / session invalidation (Medium)**
Nothing in the codebase revokes refresh tokens or offers "log out everywhere." Firebase ID tokens are short-lived (~1h) but refresh tokens remain valid indefinitely unless explicitly revoked via the Admin SDK. For a finance app, this matters most right after a password reset or a suspected compromise.

*Fix* — add a Cloud Function callable from a "Log out of all devices" settings action:
```js
exports.revokeSessions = functions.https.onCall(async (data, context) => {
  if (!context.auth) throw new functions.https.HttpsError('unauthenticated', 'Sign in required.');
  await admin.auth().revokeRefreshTokens(context.auth.uid);
});
```
and also call `admin.auth().revokeRefreshTokens(uid)` automatically whenever `updateEmail`/password-reset completes.

---

## 4. Firebase Security Rules

**4.1 — No `firestore.rules` / `storage.rules` / `firebase.json` anywhere in the repository (Critical — unverified, must check the console)**
```
find . -iname "*.rules" -o -iname "firestore.rules" -o -iname "firebase.json" -o -iname "storage.rules"
→ (no results, excluding build/.dart_tool/.git)
```
This means the actual, enforced security rules exist **only in the Firebase Console** (if they've been customized at all) — they are not version-controlled, not code-reviewed, and not deployable via CI. There is no way to verify from this repo whether the project is still on Firestore's default 30-day "test mode" (`allow read, write: if request.time < <date>;`, effectively `allow read, write: if true` until it expires) or has been locked down. **This must be checked directly in the Firebase Console before launch** — if it's still in test mode, every user's transactions, balances, and receipts are readable/writable by anyone with the project's public config (which, per §4.4, is already in this repo).

*Fix* — every data-access path found in the codebase follows the pattern `/users/{uid}/<subcollection>/{docId}` (transactions, budgets, vaults, subscriptions, categories, receipts, forwarded_sms, planned_purchases, challenges — confirmed across all `firestore_*_repository.dart` files and `receipt_repository_impl.dart`/`forwarded_sms_repository_impl.dart`). Add this file to the repo and deploy it:

`firestore.rules`:
```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    match /users/{userId}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    // Deny everything else by default.
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```
Add `firebase.json` pointing at it and deploy with `firebase deploy --only firestore:rules` so rules are versioned and reviewable going forward, and add a CI step that runs `firebase deploy --only firestore:rules --dry-run` (or the Firestore Rules emulator test suite) on every PR touching data access.

**4.2 — Client-side path scoping is correct but is not itself a security boundary (Info, confirmed safe pattern)**
Every repository sources the uid from `FirebaseAuth.instance.currentUser?.uid` (e.g. `firestore_transaction_repository.dart:15`, `receipt_repository_impl.dart:20`, `forwarded_sms_repository_impl.dart:17`) — never from user input — so once the rules above are deployed, the client and rules agree and the boundary is real. Until rules are deployed, this client-side scoping provides **zero actual protection**: anyone can call the Firestore SDK/REST API directly with an arbitrary `uid` and bypass the app UI entirely.

**4.3 — Client-controlled reward-points increment (Medium)**
`updateOnyxPoints()` (`auth_repository_impl.dart:306-314`) lets the signed-in client increment their own `onyxPoints` by any amount, any number of times, with no server-side check of what action supposedly earned them:
```dart
await _firestore.collection('users').doc(user.uid).update({
  'onyxPoints': FieldValue.increment(amount),
});
```
Even scoped correctly by rules (§4.1), a user can still call this endpoint directly with a large `amount` to inflate their own balance, since rules based purely on ownership (`auth.uid == userId`) don't validate business logic. If `onyxPoints` is ever redeemable for anything of value, move the increment logic into a Cloud Function that validates the triggering action server-side, and make the rule for this field `allow write: if false;` for direct client writes (Cloud Functions use the Admin SDK, which bypasses rules).

**4.4 — API keys / Firebase config in the repo**
- `lib/firebase_options.dart` (tracked since the initial commit) contains the Web API key `AIzaSyAgdaUPXP90n7Rg4lpuXSkEaTUauNbDHa8` and project id `penny-46390`. Per Firebase's own guidance this is not a traditional secret (it identifies the project; real protection comes from rules + App Check), so this alone is **Info**, not a vulnerability — but it does mean rules (§4.1) and API key restrictions in Google Cloud Console (HTTP referrer / Android package+SHA1 restrictions) are the *only* things standing between this key and your database, which is exactly why §4.1 is Critical.
- `android/.kotlin/google-services(1).json` **was committed in the Initial commit** (`935b470`) and contains the Android API key `AIzaSyARdWz3vkjkNS5m5-xJ9gFYwAFxF8D2R60`, project number `793031153215`, and `mobilesdk_app_id`. `.kotlin/` is a Kotlin compiler build-cache directory that should never be tracked — this looks like an accidental duplicate of `google-services.json` swept in by an IDE. It's staged for deletion in the current working tree (good), and `/android/.kotlin/` has been added to `.gitignore` (good) — but the key **remains permanently readable in git history** unless the history is rewritten.

*Fix:*
1. Commit the pending `.gitignore` changes (already staged/edited in the working tree).
2. Rotate the exposed Android API key in the Firebase/Google Cloud console as defense-in-depth (cheap, and removes any risk from the history exposure regardless of whether history is rewritten).
3. If this repo will ever be made public or shared outside the current collaborators, purge the file from history: `git filter-repo --path "android/.kotlin/google-services(1).json" --invert-paths` (coordinate with anyone else who has a clone, since this rewrites history).

**4.5 — `applicationId` is still the Flutter template default (Medium)**
`android/app/build.gradle.kts:50`: `applicationId = "com.example.app"`. This blocks Play Store publishing outright (the Play Store rejects `com.example.*`) and weakens Android API key restrictions in Google Cloud Console, since those restrictions are scoped by package name + SHA-1 and `com.example.app` is the default used by countless tutorial/demo apps — restricting a key to that package name restricts it to nothing meaningful.

*Fix:* choose a real applicationId (e.g. `com.yourcompany.penny`), update it in `build.gradle.kts`, regenerate `google-services.json`/`GoogleService-Info.plist` for the new package/bundle ID via the Firebase console or FlutterFire CLI, and re-run `flutterfire configure`.

---

## 5. General Security

**5.1 — Deep link / share-intent bypasses the auth gate (Medium-High)**
`main.dart:150-178` (`_initShareIntentListener`) pushes `AddSmsTransactionPage` directly onto `navigatorKey.currentState` for any shared text, cold-start or warm, with **no check of `AuthBloc`/`FirebaseAuth.currentUser` state first**:
```dart
navigatorKey.currentState?.push(
  MaterialPageRoute(builder: (_) => AddSmsTransactionPage(prefillText: sharedText)),
);
```
Combined with `ForwardedSmsRepositoryImpl.parseWithAI()` (`forwarded_sms_repository_impl.dart:19-25`), which has **no auth guard** (unlike `saveForwardedSms` right below it at `:28-29`, which does check `if (_userId == "anonymous") return;`), an unauthenticated user — or anyone who has the app installed but isn't logged in — can share arbitrary text into the app and trigger a real, billed Gemini API call before ever signing in. The resulting Firestore write is silently dropped, but the API cost/quota is already spent.

*Fix* — check auth state before navigating, and add the same guard to `parseWithAI`:
```dart
// main.dart
void handleShared(List<SharedMediaFile> files) {
  if (FirebaseAuth.instance.currentUser == null) return; // require sign-in first
  ...
}
```
```dart
// forwarded_sms_repository_impl.dart
@override
Future<Map<String, dynamic>?> parseWithAI(String rawText, List<String> availableCategories) {
  if (_userId == "anonymous") throw Exception("Sign in required.");
  return _parser.parseFinancialSms(rawText, availableCategories);
}
```

**5.2 — Gemini API key is bundled inside the app (High)**
`pubspec.yaml:59` lists `.env` as a Flutter **asset**, and `main.dart:245,271,288` read `dotenv.env['GEMINI_API_KEY']` from it to construct `GeminiReceiptProcessor`, `ForwardedSmsRepositoryImpl`, and `ChatRepositoryImpl`. Flutter assets are packaged essentially unencrypted inside the APK/IPA (`unzip app.apk` reveals `assets/.env` in plaintext, no root/jailbreak needed) — so this key ships to every device that installs the app and can be trivially extracted, enabling quota exhaustion or billing abuse against the developer's Gemini account.

*Fix* — do not ship this key client-side at all. Add a small backend/Cloud Function (`callGemini`) that holds the key server-side, requires `context.auth`, applies a per-user rate limit, and proxies the request; call that from the app instead of `GenerativeModel` directly. If a backend isn't feasible before launch, at minimum restrict the key in Google Cloud Console to your app's bundle ID/package name + set a hard daily quota, treating the key as compromised-by-design.

**5.3 — Password reset link expiry/reuse: fine as-is (Info)**
No custom deep-link handling intercepts Firebase's password-reset `oobCode` — the app calls `sendPasswordResetEmail` with no `actionCodeSettings` (`auth_repository_impl.dart:257-265`), so Firebase's own hosted reset page handles the link, including its built-in expiry (~1h) and single-use invalidation. Nothing in this app weakens that. Optional UX improvement: set `actionCodeSettings` to deep-link back into the app; not a security requirement.

**5.4 — Encryption at rest for financial data (Medium, recommendation)**
Firestore encrypts all data at rest server-side by default, so there's a safe baseline regardless. However, `lib/data/services/encryption_service.dart` existed as an empty (0-byte) stub — suggesting field-level encryption for sensitive numeric fields (balances, income) was planned but never built, and it's being deleted rather than implemented. For a finance app, consider whether any fields warrant application-level encryption as defense-in-depth beyond Google-managed encryption, particularly if compliance requirements (PCI-DSS-adjacent, local financial data-protection law) apply in your target market.

**5.5 — Input sanitization / injection (Info, no material finding)**
All Firestore access goes through the structured query builder (`.collection().doc().where()...`), which isn't susceptible to string-concatenation injection the way raw SQL/NoSQL query strings are. No custom backend endpoint that builds queries from raw strings was found.

One related, lower-severity item: `sms_parsing_service.dart:30-57` interpolates raw SMS/shared text directly into the Gemini prompt (`"$smsBody"`) and trusts the model's JSON response for `amount`/`category`/`isIncome` without validating that `category` is actually one of `availableCategories` or that `amount` is a sane positive number, before the value flows into `add_sms_transaction_page.dart`. Confirm that page requires explicit user review/edit before saving (if so, impact is low); if any path can auto-save without user confirmation, add validation:
```dart
if (!availableCategories.contains(data['category'])) {
  data['category'] = 'Uncategorized';
}
final amount = (data['amount'] as num?)?.toDouble();
if (amount == null || amount <= 0 || amount > 10_000_000) {
  throw SmsParsingException('Implausible amount parsed: ${data['amount']}');
}
```

**5.6 — SMS parsing feature: no direct SMS permission (verified safe)**
`android/app/src/main/AndroidManifest.xml` declares no `READ_SMS`/`RECEIVE_SMS` permission. The feature is implemented via the OS "Share" sheet (`<intent-filter>` for `android.intent.action.SEND` / `text/plain`, `AndroidManifest.xml:40-44`) plus the `receive_sharing_intent` package and a manual "paste a message" screen (`lib/presentation/pages/sms/add_sms_transaction_page.dart`) — the user explicitly shares one message at a time; the app never has blanket SMS-inbox access. This is the right design for a finance app. Two files that likely implemented direct SMS-inbox reading previously (`lib/core/utils/sms_background_handler.dart`, `lib/data/services/sms_sync_service.dart`) are deleted in the current working tree — confirm this was an intentional privacy-motivated pivot (it appears to be, based on the comment left in `main.dart:146-149`) and not an accidental regression before this diff is committed.

---

## Priority Fix List (launch-blocking first)

1. ⚠️ **Verify Firestore/Storage rules in the Firebase Console right now** (§4.1) — `firestore.rules` has been added to the repo, but **you** need to run `firebase deploy --only firestore:rules` (or paste it into the console) and confirm the project isn't still in test mode. This is the one item that, if wrong, is a full data breach, and it's the only launch-blocking item left that I couldn't close myself.
2. ✅ ~~Fix the login and password-reset error-message enumeration~~ (§2.1, §2.2) — **done**.
3. ⚠️ Stop shipping the Gemini API key client-side (§5.2) — the auth guard on `parseWithAI` is **done**; moving the key itself server-side still needs a decision from you on backend hosting.
4. ⚠️ Add the unverified-account cleanup job (§1.2) — needs a deployed Cloud Function; not done.
5. ⚠️ Change `applicationId` off the template default and re-run `flutterfire configure` (§4.5) — needs your bundle-ID decision and Firebase login; not done.
6. ⚠️ Rotate the Android API key exposed in git history (§4.4) — needs your Firebase Console access; not done. The `.gitignore` fix is already in the working tree, just needs committing.
7. ✅ ~~Fix the Profile-page logout to clear the navigation stack~~ (§3.3) — **done**.
8. Before/soon after launch: add App Check (§1.8), a biometric/PIN app-lock (§2.6, new feature — needs your go-ahead), and a "log out of all devices" action (§3.4, needs a Cloud Function). Explicit web persistence (§2.4) is **done**.

---

## Test Suite

`mocktail`, `bloc_test`, and `fake_cloud_firestore` were added as dev dependencies (`pubspec.yaml:51-53`). Five test files now run against the actual repository code:

| File | What it verifies | Result |
|---|---|---|
| `test/data/repositories/auth_repository_impl_test.dart` | Login error messages are identical for `wrong-password` vs `user-not-found`; password-reset succeeds silently instead of saying "No user found"; genuine reset errors still surface; signup's Firestore doc never contains a password/token field | **All pass** |
| `test/presentation/bloc/auth/auth_bloc_logout_test.dart` | `AuthBloc` transitions `authenticated → unauthenticated` when `AuthLogoutRequested` fires | **Passes** |
| `test/presentation/pages/settings/logout_navigation_test.dart` | Both the Settings-page and (now-fixed) Profile-page logout patterns clear the navigator stack | **Both pass** |
| `test/core/utils/validators_test.dart` | Email format validation and the new 8-char/upper/lower/number password policy | **All pass** |
| `test/widget_test.dart` | Placeholder smoke test (pre-existing) | **Passes** |

Run everything with:
```bash
flutter test
```
**15/15 passing** as of this remediation pass (originally 5/7 against the pre-fix code — the 2 that failed were the intentional reproductions of the login/reset enumeration bugs, now fixed). `flutter analyze lib/` also reports no new errors introduced by these changes.

---

## Appendix: Files found to be empty (0-byte) stubs prior to deletion

These were already empty before being removed in the current working tree — they never contained an implementation, which explains several "missing control" findings above:
- `lib/core/utils/validators.dart` (§1.1, §1.4)
- `lib/data/data_sources/local/secure_storage.dart` (superseded by direct `flutter_secure_storage` use in `settings_service.dart`)
- `lib/data/services/encryption_service.dart` (§5.4)
- `lib/domain/usecases/auth/verify_biometric.dart` (§2.6)

`lib/presentation/pages/auth/register_page.dart` is also currently an empty 1-line file, still present and unreferenced — safe to delete.
