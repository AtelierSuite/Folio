import {
  handleCreatePoll,
  handleDeletePoll,
  handleGetPoll,
  handleSubmitResponse,
  handleUpdatePoll,
  jsonResponse,
  purgeExpiredPolls,
} from "./api.ts";
import { DEFAULT_APP_STORE_URL, type Env } from "./env.ts";
import { renderHtmlPage } from "./html.ts";
import { FOLIO_ICON_SVG } from "./icon.ts";

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const { pathname } = url;
    const method = request.method.toUpperCase();
    const appStoreUrl = env.APP_STORE_URL || DEFAULT_APP_STORE_URL;

    if (method === "GET" && (pathname === "/favicon.svg" || pathname === "/favicon.ico")) {
      return new Response(FOLIO_ICON_SVG, {
        status: 200,
        headers: {
          "content-type": "image/svg+xml; charset=utf-8",
          "cache-control": "public, max-age=86400",
        },
      });
    }

    if (method === "GET" && (pathname === "/" || pathname === "/new")) {
      return renderHtmlPage({ mode: "create", appStoreUrl });
    }

    const pollPageMatch = /^\/p\/([0-9A-Za-z]{8,32})\/?$/.exec(pathname);
    if (method === "GET" && pollPageMatch) {
      return renderHtmlPage({ mode: "poll", pollId: pollPageMatch[1], appStoreUrl });
    }

    if (pathname === "/api/polls" && method === "POST") {
      return handleCreatePoll(request, env);
    }

    const pollApiMatch = /^\/api\/polls\/([0-9A-Za-z]{8,32})$/.exec(pathname);
    if (pollApiMatch) {
      const pollId = pollApiMatch[1];
      if (method === "GET") return handleGetPoll(pollId, request, env);
      if (method === "PATCH") return handleUpdatePoll(pollId, request, env);
      if (method === "DELETE") return handleDeletePoll(pollId, request, env);
      return jsonResponse({ error: "method_not_allowed" }, 405);
    }

    const responsesApiMatch = /^\/api\/polls\/([0-9A-Za-z]{8,32})\/responses$/.exec(pathname);
    if (responsesApiMatch && method === "POST") {
      return handleSubmitResponse(responsesApiMatch[1], request, env);
    }

    return jsonResponse({ error: "not_found" }, 404);
  },

  async scheduled(_controller: ScheduledController, env: Env): Promise<void> {
    await purgeExpiredPolls(env.DB);
  },
};
