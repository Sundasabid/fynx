// Thin REST wrappers standing in for the bits of the Firebase Admin SDK
// these functions need (see google-auth.ts for why REST instead of the
// Node SDK). Only the operations actually used by functions/index.js's
// logic are implemented — this isn't a general Firestore/Auth client.

import { getGoogleAccessToken, getProjectId } from "./google-auth.ts";

const FIRESTORE_SCOPE = "https://www.googleapis.com/auth/datastore";
const IDENTITY_SCOPE = "https://www.googleapis.com/auth/identitytoolkit";

function firestoreBase(): string {
  return `https://firestore.googleapis.com/v1/projects/${getProjectId()}/databases/(default)/documents`;
}

function docName(path: string): string {
  return `projects/${getProjectId()}/databases/(default)/documents/${path}`;
}

// ---------------------------------------------------------------------------
// Firestore value (de)serialization — only the types this app's docs use.
// ---------------------------------------------------------------------------
// deno-lint-ignore no-explicit-any
export function toFirestoreValue(v: any): any {
  if (v === null || v === undefined) return { nullValue: null };
  if (typeof v === "boolean") return { booleanValue: v };
  if (typeof v === "number") {
    return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  }
  if (typeof v === "string") return { stringValue: v };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(toFirestoreValue) } };
  if (typeof v === "object") return { mapValue: { fields: toFirestoreFields(v) } };
  throw new Error(`Unsupported Firestore value type: ${typeof v}`);
}

// deno-lint-ignore no-explicit-any
export function toFirestoreFields(obj: Record<string, any>): Record<string, any> {
  const fields: Record<string, any> = {};
  for (const [k, val] of Object.entries(obj)) fields[k] = toFirestoreValue(val);
  return fields;
}

// deno-lint-ignore no-explicit-any
function fromFirestoreValue(v: any): any {
  if (!v) return null;
  if ("nullValue" in v) return null;
  if ("booleanValue" in v) return v.booleanValue;
  if ("integerValue" in v) return parseInt(v.integerValue, 10);
  if ("doubleValue" in v) return v.doubleValue;
  if ("stringValue" in v) return v.stringValue;
  if ("timestampValue" in v) return v.timestampValue;
  if ("arrayValue" in v) return (v.arrayValue.values || []).map(fromFirestoreValue);
  if ("mapValue" in v) return fromFirestoreFields(v.mapValue.fields || {});
  return null;
}

// deno-lint-ignore no-explicit-any
function fromFirestoreFields(fields: Record<string, any>): Record<string, any> {
  const obj: Record<string, any> = {};
  for (const [k, v] of Object.entries(fields || {})) obj[k] = fromFirestoreValue(v);
  return obj;
}

