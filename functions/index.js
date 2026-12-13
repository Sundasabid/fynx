/**
 * Fynx Cloud Functions.
 *
 * Deploy with: firebase deploy --only functions
 * (requires `firebase login` and the Gemini secret set first — see below).
 *
 * One-time setup before first deploy:
 *   firebase functions:secrets:set GEMINI_API_KEY
 *   (paste the same key that used to live in the app's .env)
 *
 * App Check hardening (do this AFTER confirming Play Integrity is enabled
 * in Google Cloud Console and, for iOS, App Attest is enabled for this app
 * in the Firebase Console — flipping this on before that's verified will
 * reject every request from real users, not just attackers):
 *   add `enforceAppCheck: true` to each onCall(...) options object below.
 */

const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

const geminiApiKey = defineSecret("GEMINI_API_KEY");

// ---------------------------------------------------------------------------
// generateGeminiContent — the only place the Gemini API key is ever read.
//
// The Flutter app used to hold this key directly (shipped inside the APK/IPA
// as a bundled .env asset, extractable by unzipping the app package). This
// function is a thin, auth-gated relay: it forwards the exact Gemini REST
// `generateContent` request body the client built and returns the exact
// response body, so none of the app's existing prompt/parsing logic needed
// to move server-side — only the network call itself did.
// ---------------------------------------------------------------------------
const MAX_CALLS_PER_HOUR = 30;

