# Fynx — what was fixed

Branch `fix/phase-1` (contains `fix/phase-0`), 110 commits, not yet merged into `main`.
Every item below is one commit, and every commit names the audit ID it closes.
The long form of each, with the reasoning, is in [AUDIT_REPORT.md](AUDIT_REPORT.md).

## By the numbers

| | Count |
| --- | --- |
| Audit findings written up | 67 (42 from the read-only audit, 25 found while fixing) |
| Findings closed | 66 of 67 — only H8 (test coverage) is still in progress |
| Commits on the branch | 110 |
| Test files | 108 |
| Tests passing | 1,184 (was 54 at the start of the audit) |
| `flutter analyze lib test` | 0 issues |
| Repo size on disk | 4.8 GB → 439 MB |

## Money and arithmetic

These changed what the app told people about their own money.

| What was wrong | Where |
| --- | --- |
| Amounts were `double`s, so 0.1 + 0.2 was not 0.3 and totals drifted. The whole app now holds money as integer **paise** (`…Minor`), and only formats to a figure for display. | every layer |
| The financial health score's consistency term used `variance * 0.5` as a standard deviation. Variance of paise runs to the billions, so three tenths of the score clamped to zero for every account with more than five expenses — **everyone's score was about 30 points too low**. | `financial_health.dart` |
| The subscription radar counted a weekly bill as four payments a month — 48 weeks in a year — so every weekly bill was stated **8% under** what it costs, and the co-pilot's fixed-costs figure rested on that total. | `subscription.dart` |
| A bill due on the 31st rolled forward to the 3rd of March: `DateTime(y, m + 1, 31)` rolls an out-of-range day forward instead of refusing it, so **February was skipped**. A yearly bill dated 29 February landed on 1 March in the three years out of four without that day. | `subscription.dart` |
| The forecast card's badge and its chart line stated **two different month-end figures** at the same time. | `spend_forecast.dart` |
| The insight engine presented 90 days of records as lifetime facts: "Lifetime Savings Rate", a run-out date for "your funds", "officially saved over 50,000". | `insights/` |
| The receipt gallery stated one page of receipts as a lifetime total. | `gallery_stats.dart` |
| Dates were read and added up in UTC, so an entry made after 7pm in Pakistan fell on the next day — and an entry in the small hours of the 1st fell in the previous month. | app-wide |
| The currency someone chose was honoured in seven places and overridden with `PKR`/`Rs.` in twenty-nine others. | app-wide |
| A bill reminder was written with a hardcoded `$`, so an account in rupees was told days later that its `$1,150.00` bill was due. | `subscription_bloc.dart` |
| The Onyx rewards list promised 5,000 PKR cashback that nothing in the app or the backend can pay. | `onyx_rewards_list.dart` |
| Four figures on the purchase planner and two on the challenge screen were stated about someone's money with nothing behind them. | copilot screens |

## Writes that claimed to have happened

Eight screens told the person their change had been saved **before the write was tried**, and
several logged it twice if the button was tapped twice. All of them now wait for the repository's
answer, say what actually happened, and refuse a second tap while one is in flight.

- Mark a subscription paid — logged the expense **twice** on two taps, and moved the due date twice
- Create a vault — two taps made two vaults
- Fund a vault — the sheet closed before the money moved
- Change currency — closed before the save landed, and never said that switching **relabels** rather than converts
- Financial profile — an unreadable figure parsed to `null` and was saved as **"no income at all"**, and the screen said "updated"
- Add a subscription, add a debt, edit profile — refused the form with one vague word, or closed before the save
- The AI assistant could change financial records without a validation step or a confirmation

## Crashes, and layouts that broke

Found by widget tests at a 2× system font on a 320pt phone — the setting a person with poor
eyesight actually uses.

| What happened | Where |
| --- | --- |
| **The forwarded-SMS list failed to lay out entirely** (not an overflow — a thrown assertion, so a blank list) because the amount and date took the whole tile width. | `sms_history_tile.dart` |
| **The profile screen threw an assertion on every build**: a `ListTile` inside a coloured box paints its ink where nothing can see it, so taps gave no feedback. | `profile_menu_tile.dart` |
| The new-category dialog **used its text controller after disposing it**. | `category_management_page.dart` |
| The all-tools grid overflowed by half a pixel at the default font, and badly at a large one. | `quick_actions_page.dart` |
| Chart headings and legends ran past their cards on analytics and the forecast. | 4 chart widgets |
| ~20 more overflows across the dashboard, forms, vaults, debts, receipts and settings. | app-wide |

## Error states

At the start, several screens answered a failure with a blank page or an endless spinner.
Every screen now answers for **loading, data, empty and failure**, and every failure offers Retry.

- Users never see a `DioException`, a stack trace or a server message: a typed `Failure` layer turns
  each into one short sentence, and keeps the technical detail for the logs
- Status codes are mapped in one place: 400/422 to field errors, 401 to a single refresh-or-logout,
  403, 404, 409, 5xx to their own messages
- Dismissing the category sheet silently cleared the history filter
- Settling every debt left a blank screen instead of the good news
- The voice screen could spin for ever and said nothing when recording would not start
- On the Insights screen, the one alert showing was the one that **could not be cleared**

## Security and privacy

