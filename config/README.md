# Build configuration

One file per environment, read whole at build time:

```bash
flutter run --dart-define-from-file=config/dev.json
flutter build apk      --release --dart-define-from-file=config/staging.json
flutter build appbundle --release --dart-define-from-file=config/prod.json
```

Each file sets two things, and they must agree:

| Key | What it does |
| --- | --- |
| `FYNX_FLAVOR` | `dev`, `staging` or `prod`. Decides the app's name, the corner ribbon, and the environment a crash is filed under |
| `FYNX_API_BASE_URL` | The API root the app talks to |

A build tagged `prod` against a non-HTTPS URL is refused at startup: it would
put every token and every figure on the wire in clear.

`10.0.2.2` is the host machine as seen from the Android emulator. A real
device on the same network needs the machine's LAN address instead — copy
`dev.json`, change the URL, and keep the copy out of Git.

## These files are committed on purpose

A base URL is not a secret: it is in the APK either way, and anyone who wants
it can read it out in a minute. Keys *are* secrets, and none of them belong
here — they live in `backend/.env`, which is gitignored, and never reach the
app (see `backend/SETUP.md`).

If a file ever needs to hold something private, gitignore that file. The
pattern `config/*.local.json` is already ignored for exactly this.

## Android

The three flavors install side by side:

| Flavor | Application id | Shown as |
| --- | --- | --- |
| dev | `com.fynx.app.dev` | Fynx Dev |
| staging | `com.fynx.app.staging` | Fynx Staging |
| prod | `com.fynx.app` | Fynx |

Pass `--flavor` to match the config file:

```bash
flutter run --flavor dev --dart-define-from-file=config/dev.json
```

## iOS

Not set up yet. Xcode needs three schemes and three build configurations, and
those live in the Xcode project rather than in any file here; see the iOS
section of RELEASE.md for the steps. Until that is done, an iOS build gets
whatever `--dart-define-from-file` gives it and no separate bundle id, so the
three cannot be installed together on one device.
