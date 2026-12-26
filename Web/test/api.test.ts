import assert from "node:assert/strict";
import test from "node:test";
import {
  handleCreatePoll,
  handleDeletePoll,
  handleGetPoll,
  handleSubmitResponse,
  handleUpdatePoll,
  purgeExpiredPolls,
} from "../src/api.ts";
import worker from "../src/index.ts";
import type { Env } from "../src/env.ts";

interface StoredPoll {
  id: string;
  host_token_hash: string;
  ciphertext: string;
  expires_at: number;
  updated_at: number;
}

interface StoredResponse {
  id: string;
  poll_id: string;
  voter_token_hash: string;
  ciphertext: string;
  updated_at: number;
}

function createFakeD1(): { db: D1Database; polls: Map<string, StoredPoll>; responses: Map<string, StoredResponse> } {
  const polls = new Map<string, StoredPoll>();
  const responses = new Map<string, StoredResponse>();

  function execute(sql: string, params: unknown[]): { rows: unknown[] } {
    if (sql.startsWith("INSERT INTO polls")) {
      const [id, host_token_hash, ciphertext, expires_at, updated_at] = params as [
        string,
        string,
        string,
        number,
        number,
      ];
      polls.set(id, { id, host_token_hash, ciphertext, expires_at, updated_at });
      return { rows: [] };
    }
    if (sql.startsWith("SELECT id, host_token_hash, ciphertext, expires_at, updated_at FROM polls WHERE id = ?")) {
      const poll = polls.get(params[0] as string);
      return { rows: poll ? [poll] : [] };
    }
    if (sql.startsWith("SELECT id, expires_at FROM polls WHERE id = ?")) {
      const poll = polls.get(params[0] as string);
      return { rows: poll ? [{ id: poll.id, expires_at: poll.expires_at }] : [] };
    }
    if (sql.startsWith("SELECT id, host_token_hash FROM polls WHERE id = ?")) {
      const poll = polls.get(params[0] as string);
      return { rows: poll ? [{ id: poll.id, host_token_hash: poll.host_token_hash }] : [] };
    }
    if (sql.startsWith("SELECT id, ciphertext, updated_at FROM responses WHERE poll_id = ?")) {
      const pollId = params[0] as string;
      const matched = Array.from(responses.values())
        .filter((r) => r.poll_id === pollId)
        .sort((a, b) => a.updated_at - b.updated_at);
      return { rows: matched };
    }
    if (sql.startsWith("SELECT id FROM responses WHERE poll_id = ? AND voter_token_hash = ?")) {
      const [pollId, hash] = params as [string, string];
      const found = Array.from(responses.values()).find((r) => r.poll_id === pollId && r.voter_token_hash === hash);
      return { rows: found ? [{ id: found.id }] : [] };
    }
    if (sql.startsWith("SELECT COUNT(*) as total FROM responses WHERE poll_id = ?")) {
      const pollId = params[0] as string;
      const total = Array.from(responses.values()).filter((r) => r.poll_id === pollId).length;
      return { rows: [{ total }] };
    }
    if (sql.startsWith("INSERT INTO responses")) {
      const [id, poll_id, voter_token_hash, ciphertext, updated_at] = params as [
        string,
        string,
        string,
        string,
        number,
      ];
      responses.set(id, { id, poll_id, voter_token_hash, ciphertext, updated_at });
      return { rows: [] };
    }
    if (sql.startsWith("UPDATE responses SET ciphertext = ?, updated_at = ? WHERE id = ?")) {
      const [ciphertext, updated_at, id] = params as [string, number, string];
      const row = responses.get(id);
      if (row) {
        row.ciphertext = ciphertext;
        row.updated_at = updated_at;
      }
      return { rows: [] };
    }
    if (sql.startsWith("UPDATE polls SET updated_at = ? WHERE id = ?")) {
      const [updated_at, id] = params as [number, string];
      const poll = polls.get(id);
      if (poll) poll.updated_at = updated_at;
      return { rows: [] };
    }
    if (sql.startsWith("UPDATE polls SET ciphertext = ?, expires_at = ?, updated_at = ? WHERE id = ?")) {
      const [ciphertext, expires_at, updated_at, id] = params as [string, number, number, string];
      const poll = polls.get(id);
      if (poll) {
        poll.ciphertext = ciphertext;
        poll.expires_at = expires_at;
        poll.updated_at = updated_at;
      }
      return { rows: [] };
    }
    if (sql.startsWith("DELETE FROM polls WHERE id = ?")) {
      const id = params[0] as string;
      polls.delete(id);
      for (const [respId, resp] of responses) {
        if (resp.poll_id === id) responses.delete(respId);
      }
      return { rows: [] };
    }
    if (sql.startsWith("DELETE FROM polls WHERE expires_at <= ?")) {
      const cutoff = params[0] as number;
      for (const [id, poll] of polls) {
        if (poll.expires_at <= cutoff) {
          polls.delete(id);
          for (const [respId, resp] of responses) {
            if (resp.poll_id === id) responses.delete(respId);
          }
        }
      }
      return { rows: [] };
    }
    throw new Error(`Unhandled SQL in fake D1: ${sql}`);
  }

  function makeStatement(sql: string, bound: unknown[] = []): D1PreparedStatement {
    const stmt = {
      bind(...values: unknown[]) {
        return makeStatement(sql, values);
      },
      async first<T>() {
        const { rows } = execute(sql, bound);
        return (rows[0] as T) ?? null;
      },
      async all<T>() {
        const { rows } = execute(sql, bound);
        return { results: rows as T[], success: true, meta: {} };
      },
      async run() {
        execute(sql, bound);
        return { success: true, meta: {}, results: [] };
      },
      _sql: sql,
      _bound: bound,
    };
    return stmt as unknown as D1PreparedStatement;
  }

  const db = {
    prepare(sql: string) {
      return makeStatement(sql);
    },
    async batch(statements: D1PreparedStatement[]) {
      const results = [];
      for (const stmt of statements) {
        results.push(await stmt.run());
      }
      return results;
    },
  } as unknown as D1Database;

  return { db, polls, responses };
}

