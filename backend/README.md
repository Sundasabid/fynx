# Fynx API

The NestJS backend, built to [`../BACKEND_CONTRACT.md`](../BACKEND_CONTRACT.md).
It replaces Firebase Auth, Cloud Firestore and the Supabase Edge Functions the
Flutter app currently talks to.

Nothing in the app points here yet. The data layer swap is the next step and
is a change to `lib/data` only — the repository interfaces, blocs, pages,
pagination controller and router stay as they are.

## Running it

Needs Node 20+ and Docker.

```bash
cd backend
npm install
cp .env.example .env         # then fill in the two JWT secrets
npm run db:up                # Postgres 17 on :5433
npx prisma generate
npx prisma migrate deploy
npm run start:dev            # http://localhost:3000/api/v1
```

Generate the secrets with `openssl rand -base64 48`. The app refuses to start
without them, rather than running with a default nobody meant to ship.

## What is wired up

| Area | State |
| --- | --- |
| Auth, sessions, profile, preferences | Working |
| Transactions, filters, pagination, totals | Working |
| Budgets, categories, receipts, vaults, debts, subscriptions, SMS, co-pilot, credit score, chat | Working |
| AI chat, extraction, tips, plans | Working behind `GEMINI_API_KEY`; falls back to canned text without one |
| Email (verification, password reset) | **Not sent.** Tokens are created and stored; the mailer is a `TODO(mail)` |
| Receipt image upload | **Not built.** `TODO(storage)` — see below |
| Chat tool calling | **Not built.** See below |

### What the gaps mean right now

**No mailer.** `POST /auth/signup` creates a verification token but nothing
delivers it, so an account cannot be verified through the API yet. In
development, confirm by hand:

```bash
docker compose exec postgres psql -U fynx -d fynx \
  -c "update users set email_verified = true where email = 'you@example.com';"
```

**No image storage.** `POST /receipts` accepts a URL in `imagePath`, but
nothing produces one yet. The extraction endpoint passes the URL to the model
as text rather than fetching the image. Until a storage backend exists,
receipts work but their images do not.

**No chat tool calling.** `/ai/chat` answers in prose. When tool calling is
added, a request to change the user's data must come back as a *proposal* for
the app to confirm, never as something already done — the app shows a
Confirm/Cancel sheet for exactly this (audit C2) and that has to survive the
move.

## Layout

```
src/
  common/        envelope, error mapping, cursor pagination, guard, money
  prisma/        the client, as a global module
  auth/          sign-up, sessions, profile, Onyx points
  transactions/  the ledger, its filters and its aggregates
  …              one folder per repository interface in lib/domain/
```

Every module is `dto/` + service + controller + module, and every service
takes the user id as its first argument. No service reads a user id from
anywhere else.

## Tests

```bash
npx jest --runInBand                              # unit, no database
npx jest --config test/jest-e2e.json --runInBand  # needs Postgres
```

The unit tests cover the pure logic — the cursor's page boundary, the money
rules, and what the AI validator refuses. The e2e tests cover what a mock
cannot tell you: that a transaction and its budget land in one database
transaction, that a client cannot grant itself points, that paging walks every
row exactly once, and that one user cannot touch another's rows.

## Decisions worth knowing

**Money is an integer count of paise**, named `…Minor` everywhere. There is no
decimal money type in the schema and no float arithmetic anywhere. A request
carrying `12.5` is refused rather than rounded.

**Protected by default.** The JWT guard is global; a route opens itself with
`@Public()`. Deleting a `@Public()` is always safe, adding one needs a reason —
the other way round is how an endpoint ends up unauthenticated by omission.

**The user id comes from the token and nowhere else**, through the
`@CurrentUser()` decorator. An id in a body or a path is a claim, not a fact.

**Unknown request fields are rejected, not ignored.** Without that, a client
could post `onyxPoints` or `isCompleted` alongside the fields a DTO declares.
Stripping them is what makes the server-owned columns actually server-owned.

**Keyset pagination, never OFFSET**, with the row id as a tie-breaker.
Transactions share timestamps, so ordering by the sort key alone is not a
total order, and a cursor over a non-total order drops rows at the page
boundary. `nextCursor` is null on the last page and only then, because the app
derives `hasNextPage` from it.

**Refresh tokens rotate, and reuse is treated as theft.** Presenting an
already-revoked refresh token revokes every session for that user, including
one minted seconds earlier. The alternative is letting an attacker refresh
alongside the real user indefinitely.
