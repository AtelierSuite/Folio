import assert from "node:assert/strict";
import test from "node:test";
import vm from "node:vm";
import { CLIENT_SCRIPT } from "../src/client.ts";

const KEY_BYTES = new Uint8Array(16).fill(7);
const POLL_ID = "AbCd1234EfGh";

interface FakeElement {
  innerHTML: string;
  dataset: Record<string, string>;
  addEventListener(type: string, handler: (event: unknown) => unknown): void;
  click(): unknown;
}

function createElement(dataset: Record<string, string> = {}): FakeElement {
  const handlers: Record<string, (event: unknown) => unknown> = {};
  return {
    innerHTML: "",
    dataset,
    addEventListener(type, handler) {
      handlers[type] = handler;
    },
    click() {
      return handlers.click?.({ target: this });
    },
  };
}

async function encrypt(value: unknown): Promise<string> {
  const key = await crypto.subtle.importKey("raw", KEY_BYTES, { name: "AES-GCM" }, false, ["encrypt"]);
  const nonce = crypto.getRandomValues(new Uint8Array(12));
  const body = await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, key, new TextEncoder().encode(JSON.stringify(value)));
  return "v1." + Buffer.concat([nonce, new Uint8Array(body)]).toString("base64url");
}

async function pollBody(responses: unknown[] = []): Promise<Record<string, unknown>> {
  const poll = {
    v: 1,
    title: "Lunch & <Talk>",
    location: null,
    duration: 3600,
    options: [{ id: "o1", start: 1_800_000_000 }, { id: "o2", start: 1_800_090_000 }],
    confirmedOptionId: null,
  };
  const rows = [];
  for (const [index, response] of responses.entries()) {
    rows.push({ id: `r${index}`, ct: await encrypt(response), up: 1 });
  }
  return { id: POLL_ID, ct: await encrypt(poll), ex: 1_800_000_000, up: 1, rs: rows };
}

async function openPoll(
  fetchStub: (url: string, init?: RequestInit) => Promise<Response>,
  storage: Record<string, string> = {}
): Promise<{ root: FakeElement; element: (id: string) => FakeElement; confirmButtons: FakeElement[] }> {
  const root = createElement();
  const elements: Record<string, FakeElement> = { app: root };
  const element = (id: string) => (elements[id] ??= createElement());
  const confirmButtons = [createElement({ confirmId: "o1" })];
  const document = {
    title: "",
    documentElement: { lang: "" },
    body: { dataset: { mode: "poll", pollId: POLL_ID } },
    getElementById: element,
  };
  Object.assign(root, {
    querySelectorAll: (selector: string) => (selector.includes("data-confirm-id") ? confirmButtons : []),
  });
  vm.runInNewContext(CLIENT_SCRIPT, {
    document,
    navigator: { language: "en" },
    location: { hash: `#${Buffer.from(KEY_BYTES).toString("base64url")}` },
    localStorage: { getItem: (key: string) => storage[key] ?? null, setItem: () => {} },
    confirm: () => true,
    fetch: fetchStub,
    crypto, atob, btoa, TextEncoder, TextDecoder, Uint8Array, Intl,
  });
  await waitForContent(root, "");
  return { root, element, confirmButtons };
}

async function waitForContent(root: FakeElement, previous: string): Promise<void> {
  for (let attempt = 0; attempt < 200 && root.innerHTML === previous; attempt += 1) {
    await new Promise((resolve) => setTimeout(resolve, 5));
  }
}

test("poll page ignores unknown answer values and escapes text", async () => {
  const body = await pollBody([
    { name: "Aki <b>", answers: { o1: "yes", o2: "<i>other</i>" } },
    { name: { unexpected: true }, answers: { o1: "maybe", o2: 3 } },
    { name: "Mio", answers: null },
  ]);
  const { root } = await openPoll(async () => Response.json(body));

  assert.ok(root.innerHTML.includes("Lunch &amp; &lt;Talk&gt;"));
  assert.ok(root.innerHTML.includes("Aki &lt;b&gt;"));
  assert.ok(root.innerHTML.includes("<td>Guest</td>"));
  assert.ok(!root.innerHTML.includes("other"));
  const markClasses = Array.from(root.innerHTML.matchAll(/<td class="([^"]*)"/g), (match) => match[1]);
  assert.deepEqual(markClasses, ["mark-yes", "mark-no", "mark-maybe", "mark-no", "mark-no", "mark-no"]);
});

test("poll page reports a load failure without calling the poll missing", async () => {
  const offline = await openPoll(async () => { throw new TypeError("offline"); });
  assert.ok(offline.root.innerHTML.includes("Could not load this poll."));

  const serverError = await openPoll(async () => new Response(null, { status: 500 }));
  assert.ok(serverError.root.innerHTML.includes("Could not load this poll."));

  const missing = await openPoll(async () => new Response(null, { status: 404 }));
  assert.ok(missing.root.innerHTML.includes("Event not found."));
});

test("host actions show an error when they fail", async () => {
  const body = await pollBody();
  const storage = { [`folio-poll-host-${POLL_ID}`]: "host-secret-token-1234567890" };
  const failingWrites = async (_url: string, init?: RequestInit) => {
    if (init?.method === "PATCH") return new Response(null, { status: 500 });
    if (init?.method === "DELETE") throw new TypeError("offline");
    return Response.json(body);
  };

  const confirming = await openPoll(failingWrites, storage);
  assert.ok(!confirming.root.innerHTML.includes("Something went wrong."));
  await confirming.confirmButtons[0].click();
  assert.ok(confirming.root.innerHTML.includes("Something went wrong."));

  const deleting = await openPoll(failingWrites, storage);
  await deleting.element("delete-btn").click();
  assert.ok(deleting.root.innerHTML.includes("Something went wrong."));
});