test("poll lifecycle: create, get with ETag, vote upsert, confirm, expiry, purge", async () => {
  const { db, polls, responses } = createFakeD1();
  const env: Env = { DB: db };
  const now = 1_800_000_000;
  const hostToken = "host-secret-token-1234567890";
  const voterToken = "voter-secret-token-1234567890";

  const createRes = await handleCreatePoll(
    new Request("https://poll.example/api/polls", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        ciphertext: "v1.encrypted-poll-payload",
        hostToken,
        expiresAt: now + 7200,
      }),
    }),
    env,
    now
  );
  assert.equal(createRes.status, 201);
  const created = (await createRes.json()) as { id: string; ex: number };
  assert.equal(created.ex, now + 7200);
  assert.equal(polls.size, 1);

  const getRes = await handleGetPoll(created.id, new Request(`https://poll.example/api/polls/${created.id}`), env, now);
  assert.equal(getRes.status, 200);
  const etag = getRes.headers.get("etag");
  assert.ok(etag);
  const body = (await getRes.json()) as { ct: string; rs: unknown[] };
  assert.equal(body.ct, "v1.encrypted-poll-payload");
  assert.equal(body.rs.length, 0);

  const notModified = await handleGetPoll(
    created.id,
    new Request(`https://poll.example/api/polls/${created.id}`, { headers: { "if-none-match": etag } }),
    env,
    now
  );
  assert.equal(notModified.status, 304);

  const vote1 = await handleSubmitResponse(
    created.id,
    new Request(`https://poll.example/api/polls/${created.id}/responses`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ ciphertext: "v1.vote-1", voterToken }),
    }),
    env,
    now + 10
  );
  assert.equal(vote1.status, 201);
  assert.equal(responses.size, 1);

  const voteUpdate = await handleSubmitResponse(
    created.id,
    new Request(`https://poll.example/api/polls/${created.id}/responses`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ ciphertext: "v1.vote-1-updated", voterToken }),
    }),
    env,
    now + 20
  );
  assert.equal(voteUpdate.status, 200);
  assert.equal(responses.size, 1);

  const forbidden = await handleUpdatePoll(
    created.id,
    new Request(`https://poll.example/api/polls/${created.id}`, {
      method: "PATCH",
      headers: { "content-type": "application/json", authorization: "Bearer wrong-token-000000000" },
      body: JSON.stringify({ ciphertext: "v1.confirmed" }),
    }),
    env,
    now + 30
  );
  assert.equal(forbidden.status, 403);

  const confirmed = await handleUpdatePoll(
    created.id,
    new Request(`https://poll.example/api/polls/${created.id}`, {
      method: "PATCH",
      headers: { "content-type": "application/json", authorization: `Bearer ${hostToken}` },
      body: JSON.stringify({ ciphertext: "v1.confirmed", expiresAt: now + 3630 }),
    }),
    env,
    now + 30
  );
  assert.equal(confirmed.status, 200);

  const expiredGet = await handleGetPoll(
    created.id,
    new Request(`https://poll.example/api/polls/${created.id}`),
    env,
    now + 4000
  );
  assert.equal(expiredGet.status, 410);

  await purgeExpiredPolls(db, now + 4000);
  assert.equal(polls.size, 0);
  assert.equal(responses.size, 0);
});

