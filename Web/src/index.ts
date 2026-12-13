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

function routeLabel(pathname: string): string {
  if (pathname === "/" || pathname === "/new") return pathname;
  if (pathname === "/favicon.svg" || pathname === "/favicon.ico") return "/favicon";
  if (pathname === "/.well-known/apple-app-site-association" || pathname === "/apple-app-site-association") {
    return "/.well-known/apple-app-site-association";
  }
  if (pathname === "/api/polls") return "/api/polls";
  if (/^\/p\/[0-9A-Za-z]{8,32}\/?$/.test(pathname)) return "/p/:id";
  if (/^\/api\/polls\/[0-9A-Za-z]{8,32}$/.test(pathname)) return "/api/polls/:id";
  if (/^\/api\/polls\/[0-9A-Za-z]{8,32}\/responses$/.test(pathname)) return "/api/polls/:id/responses";
  return "/other";
}

function logEvent(payload: Record<string, string | number | boolean>): void {
  console.log(JSON.stringify(payload));
}

async function routeRequest(request: Request, env: Env): Promise<Response> {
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

  if (
    method === "GET" &&
    (pathname === "/.well-known/apple-app-site-association" || pathname === "/apple-app-site-association")
  ) {
    return new Response(
      JSON.stringify({
        applinks: {
          details: [
            {
              appIDs: ["YYM4Z6MU8F.com.tsubuzaki.Folio"],
              components: [{ "/": "/p/*" }],
            },
          ],
        },
      }),
      {
        status: 200,
        headers: {
          "content-type": "application/json; charset=utf-8",
          "cache-control": "public, max-age=3600",
        },
      }
    );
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
    return jsonResponse({ e: "method_not_allowed" }, 405);
  }

  const responsesApiMatch = /^\/api\/polls\/([0-9A-Za-z]{8,32})\/responses$/.exec(pathname);
  if (responsesApiMatch && method === "POST") {
    return handleSubmitResponse(responsesApiMatch[1], request, env);
  }

  return jsonResponse({ e: "not_found" }, 404);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const startedAt = Date.now();
    const method = request.method.toUpperCase();
    const route = routeLabel(new URL(request.url).pathname);

    try {
      const response = await routeRequest(request, env);
      logEvent({
        event: "http_request",
        method,
        route,
        status: response.status,
        durationMs: Date.now() - startedAt,
      });
      return response;
    } catch (error) {
      logEvent({
        event: "http_error",
        method,
        route,
        status: 500,
        durationMs: Date.now() - startedAt,
        errorName: error instanceof Error ? error.name : "UnknownError",
      });
      return jsonResponse({ e: "internal_error" }, 500);
    }
  },

  async scheduled(_controller: ScheduledController, env: Env): Promise<void> {
    const startedAt = Date.now();
    try {
      const deletedPolls = await purgeExpiredPolls(env.DB);
      logEvent({
        event: "cron_purge",
        deletedPolls,
        durationMs: Date.now() - startedAt,
      });
    } catch (error) {
      logEvent({
        event: "cron_purge_error",
        durationMs: Date.now() - startedAt,
        errorName: error instanceof Error ? error.name : "UnknownError",
      });
      throw error;
    }
  },
};
