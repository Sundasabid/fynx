# Putting the Fynx API on the internet

[SETUP.md](SETUP.md) got the database, the AI key and the mail account
working. This is the step after: the same API, running somewhere other than a
laptop, so the phone app can reach it.

Everything here has been checked against the real Neon database, including the
container image — see [What was verified](#what-was-verified) at the bottom.
What is left is the part that needs an account in your name, which is why it
stops where it does.

---

## What is already done

| | |
| --- | --- |
| `backend/Dockerfile` | Two-stage image. Builds, runs as a non-root user, applies pending migrations, then starts the server. Built and run here: 685 MB, serves `/api/health` in production mode against the live database. |
| `backend/.dockerignore` | Keeps `node_modules`, `dist`, `storage`, `.env` and the logs out of the build. `.env` in an image is a secret in an image. |
| `render.yaml` | A Render Blueprint at the repository root, with the health check, the region and the full environment list. No secret is in it. |
| `GET /api/health` | 200 when the database answers, 503 when it does not. Version-neutral, so it survives the next API version. |
| `app.listen(port, '0.0.0.0')` | Without the address, the server binds loopback inside a container and every health check fails while the server sits there working. |

---

## Deploying it (Render, about ten minutes)

Render is the recommendation because it reads `render.yaml` and needs no
command-line tool. Any host that runs a container works the same way: point it
at `backend/Dockerfile`, give it the environment variables, and tell it the
health check is `/api/health`.

1. Sign in at [render.com](https://render.com) with the GitHub account that
   owns the repository.
2. **New → Blueprint**, pick `Sundasabid/fynx`, branch `fix/phase-1`.
3. Render shows one service, `fynx-api`, and asks for the nine values marked
   `sync: false`. Paste them from `backend/.env`:
   `DATABASE_URL`, `DIRECT_URL`, `DATABASE_URL_UNPOOLED`,
   `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `GEMINI_API_KEY`,
   `SMTP_URL`, `MAIL_FROM`, `PUBLIC_APP_URL`.
4. Leave `PUBLIC_APP_URL` until the service has a URL, then set it to that URL
   — the verification and reset links are pages **this API** serves, so the
   base has to be the API's own address, over https.
5. Apply. The first build takes a few minutes. When the health check goes
   green, the API is live.

The database needs nothing: the container runs `prisma migrate deploy` before
it serves a request, so the schema is created or brought up to date on the
first boot.

### The free plan will look broken

A free Render service sleeps after fifteen minutes with no traffic and takes
roughly fifty seconds to wake. The app reads that as a timeout and shows "No
internet connection" on first open. Fine while you are the only user; change
`plan: free` to `plan: starter` in `render.yaml` before anyone else is.

---

## Pointing the app at it

`config/prod.json` currently says `https://api.fynx.app`, which does not
exist. After the deploy there are two choices, and they are yours:

**Use the Render URL.** Nothing to buy. Set `FYNX_API_BASE_URL` in
`config/prod.json` to `https://fynx-api.onrender.com/api/v1` (Render will show
the real hostname) and set `PUBLIC_APP_URL` to the same host without
`/api/v1`.

**Use `api.fynx.app`.** Needs the `fynx.app` domain and one DNS record Render
tells you to add. `config/prod.json` then stays as it is. This is the one to
pick if the app will be in a store, because a store listing that points at
`onrender.com` is a store listing that cannot move hosts later without
breaking every installed copy.

Either way, `config/staging.json` still points at `staging.fynx.app` and is
not deployed. Staging is worth having before the first release and is not
worth having before that.

---

## What was verified

Against the live Neon database, on 31 December 2026:

- **The API itself** — 78 routes mapped, database connected, 52 end-to-end
  checks green: sign-up; sign-in refused before verification, carrying the
  code the app turns into its resend screen; the verification link; sign-in;
  profile; the seeded category list; a transaction round-tripping as paise;
  cursor pagination across three pages with no row on two of them and a null
  cursor at the end; validation errors keyed by field; an unknown category
  refused; a second account unable to read or delete the first account's rows;
  the refresh pair; logout revoking the old refresh token.
- **The AI features**, on the live Gemini key — an SMS reading "Rs 450.00
  debited ... at NANDOS KARACHI" came back as `45000` paise, category
  `Dining`, merchant `NANDOS KARACHI`; the daily tip and the chat reply both
  answered.
- **The image** — built, and run in production mode against the same
  database: `/api/health` 200, an unauthenticated read 401.
- **The backend test suite** — 206 tests, all passing.

Two bugs were found by running it rather than reading it, both fixed:
`npm run start:prod` had never worked (the build wrote `dist/src/main.js`
while everything asked for `dist/main.js`), and the 403 for an unverified
sign-in lost the `code` the app needs, so a new user saw "you do not have
permission" with no way to ask for another link.

The live database is fully migrated: all four migrations applied, including
`20261230120000_forwarded_sms_pending_approval`, the additive enum value the
"ask me before saving" SMS mode needs. A message created with that status
round-trips — created, listed with its status, deleted — so nothing reaches
the ledger before the person approves it (audit M14).

---

## If something fails

| What you see | What it is |
| --- | --- |
| Build fails on `prisma generate` | The image needs network access to fetch the query engine. Retry the deploy. |
| Health check never goes green, logs say `Config validation error` | A variable is missing or malformed. The message names each one; it refuses to start rather than run half-configured. |
| Health check never goes green, no log after `Starting Nest application` | `DATABASE_URL` is pointing somewhere unreachable. Check it is the pooled endpoint and that the Neon branch is not suspended. |
| `migrate deploy` fails with a lock timeout | `DIRECT_URL` is missing or is the pooled URL. Migrations need the endpoint without `-pooler`. |
| The app says "No internet connection" on first open | The free plan, asleep. Open the API URL in a browser, wait, try again. |
| Verification mails arrive with a `localhost` link | `PUBLIC_APP_URL` was not set to the deployed URL. |
