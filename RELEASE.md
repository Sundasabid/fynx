# Releasing Fynx (Android)

Everything below is a one-time setup except the last section, which is the
build command you run for each release.

---

## 1. Create the upload keystore

You need this exactly once. **Back it up somewhere you will still have in
five years** — Play Store rejects an app signed with a different upload key,
and there is no way to recover a lost one except a Google support request.

```bash
keytool -genkey -v \
  -keystore ~/fynx-upload-key.jks \
  -storetype PKCS12 \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias fynx-upload
```

`keytool` ships with the JDK. It asks for a store password, a key password
and your name/organisation. Keep the two passwords somewhere safe (a password
manager, not this repo).

Do **not** put the `.jks` file inside the repository. `*.jks` and
`*.keystore` are gitignored, but keeping it outside the working tree
entirely is safer.

---

## 2. Write `android/key.properties`

Create `android/key.properties` (gitignored — never commit it):

```properties
storeFile=/home/you/fynx-upload-key.jks
storePassword=<the store password from step 1>
keyAlias=fynx-upload
keyPassword=<the key password from step 1>
```

| Key | Meaning |
| --- | --- |
| `storeFile` | Path to the `.jks`. Absolute, or relative to the `android/` directory. |
| `storePassword` | Password for the keystore file. |
| `keyAlias` | The `-alias` you passed to `keytool`. |
| `keyPassword` | Password for the key inside the keystore. |

All four are required. If the file is missing, a key is blank, or
`storeFile` points at something that does not exist, **the release build
fails** with a message naming the problem:

```
Cannot build a release artifact: no usable upload key.

  android/key.properties does not exist.
```

This is deliberate (audit C4). There is no fallback to the debug key: a
debug-signed release build looks successful, installs fine, and is then
rejected by Play — or ships to testers under a key you cannot rotate.

Debug builds (`flutter run`, `flutter test`) do not need any of this and
keep working on a fresh checkout with no keystore.

---

## 3. Get a Sentry DSN

Crash reporting is Sentry (`lib/core/error/error_reporting.dart`). Create a
project at <https://sentry.io> → *Flutter*, and copy its DSN. It looks like
`https://<key>@o123456.ingest.sentry.io/456789`.

The DSN is **not** committed and **not** read from `.env` — `.env` ships
inside the APK, so anything in it is public. It is passed on the build
command line instead (step 4).

Leaving it out is safe: the app still installs and still handles errors
locally, it just uploads nothing. Reports are only ever sent from release
builds, and never include the user's email, transaction amounts or SMS text
(see the privacy notes at the top of `error_reporting.dart`).

---

## 4. Build

```bash
flutter build appbundle --release \
  --obfuscate \
  --split-debug-info=build/symbols \
  --dart-define=SENTRY_DSN=https://<key>@o000000.ingest.sentry.io/000000
```

Use `build apk` instead of `build appbundle` for a file you can sideload;
Play Store uploads want the app bundle.

What the flags do:

| Flag | Why |
| --- | --- |
| `--obfuscate` | Renames Dart symbols. The Java/Kotlin side is handled separately by R8 (`isMinifyEnabled`/`isShrinkResources` in `android/app/build.gradle.kts`). |
| `--split-debug-info=build/symbols` | Writes the symbol files that turn an obfuscated stack trace back into readable Dart. **Keep these per release** — without the matching file, a Sentry crash report for that build is unreadable. |
| `--dart-define=SENTRY_DSN=...` | The only place the DSN is supplied. |

### After a build

1. **Archive `build/symbols/`** alongside the release, tagged with the
   version. Upload them to Sentry so it can symbolicate automatically:
   ```bash
   sentry-cli debug-files upload --include-sources build/symbols
   ```
2. **Install and smoke-test the release build on a real device** — not just
   the debug build. R8 strips unused code, and a plugin that reaches its
   classes by reflection can work in debug and crash in release. Walk
   through login, add an expense, scan a receipt, record a voice note and
   log out. If something only breaks in release, add a `-keep` rule to
   `android/app/proguard-rules.pro`.
3. Bump `version:` in `pubspec.yaml` (both the name and the `+build`
   number) before the next upload; Play rejects a repeated build number.

---

## Known gotcha: Gradle heap

`android/gradle.properties` sets `org.gradle.jvmargs=-Xmx8G`. On a machine
with less than ~10 GB of RAM, R8 plus the Gradle daemon will exhaust memory
and the build is killed (exit code 137, usually with no useful message).
Either lower it to fit the machine:

```properties
org.gradle.jvmargs=-Xmx3G -XX:MaxMetaspaceSize=1G
```

or override it for one build without editing the file:

```bash
flutter build appbundle --release -Porg.gradle.jvmargs="-Xmx3G -XX:MaxMetaspaceSize=1G" ...
```

---

## Still outstanding for a real release

These are tracked in `AUDIT_REPORT.md` and are **not** done:

- No `dev`/`staging`/`prod` flavors — one Firebase project serves every
  environment (M11).
- `android/app/google-services.json` still carries a stale
  `com.example.app` client entry (L8).
- Play Store Data Safety and App Store privacy forms must declare the
  Sentry crash reporting added in C3, and the Gemini calls that send
  transaction context to Google (H12).
