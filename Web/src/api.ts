import { LIMITS, type Env } from "./env.ts";

const BASE62 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
const POLL_ID_PATTERN = /^[0-9A-Za-z]{8,32}$/;

interface PollRow {
  id: string;
  host_token_hash: string;
  ciphertext: string;
  expires_at: number;
  updated_at: number;
}

interface ResponseRow {
  id: string;
  ciphertext: string;
  updated_at: number;
}

export function jsonResponse(body: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
      ...extraHeaders,
    },
  });
}

export function randomBase62(length: number): string {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  let output = "";
  for (let index = 0; index < length; index += 1) {
    output += BASE62[bytes[index] % BASE62.length];
  }
  return output;
}

export async function sha256Hex(value: string): Promise<string> {
  const encoded = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", encoded);
  return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

function timingSafeEqual(first: string, second: string): boolean {
  if (first.length !== second.length) {
    return false;
  }
  let diff = 0;
  for (let index = 0; index < first.length; index += 1) {
    diff |= first.charCodeAt(index) ^ second.charCodeAt(index);
  }
  return diff === 0;
}

function clampExpiry(requested: unknown, nowSeconds: number): number {
  const fallback = nowSeconds + LIMITS.defaultTtlSeconds;
  if (typeof requested !== "number" || !Number.isFinite(requested)) {
    return fallback;
  }
  const minExpiry = nowSeconds + LIMITS.minTtlSeconds;
  const maxExpiry = nowSeconds + LIMITS.maxTtlSeconds;
  return Math.min(Math.max(Math.floor(requested), minExpiry), maxExpiry);
}

function bearerToken(request: Request): string | null {
  const header = request.headers.get("authorization");
  if (!header) {
    return null;
  }
  const match = /^Bearer\s+(\S+)$/i.exec(header.trim());
  return match ? match[1] : null;
}

export async function handleCreatePoll(request: Request, env: Env, nowSeconds = Math.floor(Date.now() / 1000)): Promise<Response> {
  let payload: Record<string, unknown>;
  try {
    payload = (await request.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "invalid_json" }, 400);
  }

  const ciphertext = payload.ciphertext;
  const hostToken = payload.hostToken;
  if (typeof ciphertext !== "string" || ciphertext.length === 0 || ciphertext.length > LIMITS.maxPollCiphertextChars) {
    return jsonResponse({ error: "invalid_ciphertext" }, 400);
  }
  if (typeof hostToken !== "string" || hostToken.length < 16 || hostToken.length > 256) {
    return jsonResponse({ error: "invalid_host_token" }, 400);
  }

  const pollId = randomBase62(LIMITS.pollIdLength);
  const hostTokenHash = await sha256Hex(hostToken);
  const expiresAt = clampExpiry(payload.expiresAt, nowSeconds);

  await env.DB.prepare(
    "INSERT INTO polls (id, host_token_hash, ciphertext, expires_at, updated_at) VALUES (?, ?, ?, ?, ?)"
  )
    .bind(pollId, hostTokenHash, ciphertext, expiresAt, nowSeconds)
    .run();

  return jsonResponse({ id: pollId, expiresAt, updatedAt: nowSeconds }, 201);
}

export async function handleGetPoll(
  pollId: string,
  request: Request,
  env: Env,
  nowSeconds = Math.floor(Date.now() / 1000)
): Promise<Response> {
  if (!POLL_ID_PATTERN.test(pollId)) {
    return jsonResponse({ error: "not_found" }, 404);
  }

  const poll = await env.DB.prepare(
    "SELECT id, host_token_hash, ciphertext, expires_at, updated_at FROM polls WHERE id = ?"
  )
    .bind(pollId)
    .first<PollRow>();

  if (!poll) {
    return jsonResponse({ error: "not_found" }, 404);
  }
  if (poll.expires_at <= nowSeconds) {
    return jsonResponse({ error: "expired", expiresAt: poll.expires_at }, 410);
  }

  const responsesResult = await env.DB.prepare(
    "SELECT id, ciphertext, updated_at FROM responses WHERE poll_id = ? ORDER BY updated_at ASC"
  )
    .bind(pollId)
    .all<ResponseRow>();

  const responses = responsesResult.results ?? [];
  const latestResponseUpdate = responses.reduce((max, row) => Math.max(max, row.updated_at), 0);
  const etag = `W/"${poll.updated_at}-${responses.length}-${latestResponseUpdate}"`;

  if (request.headers.get("if-none-match") === etag) {
    return new Response(null, { status: 304, headers: { etag, "cache-control": "no-cache" } });
  }

  return jsonResponse(
    {
      id: poll.id,
      ciphertext: poll.ciphertext,
      expiresAt: poll.expires_at,
      updatedAt: poll.updated_at,
      responses: responses.map((row) => ({
        id: row.id,
        ciphertext: row.ciphertext,
        updatedAt: row.updated_at,
      })),
    },
    200,
    { etag, "cache-control": "no-cache" }
  );
}

