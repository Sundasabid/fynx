/**
 * Unit tests for the auth-gate and input-validation checks in every callable
 * function — these run before any Firestore/Gemini network call, so they're
 * safe to test directly with `node --test` (no emulator, no live project,
 * no secrets needed). What they do NOT cover: Firebase's own ID-token
 * verification (that's the SDK's job, not ours — `request.auth` is only
 * populated once the SDK has already verified the caller's token), the
 * rate-limit counting transaction, or the onyxPoints challenge-state
 * validation — those touch Firestore and are covered separately by the
 * emulator-based integration tests (test/onyx-points.emulator.test.js),
 * which need `firebase emulators:exec` to run.
 */
const assert = require("node:assert");
const { test } = require("node:test");

// GEMINI_API_KEY must resolve for the module to load (defineSecret reads it
// lazily, not at require-time, so an empty value here is fine for these
// auth-gate-only tests).
process.env.GEMINI_API_KEY = process.env.GEMINI_API_KEY || "test-placeholder";

const functions = require("../index.js");

function unauthenticatedRequest(data = {}) {
  return { auth: null, data };
}

function authenticatedRequest(uid, data = {}) {
  return { auth: { uid }, data };
}

async function expectHttpsError(fn, expectedCode) {
  try {
    await fn();
    assert.fail("Expected an HttpsError to be thrown");
  } catch (err) {
    assert.strictEqual(
      err.code,
      expectedCode,
      `Expected HttpsError code "${expectedCode}", got "${err.code}": ${err.message}`
    );
  }
}

test("generateGeminiContent rejects an unauthenticated caller", async () => {
  await expectHttpsError(
    () => functions.generateGeminiContent.run(unauthenticatedRequest({ model: "gemini-1.5-flash", contents: [{}] })),
    "unauthenticated"
  );
});

test("generateGeminiContent rejects a missing model", async () => {
  await expectHttpsError(
    () => functions.generateGeminiContent.run(authenticatedRequest("uid-1", { contents: [{}] })),
    "invalid-argument"
  );
});

test("generateGeminiContent rejects empty contents", async () => {
  await expectHttpsError(
    () =>
      functions.generateGeminiContent.run(
        authenticatedRequest("uid-1", { model: "gemini-1.5-flash", contents: [] })
      ),
    "invalid-argument"
  );
});

test("revokeSessions rejects an unauthenticated caller", async () => {
  await expectHttpsError(() => functions.revokeSessions.run(unauthenticatedRequest()), "unauthenticated");
});

test("awardOnyxPoints rejects an unauthenticated caller", async () => {
  await expectHttpsError(
    () => functions.awardOnyxPoints.run(unauthenticatedRequest({ reason: "challenge_completed", challengeId: "c1" })),
    "unauthenticated"
  );
});

test("awardOnyxPoints rejects an unknown reason (can't be used to award an arbitrary amount)", async () => {
  await expectHttpsError(
    () =>
      functions.awardOnyxPoints.run(
        authenticatedRequest("uid-1", { reason: "give_me_a_million_points", challengeId: "c1" })
      ),
    "invalid-argument"
  );
});

test("revokeSessionsForPasswordReset is unauthenticated by design and never throws on a missing/invalid email (must not become an enumeration or error-based oracle)", async () => {
  const result = await functions.revokeSessionsForPasswordReset.run(unauthenticatedRequest({}));
  assert.deepStrictEqual(result, { success: true });
});

test("awardOnyxPoints rejects a missing challengeId", async () => {
  await expectHttpsError(
    () => functions.awardOnyxPoints.run(authenticatedRequest("uid-1", { reason: "challenge_completed" })),
    "invalid-argument"
  );
});