test("delete requires valid host token and cascades", async () => {
  const { db, polls } = createFakeD1();
  const env: Env = { DB: db };
  const now = 1_800_000_000;
  const hostToken = "host-secret-token-delete-12345";

  const createRes = await handleCreatePoll(
    new Request("https://poll.example/api/polls", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ ciphertext: "v1.abc", hostToken }),
    }),
    env,
    now
  );
  const { id } = (await createRes.json()) as { id: string };

  const unauth = await handleDeletePoll(id, new Request(`https://poll.example/api/polls/${id}`, { method: "DELETE" }), env);
  assert.equal(unauth.status, 401);

  const deleted = await handleDeletePoll(
    id,
    new Request(`https://poll.example/api/polls/${id}`, {
      method: "DELETE",
      headers: { authorization: `Bearer ${hostToken}` },
    }),
    env
  );
  assert.equal(deleted.status, 204);
  assert.equal(polls.size, 0);
});

test("worker serves Atelier Folio favicon and create/poll HTML pages", async () => {
  const { db } = createFakeD1();
  const env: Env = { DB: db, APP_STORE_URL: "https://apps.apple.com/app/id000000" };

  const favicon = await worker.fetch(new Request("https://poll.example/favicon.svg"), env);
  assert.equal(favicon.status, 200);
  assert.equal(favicon.headers.get("content-type"), "image/svg+xml; charset=utf-8");
  assert.ok((await favicon.text()).includes("#a63656"));

  const createPage = await worker.fetch(new Request("https://poll.example/"), env);
  assert.equal(createPage.status, 200);
  const createHtml = await createPage.text();
  assert.ok(createHtml.includes('data-mode="create"'));
  assert.ok(createHtml.includes("https://apps.apple.com/app/id000000"));

  const pollPage = await worker.fetch(new Request("https://poll.example/p/AbCd1234EfGh"), env);
  assert.equal(pollPage.status, 200);
  const pollHtml = await pollPage.text();
  assert.ok(pollHtml.includes('data-mode="poll"'));
  assert.ok(pollHtml.includes('data-poll-id="AbCd1234EfGh"'));
});

test("polls for dates months away keep the requested expiry", async () => {
  const { db } = createFakeD1();
  const now = 1_800_000_000;
  const expiresAt = now + 130 * 24 * 60 * 60;
  const created = await handleCreatePoll(
    new Request("https://poll.example/api/polls", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ ciphertext: "v1.poll", hostToken: "host-secret-token-1234567890", expiresAt }),
    }),
    { DB: db },
    now
  );
  assert.equal(((await created.json()) as { ex: number }).ex, expiresAt);
});