| | |
| --- | --- |
| A `.env` file was **bundled inside the app**, where anyone can unzip it. Removed, and the build no longer ships it. | fixed |
| `log-voice-transaction` trusted a `firebase_uid` sent in the request body — anyone could write to anyone's ledger. Replaced by a verified token. | fixed |
| `extract-transaction` had no authentication and no rate limit. | fixed |
| The 100-point reward was granted by the client. The server awards it now, once. | fixed |
| Release builds fell back to the **debug signing key** and were neither shrunk nor obfuscated. A release build now fails loudly without a real upload key. | fixed |
| Tokens live in `flutter_secure_storage` only, and are cleared on logout. | fixed |
| Every chat turn shipped the user's whole transaction history to Gemini, uncapped. | capped |
| Receipt photos were stored as device-local paths; they are on the server now, and the storage folder is gitignored — they are people's financial records. | fixed |
| Logs no longer carry tokens, verification links, email addresses or amounts. | fixed |
| Firebase and Supabase are gone from the app; one `--dart-define` picks the backend. | done |

## Accessibility

- Every icon-only control is named and at least 48×48 — including MARK PAID, which was a 10pt label
  in a 20pt-high box
- Loading spinners carry what they are loading, so a screen reader says "Loading analytics" instead
  of nothing
- Radio-style rows (currency, vault colour, payment method) announce that they are selectable, and
  which one is selected
- Amounts and statuses are read as one sentence — "Netflix, ₨1,150.00, due in 2 days" — not as a
  string of fragments
- Text scales to 2× on every screen that has a test, with no clipping

## Performance and data

- **Nothing reads a whole collection any more.** Every growing list is paged, 20 at a time
- Exporting a week of history used to fetch six months of it
- History search debounces, and filters on the server instead of rebuilding the screen per keystroke
- 16 screens built long lists with `ListView(children: [...])`; they build as they scroll now
- Three heavy aggregations and receipt-photo shrinking run off the UI isolate
- `context.watch` on a whole bloc replaced by `BlocSelector` where one card was redrawing a screen
- Blurs, gradients and glows that repainted on every keystroke are behind `RepaintBoundary` or gone

## Architecture and dead code

- One backend boundary: UI → State → Domain → Repository → Data source. Swapping Firestore for the
  NestJS REST API touched `lib/data` and nothing above it
- A NestJS 11 + Prisma 6 + Postgres backend, live on Neon, with mail through Resend
- 771 lines of on-device receipt parsing that nothing had called since the server took over —
  including a keyword list that filed "Gourmet Bakers" under transport — deleted
- Screens over ~300 lines split into small widget classes: the largest was 838
- 230 hardcoded colour literals and 149 `isDark ? x : y` branches replaced by one palette and ten
  named theme tokens. One of those branches had **the same colour in both arms**
- 4.4 GB of build caches removed, including plugin output for a Firebase that no longer exists

## Tests

| | At the audit | Now |
| --- | --- | --- |
| Tests | 54 | 1,184 |
| Test files | 14 | 108 |
| Screen test files | 0 | 44, over 22 feature folders |
| `test/widget_test.dart` | `expect(true, isTrue)` | a real smoke test |

Every screen test asserts the four states and, where it applies: a 2× font on a 320pt phone, light
mode, a tablet, and what two quick taps do. The tests are what found the SMS list crash, the profile
assertion, the disposed controller, the half-pixel grid overflow and the silently-wiped income.

## The API

Run against the live Neon database on 31 December 2026, not read: 78 routes
mapped, 49 end-to-end checks green, the live Gemini key reading "Rs 450.00
debited ... at NANDOS KARACHI" as 45000 paise. Two bugs only running it could
find:

| | |
| --- | --- |
| `npm run start:prod` had never worked | `nest build` compiled `test/` too, so the entry point landed at `dist/src/main.js` while the start script and the container both asked for `dist/main.js`. Development hid it, because `nest start` resolves the entry itself. |
| A new user could not get a second verification link | The 403 for an unverified sign-in threw `code: 'email_not_verified'`, the exception filter kept only the message, and the app — which keys its resend screen off that code — showed "you do not have permission" instead. The app's own tests already asserted the shape the API was not sending. |

Deployable now: `backend/Dockerfile`, a Render blueprint with the health
check and the full environment list, `GET /api/health`, and a server that
binds every interface instead of loopback. Steps in
[backend/DEPLOY.md](backend/DEPLOY.md). 206 backend tests.

## Still open

| | Why |
| --- | --- |
| The deploy itself | Needs a hosting account in your name, and the choice between the platform's URL and `api.fynx.app` |
| iOS build flavors | Left out on request |
| The Safepay paywall | The user's own uncommitted work |
| Widget tests for 9 remaining screens | Mostly thin shells whose bodies are already tested (onboarding, terms, splash, 4 co-pilot wrappers) |
| Integration tests (`integration_test/`) | Login → add → list → logout, on a device |
| The Onyx redemption rules | A product decision: who pays, through what rail, with what tax and KYC |
| The savings-milestone ladder (5k/10k/25k/50k/100k) | In whole major units, so it means something different in each currency |

## How to check any of this

```bash
flutter analyze lib test     # 0 issues
flutter test                 # 1,184 tests
cd backend && npx jest       # 206 tests
```