exports.generateGeminiContent = onCall(
  { secrets: [geminiApiKey], timeoutSeconds: 60, memory: "256MiB" },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Sign in required to use Fynx AI."
      );
    }
    const uid = request.auth.uid;

    const { model, contents, tools, systemInstruction, generationConfig } =
      request.data || {};

    if (typeof model !== "string" || !model) {
      throw new HttpsError("invalid-argument", "`model` is required.");
    }
    if (!Array.isArray(contents) || contents.length === 0) {
      throw new HttpsError("invalid-argument", "`contents` must be a non-empty array.");
    }

    await enforceRateLimit(uid);

    const body = { contents };
    if (tools) body.tools = tools;
    if (systemInstruction) body.systemInstruction = systemInstruction;
    if (generationConfig) body.generationConfig = generationConfig;

    const url =
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent` +
      `?key=${geminiApiKey.value()}`;

    let response;
    try {
      response = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(body),
      });
    } catch (err) {
      logger.error("Gemini fetch failed", err);
      throw new HttpsError("unavailable", "Could not reach Gemini.");
    }

    const json = await response.json();

    if (!response.ok) {
      logger.warn("Gemini returned an error", { status: response.status, json });
      const message = json?.error?.message || `Gemini request failed (${response.status})`;
      // Preserve the status-code substrings (429/503) the client's retry
      // logic already keys off of, without leaking the raw response.
      throw new HttpsError(
        response.status === 429 ? "resource-exhausted" : "unavailable",
        `${response.status}: ${message}`
      );
    }

    return json;
  }
);

/** Simple per-user sliding-hour counter stored at data/users/{uid}/_rateLimits/gemini. */
async function enforceRateLimit(uid) {
  const ref = db
    .collection("users")
    .doc(uid)
    .collection("_rateLimits")
    .doc("gemini");

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = Date.now();
    const windowMs = 60 * 60 * 1000;

    const data = snap.exists ? snap.data() : { windowStart: now, count: 0 };
    const windowStart = data.windowStart || now;
    let count = data.count || 0;

    if (now - windowStart > windowMs) {
      // New window.
      tx.set(ref, { windowStart: now, count: 1 });
      return;
    }

    if (count >= MAX_CALLS_PER_HOUR) {
      throw new HttpsError(
        "resource-exhausted",
        "You've hit the hourly limit for Fynx AI requests. Please try again later."
      );
    }

    tx.set(ref, { windowStart, count: count + 1 });
  });
}

// ---------------------------------------------------------------------------
// pruneUnverifiedAccounts — closes the "permanent email squat" hole: without
// this, creating an account and never verifying it blocks the real owner of
// that email from ever signing up (Firebase Auth enforces unique emails).
// ---------------------------------------------------------------------------
exports.pruneUnverifiedAccounts = onSchedule("every 24 hours", async () => {
  const cutoffMs = Date.now() - 48 * 60 * 60 * 1000;
  let nextPageToken;
  let deleted = 0;

  do {
    const page = await admin.auth().listUsers(1000, nextPageToken);
    const stale = page.users.filter(
      (u) =>
        !u.emailVerified &&
        u.providerData.some((p) => p.providerId === "password") &&
        new Date(u.metadata.creationTime).getTime() < cutoffMs
    );

    await Promise.all(
      stale.map(async (u) => {
        try {
          await admin.auth().deleteUser(u.uid);
          // Best-effort: also remove the Firestore profile doc if one was
          // written before verification completed.
          await db.collection("users").doc(u.uid).delete().catch(() => {});
          deleted += 1;
        } catch (err) {
          logger.error(`Failed to prune unverified user ${u.uid}`, err);
        }
      })
    );

    nextPageToken = page.pageToken;
  } while (nextPageToken);

  logger.log(`pruneUnverifiedAccounts: deleted ${deleted} stale unverified account(s).`);
});

// ---------------------------------------------------------------------------
// revokeSessions — "log out of all devices". Firebase ID tokens are
// short-lived (~1h) but refresh tokens stay valid indefinitely unless
// explicitly revoked, so without this a stolen/old session survives even a
// password change.
// ---------------------------------------------------------------------------
exports.revokeSessions = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }
  await admin.auth().revokeRefreshTokens(request.auth.uid);
  return { success: true };
});

// ---------------------------------------------------------------------------
// revokeSessionsForPasswordReset — closes a real gap: Firebase's own
// forgot-password flow (email -> Firebase-hosted reset page) never
// automatically revokes the user's existing sessions on other devices, so a
// stolen session survives a password reset indefinitely. There's no server
// hook that fires when the reset actually *completes* (that page is
// Firebase's own, outside this app, and intercepting it would need a
// custom in-app reset screen wired up via deep links — a bigger feature
// this pass intentionally didn't build blind, since deep-link routing
// can't be verified without a live device/domain). Revoking at *request*
// time instead is a deliberate trade-off: it's slightly earlier than
// "ideal" (right when the reset completes), but it's simple, needs no
// platform config, and closes the actual risk — a session hijacker gets
// logged out as soon as the legitimate owner asks for a reset, not never.
//
// Called by the client (unauthenticated — the user isn't signed in at this
// point) right after its own `sendPasswordResetEmail` call succeeds. Must
// not reveal whether the email is registered (same rule as the reset email
// itself), so every code path below returns the same {success: true}.
// Rate-limited per resolved account (not per request) so this can't be used
// as a repeated-logout harassment vector against a known email — an
// unauthenticated function is otherwise nakedly callable directly, bypassing
// the UI's own "resend" throttling.
// ---------------------------------------------------------------------------
const MAX_REVOKES_PER_DAY = 3;

exports.revokeSessionsForPasswordReset = onCall(async (request) => {
  const { email } = request.data || {};
  if (typeof email !== "string" || !email) {
    // Still don't throw invalid-argument here in a way that reveals more
    // than "you sent a bad request" — this has nothing to do with account
    // existence either way.
    return { success: true };
  }

  let userRecord;
  try {
    userRecord = await admin.auth().getUserByEmail(email.trim());
  } catch (err) {
    if (err.code !== "auth/user-not-found") {
      // Log genuine failures (network/permissions) for observability, but
      // the client-visible response never distinguishes this from a normal
      // "no such account" outcome.
      logger.warn("revokeSessionsForPasswordReset lookup failed", err);
    }
    return { success: true };
  }

  const uid = userRecord.uid;
  const limitRef = db.collection("users").doc(uid).collection("_rateLimits").doc("passwordResetRevoke");

  const allowed = await db.runTransaction(async (tx) => {
    const snap = await tx.get(limitRef);
    const now = Date.now();
    const windowMs = 24 * 60 * 60 * 1000;
    const data = snap.exists ? snap.data() : { windowStart: now, count: 0 };
    const windowStart = data.windowStart || now;
    let count = data.count || 0;

    if (now - windowStart > windowMs) {
      tx.set(limitRef, { windowStart: now, count: 1 });
      return true;
    }
    if (count >= MAX_REVOKES_PER_DAY) {
      return false;
    }
    tx.set(limitRef, { windowStart, count: count + 1 });
    return true;
  });

  if (allowed) {
    await admin.auth().revokeRefreshTokens(uid);
  }

  return { success: true };
});

// ---------------------------------------------------------------------------
// awardOnyxPoints — the client used to increment its own reward balance
// directly in Firestore with no server-side check of what actually earned
// it (arbitrary amount, unlimited repeat calls). Firestore rules now block
// direct client writes to `onyxPoints` entirely (see firestore.rules); this
// function is the only path left. It (1) uses a fixed, non-client-supplied
// amount per `reason`, (2) performs the challenge's accept/complete
// transition itself rather than trusting one the client wrote, and (3) sets
// a reward flag on that same challenge inside the same transaction so the
// same action can't be claimed twice.
//
// Audit H9: (2) used to be the other way round — the client wrote
// `isAccepted`/`isCompleted` and this function only checked them. The
// reward flags capped each challenge document at one payout, but a client
// could create a fresh challenge with both flags already set and claim 110
// points, repeatedly. firestore.rules now rejects any client write to
// `isAccepted`, `isCompleted`, `completedAt`, `rewardedAccept` and
// `rewardedComplete`, and lets a challenge be created only in the
// un-started state, so this function is the only writer of them.
//
// What is still not proven is that the user genuinely did the challenge:
// completion is self-reported by tapping a button and there is no objective
// signal to check it against. Enforced here is the state machine only —
// accept before complete, one payout each, fixed amounts, no client-authored
// state. Grounding completion in real spending data would be a change to the
// challenges feature itself, not to the points system.
// ---------------------------------------------------------------------------
const ONYX_POINT_AWARDS = {
  challenge_accepted: {
    amount: 10,
    requires: null,
    sets: "isAccepted",
    flag: "rewardedAccept",
  },
  challenge_completed: {
    // Must be accepted first, or a single call could collect the 100
    // without ever collecting the 10.
    amount: 100,
    requires: "isAccepted",
    sets: "isCompleted",
    flag: "rewardedComplete",
  },
};

exports.awardOnyxPoints = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }
  const { reason, challengeId } = request.data || {};
  const award = ONYX_POINT_AWARDS[reason];
  if (!award) {
    throw new HttpsError("invalid-argument", `Unknown reward reason: ${reason}`);
  }
  if (typeof challengeId !== "string" || !challengeId) {
    throw new HttpsError("invalid-argument", "`challengeId` is required.");
  }

  const uid = request.auth.uid;
  const challengeRef = db
    .collection("users")
    .doc(uid)
    .collection("challenges")
    .doc(challengeId);
  const userRef = db.collection("users").doc(uid);

  const amount = await db.runTransaction(async (tx) => {
    const challengeSnap = await tx.get(challengeRef);
    if (!challengeSnap.exists) {
      throw new HttpsError("not-found", "Challenge not found.");
    }
    const challenge = challengeSnap.data();

    if (award.requires && !challenge[award.requires]) {
      throw new HttpsError(
        "failed-precondition",
        `Challenge is not in the required state (${award.requires}).`
      );
    }
    if (challenge[award.sets]) {
      throw new HttpsError("already-exists", "Challenge is already in that state.");
    }
    if (challenge[award.flag]) {
      throw new HttpsError(
        "already-exists",
        "This challenge has already been rewarded for this action."
      );
    }

    // State transition, one-time claim marker and balance change commit
    // together, or not at all.
    const fields = { [award.sets]: true, [award.flag]: true };
    if (award.sets === "isCompleted") {
      fields.completedAt = admin.firestore.FieldValue.serverTimestamp();
    }

    tx.update(challengeRef, fields);
    tx.update(userRef, { onyxPoints: admin.firestore.FieldValue.increment(award.amount) });
    return award.amount;
  });

  return { success: true, amount };
});