export async function handleSubmitResponse(
  pollId: string,
  request: Request,
  env: Env,
  nowSeconds = Math.floor(Date.now() / 1000)
): Promise<Response> {
  if (!POLL_ID_PATTERN.test(pollId)) {
    return jsonResponse({ error: "not_found" }, 404);
  }

  let payload: Record<string, unknown>;
  try {
    payload = (await request.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "invalid_json" }, 400);
  }

  const ciphertext = payload.ciphertext;
  const voterToken = payload.voterToken;
  if (typeof ciphertext !== "string" || ciphertext.length === 0 || ciphertext.length > LIMITS.maxResponseCiphertextChars) {
    return jsonResponse({ error: "invalid_ciphertext" }, 400);
  }
  if (typeof voterToken !== "string" || voterToken.length < 16 || voterToken.length > 256) {
    return jsonResponse({ error: "invalid_voter_token" }, 400);
  }

  const poll = await env.DB.prepare("SELECT id, expires_at FROM polls WHERE id = ?")
    .bind(pollId)
    .first<{ id: string; expires_at: number }>();

  if (!poll) {
    return jsonResponse({ error: "not_found" }, 404);
  }
  if (poll.expires_at <= nowSeconds) {
    return jsonResponse({ error: "expired", expiresAt: poll.expires_at }, 410);
  }

  const voterTokenHash = await sha256Hex(voterToken);
  const existing = await env.DB.prepare(
    "SELECT id FROM responses WHERE poll_id = ? AND voter_token_hash = ?"
  )
    .bind(pollId, voterTokenHash)
    .first<{ id: string }>();

  if (existing) {
    await env.DB.batch([
      env.DB.prepare("UPDATE responses SET ciphertext = ?, updated_at = ? WHERE id = ?")
        .bind(ciphertext, nowSeconds, existing.id),
      env.DB.prepare("UPDATE polls SET updated_at = ? WHERE id = ?")
        .bind(nowSeconds, pollId),
    ]);
    return jsonResponse({ id: existing.id, updatedAt: nowSeconds }, 200);
  }

  const countRow = await env.DB.prepare("SELECT COUNT(*) as total FROM responses WHERE poll_id = ?")
    .bind(pollId)
    .first<{ total: number }>();

  if ((countRow?.total ?? 0) >= LIMITS.maxResponsesPerPoll) {
    return jsonResponse({ error: "response_limit_reached" }, 409);
  }

  const responseId = randomBase62(12);
  await env.DB.batch([
    env.DB.prepare(
      "INSERT INTO responses (id, poll_id, voter_token_hash, ciphertext, updated_at) VALUES (?, ?, ?, ?, ?)"
    ).bind(responseId, pollId, voterTokenHash, ciphertext, nowSeconds),
    env.DB.prepare("UPDATE polls SET updated_at = ? WHERE id = ?")
      .bind(nowSeconds, pollId),
  ]);

  return jsonResponse({ id: responseId, updatedAt: nowSeconds }, 201);
}

export async function handleUpdatePoll(
  pollId: string,
  request: Request,
  env: Env,
  nowSeconds = Math.floor(Date.now() / 1000)
): Promise<Response> {
  if (!POLL_ID_PATTERN.test(pollId)) {
    return jsonResponse({ error: "not_found" }, 404);
  }

  const token = bearerToken(request);
  if (!token) {
    return jsonResponse({ error: "unauthorized" }, 401);
  }

  const poll = await env.DB.prepare(
    "SELECT id, host_token_hash, ciphertext, expires_at, updated_at FROM polls WHERE id = ?"
  )
    .bind(pollId)
    .first<PollRow>();

  if (!poll) {
    return jsonResponse({ error: "not_found" }, 404);
  }

  const tokenHash = await sha256Hex(token);
  if (!timingSafeEqual(tokenHash, poll.host_token_hash)) {
    return jsonResponse({ error: "forbidden" }, 403);
  }

  let payload: Record<string, unknown>;
  try {
    payload = (await request.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "invalid_json" }, 400);
  }

  let nextCiphertext = poll.ciphertext;
  if (payload.ciphertext !== undefined) {
    if (
      typeof payload.ciphertext !== "string" ||
      payload.ciphertext.length === 0 ||
      payload.ciphertext.length > LIMITS.maxPollCiphertextChars
    ) {
      return jsonResponse({ error: "invalid_ciphertext" }, 400);
    }
    nextCiphertext = payload.ciphertext;
  }

  const nextExpiresAt =
    payload.expiresAt !== undefined ? clampExpiry(payload.expiresAt, nowSeconds) : poll.expires_at;

  await env.DB.prepare("UPDATE polls SET ciphertext = ?, expires_at = ?, updated_at = ? WHERE id = ?")
    .bind(nextCiphertext, nextExpiresAt, nowSeconds, pollId)
    .run();

  return jsonResponse({ id: pollId, expiresAt: nextExpiresAt, updatedAt: nowSeconds }, 200);
}

export async function handleDeletePoll(pollId: string, request: Request, env: Env): Promise<Response> {
  if (!POLL_ID_PATTERN.test(pollId)) {
    return jsonResponse({ error: "not_found" }, 404);
  }

  const token = bearerToken(request);
  if (!token) {
    return jsonResponse({ error: "unauthorized" }, 401);
  }

  const poll = await env.DB.prepare("SELECT id, host_token_hash FROM polls WHERE id = ?")
    .bind(pollId)
    .first<{ id: string; host_token_hash: string }>();

  if (!poll) {
    return jsonResponse({ error: "not_found" }, 404);
  }

  const tokenHash = await sha256Hex(token);
  if (!timingSafeEqual(tokenHash, poll.host_token_hash)) {
    return jsonResponse({ error: "forbidden" }, 403);
  }

  await env.DB.prepare("DELETE FROM polls WHERE id = ?").bind(pollId).run();
  return new Response(null, { status: 204 });
}

export async function purgeExpiredPolls(db: D1Database, nowSeconds = Math.floor(Date.now() / 1000)): Promise<number> {
  const result = await db.prepare("DELETE FROM polls WHERE expires_at <= ?").bind(nowSeconds).run();
  return result.meta?.changes ?? 0;
}
