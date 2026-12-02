// Minimal "Firebase Admin for Deno" auth layer.
//
// These Edge Functions stand in for Firebase Cloud Functions that can't be
// deployed because Cloud Functions 2nd gen requires the project's Blaze
// (pay-as-you-go) billing plan even for free-tier usage. They still need to
// (a) verify the Firebase ID token the Flutter app sends, exactly like
// `onCall`'s `request.auth` used to, and (b) act as the Firebase Admin SDK
// would — reading/writing Firestore and managing Auth users — which
// normally requires the `firebase-admin` Node package. That package's
// Firestore client uses gRPC with native bindings that don't run under
// Deno, so instead this talks to the plain REST APIs those SDK calls wrap
// (Identity Toolkit for Auth, the Firestore REST API for Firestore),
// authenticated as the same service account via a hand-rolled OAuth2
// JWT-bearer exchange.
//
// Required secrets (set with `npx supabase secrets set`):
//   FIREBASE_PROJECT_ID    e.g. penny-46390
//   FIREBASE_CLIENT_EMAIL  the service account's client_email
//   FIREBASE_PRIVATE_KEY   the service account's private_key (PEM, with
//                          literal \n escapes — this file un-escapes them)

import { importPKCS8, jwtVerify, createRemoteJWKSet, SignJWT } from "npm:jose@5";

const GOOGLE_JWKS = createRemoteJWKSet(
  new URL(
    "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com",
  ),
);

export class AuthError extends Error {
  status: number;
  constructor(message: string, status = 401) {
    super(message);
    this.status = status;
  }
}

function projectId(): string {
  const id = Deno.env.get("FIREBASE_PROJECT_ID");
  if (!id) throw new Error("FIREBASE_PROJECT_ID secret is not set.");
  return id;
}

/** Verifies the `Authorization: Bearer <Firebase ID token>` header, returns the uid. */
export async function requireFirebaseUser(
  req: Request,
): Promise<{ uid: string; email?: string; emailVerified?: boolean }> {
  const authHeader = req.headers.get("Authorization") || "";
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!match) throw new AuthError("Sign in required.");

  const pid = projectId();
  try {
    const { payload } = await jwtVerify(match[1], GOOGLE_JWKS, {
      issuer: `https://securetoken.google.com/${pid}`,
      audience: pid,
    });
    if (!payload.sub) throw new AuthError("Sign in required.");
    return {
      uid: payload.sub,
      email: typeof payload.email === "string" ? payload.email : undefined,
      emailVerified: payload.email_verified === true,
    };
  } catch (err) {
    if (err instanceof AuthError) throw err;
    throw new AuthError("Invalid or expired session. Please sign in again.");
  }
}

let cachedToken: { value: string; expiresAt: number; scope: string } | null = null;

/** Service-account OAuth2 access token (JWT-bearer flow), cached until ~1 min before expiry. */
export async function getGoogleAccessToken(scopes: string[]): Promise<string> {
  const scope = scopes.join(" ");
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.scope === scope && cachedToken.expiresAt - 60 > now) {
    return cachedToken.value;
  }

  const clientEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL");
  const rawKey = Deno.env.get("FIREBASE_PRIVATE_KEY");
  if (!clientEmail || !rawKey) {
    throw new Error("FIREBASE_CLIENT_EMAIL / FIREBASE_PRIVATE_KEY secret is not set.");
  }
  const privateKeyPem = rawKey.replace(/\\n/g, "\n");
  const privateKey = await importPKCS8(privateKeyPem, "RS256");

  const assertion = await new SignJWT({ scope })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(clientEmail)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(privateKey);

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });

  if (!res.ok) {
    throw new Error(`Failed to obtain Google access token: ${res.status} ${await res.text()}`);
  }
  const json = await res.json();
  cachedToken = { value: json.access_token, expiresAt: now + (json.expires_in ?? 3600), scope };
  return cachedToken.value;
}

export function getProjectId(): string {
  return projectId();
}
