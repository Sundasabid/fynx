# Setting Fynx up on a real server

Three accounts are needed, and all three have a free tier that is enough for
testing. Nobody but you should create them: they are registered in your name
and the terms are yours to accept.

Nothing here goes into Git. `backend/.env` is gitignored, and the app's two
values are passed at build time with `--dart-define`, never committed.

Work through them in this order — the database is the only one the server
refuses to start without.

---

## 1. Postgres — the database

**Suggested: [Neon](https://neon.com).** Serverless Postgres, no credit card
on the free plan. Any Postgres works; Neon is suggested because the free plan
needs no card and the connection string is handed to you on sign-up.

Free plan as of December 2026: 1 GB storage per project, 100 CU-hours of
compute a month, and compute **scales to zero after 5 minutes idle** — so the
first request after a quiet spell is slow. That is fine for testing and worth
knowing before you think something is broken.

### Steps

1. Go to **https://neon.com** → **Sign up** (GitHub or Google is quickest).
2. It asks for a project name — `fynx` — and a region. **Pick the region
   closest to Pakistan**: `Asia Pacific (Singapore)` or `Europe (Frankfurt)`.
   Region cannot be changed later, and it decides how slow every request feels.
3. After the project is created it shows a **Connection string** box. Copy it.
   It looks like:

   ```
   postgresql://fynx_owner:npg_XXXXXXXX@ep-cool-name-12345.ap-southeast-1.aws.neon.tech/neondb?sslmode=require
   ```

4. Send me that string. That is `DATABASE_URL`.

> **Watch for:** make sure the copied string ends with `?sslmode=require`. Neon
> rejects an unencrypted connection, and without that parameter Prisma fails
> with a confusing TLS error rather than a clear one.

> **Watch for:** Neon gives you two strings, one with `-pooler` in the host and
> one without. Both are needed. The pooled one is `DATABASE_URL`, what the API
> uses; the unpooled one is `DIRECT_URL`, which `prisma migrate` uses and
> nothing else. Migrations cannot go through the pooler — DDL takes advisory
> locks that a transaction-mode pooler will not hold, so migrating through the
> pooled URL hangs or fails halfway. On a plain Postgres set both to the same
> value; an empty `DIRECT_URL` is rejected rather than ignored.

---

## 2. Gemini — the AI features

Needed for: the chat assistant, receipt reading, SMS parsing, voice entry,
tips and plans.

Without a key the server still runs — the tips and plans fall back to canned
text, and the extraction endpoints answer "the assistant is not available", so
nothing crashes. The AI features simply do nothing.

### Steps

1. Go to **https://aistudio.google.com/apikey**.
2. Sign in with a Google account.
3. **Create API key** → it offers to create a new Google Cloud project, which
   is fine. Accept.
4. Copy the key. Google issues two shapes and both are valid: an older one
   starting with `AIza`, and a newer one starting with `AQ.`. Length and
   prefix are the only difference; the API takes either in the same header.
5. Send me the key. That is `GEMINI_API_KEY`.

> **Important:** this key must never reach the app. It lives on the server
> only — that is the whole reason the AI calls go through our backend instead
> of straight from the phone (CLAUDE.md §4). An app can be decompiled; a server
> cannot.

> **Billing:** the free tier has a request-per-minute cap. Voice entry is the
> expensive call (audio tokens), which is why the server throttles it to 6 a
> minute per user. If you hit Google's limit, the app shows "the assistant is
> busy, try again" rather than failing oddly.

---

## 3. Email — verification and password-reset links

**Suggested: [Resend](https://resend.com).** Free plan: 3,000 emails a month,
capped at 100 a day.

Without this, sign-up still works and the verification link is **printed to
the server console** instead of being sent. That is deliberate — it is how the
flow is tested without a mail account — but the server refuses to do it in
production, because a verification link sitting in a log file is a way into
someone's account.

### Steps

1. Go to **https://resend.com** → **Sign up**.
2. **API Keys** → **Create API Key**. Name it `fynx-backend`, permission
   **Sending access**. Copy it — it starts with `re_` and is shown **once**.
3. **Domains** → **Add Domain**. This is the part that needs a decision; see
   below.
4. Send me the API key and the sending address you ended up with.

### The domain question

Resend will only send *from* an address you have proved you own. Two options:

| | What you get | What it costs |
|---|---|---|
| **A. Test only** | Send from `onboarding@resend.dev`, but **only to your own signed-up email address**. Good enough to walk the flow end to end. | Nothing. No domain needed. |
| **B. Real users** | Send from `no-reply@yourdomain.com` to anybody. | You need to own a domain (~$10–15/year) and add 3 DNS records Resend gives you (SPF, DKIM, and a return-path CNAME). |

**Start with A.** You can move to B whenever you buy a domain — it changes one
line in `.env` and nothing in the code.

> **Watch for:** if you own `fynx.app` already, use it. The committed
> `.env.example` says `MAIL_FROM="no-reply@fynx.app"` as a *placeholder*. Mail
> from an unverified domain is rejected by Resend, so this value has to match a
> domain you actually verified.

---

## Optional, and not yet needed

### Sentry — crash reporting

Phase 0 wired Sentry in, scrubbing personal data before anything is sent. It
is off until a DSN is supplied, so the app is fine without it. Worth adding
**before the first real release**, not before testing.

- **https://sentry.io** → sign up → create a **Flutter** project → copy the DSN
  (`https://abc123@o456.ingest.sentry.io/789`).
- Passed at build time: `--dart-define=SENTRY_DSN=...`

### Android signing keystore

Needed only to publish to the Play Store, and this one you must generate
yourself and **back up** — losing it means never being able to update the app
under the same listing. I can give you the exact command when you get there.

---

## What I need from you, in one place

Paste these to me and I will fill in `backend/.env`, run the migrations and
start the server against the real database:

```
DATABASE_URL   = postgresql://…-pooler.…   (step 1 — required)
DIRECT_URL     = postgresql://…            (step 1 — the same host, no -pooler)
GEMINI_API_KEY = AIza… or AQ.…             (step 2 — AI features)
SMTP_URL       = smtps://resend:re_…@smtp.resend.com:465
MAIL_FROM      = onboarding@resend.dev     (or your verified address)
```

If you would rather use the Neon CLI than copy strings, `neon init` writes both
of them for you. It needs an API key made in the Neon console under **Account
settings → API keys** — one that starts with `napi_`. Nothing else about the
setup changes, and the API works either way.

The two JWT secrets I generate myself with `openssl rand -base64 48` — they are
not an account and there is nothing to sign up for.

### How to send them safely

These are live credentials. Pasting them into this chat is the practical
option, and it is what most people do — but be aware they then exist in the
conversation history. The safer route, if you prefer:

1. Create `backend/.env` yourself by copying `backend/.env.example`.
2. Paste the values into that file in your editor.
3. Tell me "done" — the file is gitignored, I can read it locally, and nothing
   leaves your machine.

Either way, **rotate any key you ever paste anywhere you are unsure about**.
Both Neon and Resend let you revoke and reissue in a couple of clicks.

---

## Then what happens

Once the values are in, I run:

```bash
cd backend
npx prisma migrate deploy      # creates the tables on the real database
npm run start:dev              # the API on :3000
```

and build the app against it:

```bash
flutter run --dart-define=FYNX_API_BASE_URL=http://10.0.2.2:3000/api/v1
```

`10.0.2.2` is how the Android emulator reaches your laptop's `localhost`. On a
real phone it is your machine's LAN address instead, something like
`http://192.168.1.5:3000/api/v1`.

Then we walk the whole thing: sign up, confirm the email from the link, add a
transaction, scan a receipt, record a voice note, ask the assistant to log
something and confirm it.

---

Sources for the free-tier figures above, all checked December 2026 — providers
change these, so confirm on their own pricing pages before relying on them:
[Neon vs Supabase free plan](https://neon.com/guides/neon-vs-supabase-free-plan),
[Neon free plan limits](https://www.toolpick.dev/tools/neon),
[Resend pricing](https://blueyemail.com/compare/resend/pricing),
[Resend SMTP docs](https://resend.com/docs/send-with-smtp.md).
