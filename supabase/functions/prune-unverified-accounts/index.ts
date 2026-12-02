// Supabase Edge Function: prune-unverified-accounts
// Stands in for functions/index.js:pruneUnverifiedAccounts — closes the
// "permanent email squat" hole: an account created and never verified
// otherwise blocks the real owner of that email from ever signing up.
//
// Unlike the other functions here, this isn't called by the Flutter app —
// it's meant to run on a daily schedule via pg_cron (see
// supabase/migrations/0002_prune_unverified_accounts_cron.sql), which is
// Supabase's standard way to invoke an Edge Function on a timer (there's no
// `onSchedule` equivalent in Edge Functions themselves). It's gated by a
// shared secret header rather than left open behind just the public anon
// key, since anyone holding the anon key (it ships in the app bundle)
// could otherwise trigger it on demand.
//
// Deploy:
//   npx supabase secrets set CRON_SECRET=<a random string> \
//     FIREBASE_PROJECT_ID=<id> FIREBASE_CLIENT_EMAIL=<...> FIREBASE_PRIVATE_KEY=<...>
//   npx supabase functions deploy prune-unverified-accounts --no-verify-jwt
// Then run the migration SQL (with the same CRON_SECRET substituted in) in
// the Supabase SQL editor to schedule the daily call.

import { jsonResponse } from "../_shared/cors.ts";
import { deleteDocBestEffort, deleteUser, listUsers } from "../_shared/firebase-rest.ts";

const CUTOFF_MS = 48 * 60 * 60 * 1000;

Deno.serve(async (req) => {
  const expected = Deno.env.get("CRON_SECRET");
  const provided = req.headers.get("x-cron-secret");
  if (!expected || provided !== expected) {
    return jsonResponse({ error: "Unauthorized." }, 401);
  }

  try {
    const cutoff = Date.now() - CUTOFF_MS;
    let nextPageToken: string | undefined;
    let deleted = 0;

    do {
      const page = await listUsers(nextPageToken);
      const stale = page.users.filter((u) => {
        const hasPasswordProvider = (u.providerUserInfo || []).some(
          (p) => p.providerId === "password",
        );
        const createdAtMs = u.createdAt ? parseInt(u.createdAt, 10) : 0;
        return !u.emailVerified && hasPasswordProvider && createdAtMs < cutoff;
      });

      for (const u of stale) {
        try {
          await deleteUser(u.localId);
          await deleteDocBestEffort(`users/${u.localId}`);
          deleted += 1;
        } catch (err) {
          console.error(`Failed to prune unverified user ${u.localId}`, err);
        }
      }

      nextPageToken = page.nextPageToken;
    } while (nextPageToken);

    console.log(`prune-unverified-accounts: deleted ${deleted} stale unverified account(s).`);
    return jsonResponse({ success: true, deleted });
  } catch (err) {
    console.error("prune-unverified-accounts error", err);
    return jsonResponse({ error: "Internal error." }, 500);
  }
});