async function firestoreFetch(path: string, init: RequestInit): Promise<Response> {
  const token = await getGoogleAccessToken([FIRESTORE_SCOPE]);
  return fetch(`${firestoreBase()}${path}`, {
    ...init,
    headers: {
      ...(init.headers || {}),
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
  });
}

/**
 * Begins a transaction and reads the given document paths (relative, e.g.
 * "users/abc/_rateLimits/gemini") inside it. Mirrors `tx.get(ref)` for one
 * or more docs in a single round trip (Firestore's `batchGet`).
 */
export async function beginTransactionAndGet(
  paths: string[],
  // deno-lint-ignore no-explicit-any
): Promise<{ transactionId: string; docs: Record<string, any | null> }> {
  const beginRes = await firestoreFetch(":beginTransaction", {
    method: "POST",
    body: JSON.stringify({}),
  });
  if (!beginRes.ok) {
    throw new Error(`Firestore beginTransaction failed: ${beginRes.status} ${await beginRes.text()}`);
  }
  const { transaction } = await beginRes.json();

  const getRes = await firestoreFetch(":batchGet", {
    method: "POST",
    body: JSON.stringify({
      documents: paths.map(docName),
      transaction,
    }),
  });
  if (!getRes.ok) {
    throw new Error(`Firestore batchGet failed: ${getRes.status} ${await getRes.text()}`);
  }
  const results = await getRes.json();

  const docs: Record<string, unknown | null> = {};
  for (const path of paths) docs[path] = null;
  for (const entry of results) {
    if (entry.found) {
      const fullName: string = entry.found.name;
      const relPath = fullName.substring(fullName.indexOf("/documents/") + "/documents/".length);
      docs[relPath] = fromFirestoreFields(entry.found.fields);
    }
  }

  return { transactionId: transaction, docs };
}

export type FirestoreWrite =
  | { kind: "set"; path: string; fields: Record<string, unknown> }
  | { kind: "updateFields"; path: string; fields: Record<string, unknown>; exists?: boolean }
  | { kind: "increment"; path: string; field: string; amount: number };

export async function commitTransaction(
  transactionId: string,
  writes: FirestoreWrite[],
): Promise<void> {
  // deno-lint-ignore no-explicit-any
  const body: any[] = writes.map((w) => {
    if (w.kind === "set") {
      return { update: { name: docName(w.path), fields: toFirestoreFields(w.fields) } };
    }
    if (w.kind === "updateFields") {
      return {
        update: { name: docName(w.path), fields: toFirestoreFields(w.fields) },
        updateMask: { fieldPaths: Object.keys(w.fields) },
        ...(w.exists !== undefined ? { currentDocument: { exists: w.exists } } : {}),
      };
    }
    // increment
    return {
      transform: {
        document: docName(w.path),
        fieldTransforms: [
          { fieldPath: w.field, increment: { integerValue: String(w.amount) } },
        ],
      },
    };
  });

  const res = await firestoreFetch(":commit", {
    method: "POST",
    body: JSON.stringify({ writes: body, transaction: transactionId }),
  });
  if (!res.ok) {
    throw new Error(`Firestore commit failed: ${res.status} ${await res.text()}`);
  }
}

/**
 * Creates a document with an explicit id, outside any transaction.
 * Firestore's create-style POST natively rejects (409) if the id already
 * exists, which doubles as a cheap idempotency guard — `created: false`
 * means this exact id was already written before (e.g. a redelivered
 * webhook), not an error.
 */
export async function createDocument(
  collectionPath: string,
  docId: string,
  fields: Record<string, unknown>,
): Promise<{ created: boolean }> {
  const token = await getGoogleAccessToken([FIRESTORE_SCOPE]);
  const res = await fetch(
    `${firestoreBase()}/${collectionPath}?documentId=${encodeURIComponent(docId)}`,
    {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ fields: toFirestoreFields(fields) }),
    },
  );
  if (res.status === 409) return { created: false };
  if (!res.ok) {
    throw new Error(`Firestore createDocument failed: ${res.status} ${await res.text()}`);
  }
  return { created: true };
}

/** Best-effort document delete (used by the account-prune job). */
export async function deleteDocBestEffort(path: string): Promise<void> {
  try {
    const token = await getGoogleAccessToken([FIRESTORE_SCOPE]);
    await fetch(`${firestoreBase()}/${path}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${token}` },
    });
  } catch {
    // best-effort only
  }
}

// ---------------------------------------------------------------------------
// Identity Toolkit (Firebase Auth admin) REST operations.
// ---------------------------------------------------------------------------
async function identityFetch(method: string, body: unknown): Promise<Response> {
  const token = await getGoogleAccessToken([IDENTITY_SCOPE]);
  return fetch(
    `https://identitytoolkit.googleapis.com/v1/projects/${getProjectId()}/accounts:${method}`,
    {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify(body),
    },
  );
}

export async function revokeRefreshTokens(uid: string): Promise<void> {
  const res = await identityFetch("update", {
    localId: uid,
    validSince: String(Math.floor(Date.now() / 1000)),
  });
  if (!res.ok) {
    throw new Error(`revokeRefreshTokens failed: ${res.status} ${await res.text()}`);
  }
}

export async function getUserByEmail(email: string): Promise<{ localId: string } | null> {
  const res = await identityFetch("lookup", { email: [email] });
  if (!res.ok) return null;
  const json = await res.json();
  const user = json?.users?.[0];
  return user ? { localId: user.localId } : null;
}

export async function deleteUser(uid: string): Promise<void> {
  const res = await identityFetch("delete", { localId: uid });
  if (!res.ok) {
    throw new Error(`deleteUser failed: ${res.status} ${await res.text()}`);
  }
}

export interface IdentityUser {
  localId: string;
  emailVerified?: boolean;
  createdAt?: string; // epoch millis as a string
  // deno-lint-ignore no-explicit-any
  providerUserInfo?: Array<{ providerId: string }>;
}

export async function listUsers(
  pageToken?: string,
): Promise<{ users: IdentityUser[]; nextPageToken?: string }> {
  const token = await getGoogleAccessToken([IDENTITY_SCOPE]);
  const url = new URL(
    `https://identitytoolkit.googleapis.com/v1/projects/${getProjectId()}/accounts:batchGet`,
  );
  url.searchParams.set("maxResults", "1000");
  if (pageToken) url.searchParams.set("nextPageToken", pageToken);

  const res = await fetch(url, { headers: { Authorization: `Bearer ${token}` } });
  if (!res.ok) {
    throw new Error(`listUsers failed: ${res.status} ${await res.text()}`);
  }
  const json = await res.json();
  return { users: json.users || [], nextPageToken: json.nextPageToken };
}
