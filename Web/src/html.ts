import { CLIENT_SCRIPT } from "./client.ts";
import { KTGK_STYLES } from "./styles.ts";

function escapeAttr(value: string): string {
  return value.replace(/[&<>"']/g, (char) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[char] ?? char
  );
}

export function renderHtmlPage(options: {
  mode: "create" | "poll";
  pollId?: string;
  appStoreUrl: string;
}): Response {
  const html = `<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="dark light">
<meta name="referrer" content="no-referrer">
<meta property="og:title" content="Atelier Folio">
<meta property="og:description" content="End-to-end encrypted schedule poll">
<link rel="icon" type="image/svg+xml" href="/favicon.svg">
<title>Atelier Folio</title>
<style>${KTGK_STYLES}</style>
</head>
<body data-mode="${options.mode}" data-poll-id="${escapeAttr(options.pollId ?? "")}" data-app-store-url="${escapeAttr(options.appStoreUrl)}">
<main class="page" id="app"></main>
<script>${CLIENT_SCRIPT}</script>
</body>
</html>`;

  return new Response(html, {
    status: 200,
    headers: {
      "content-type": "text/html; charset=utf-8",
      "cache-control": "public, max-age=300",
      "content-security-policy":
        "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; base-uri 'none'; form-action 'none'",
      "x-content-type-options": "nosniff",
      "referrer-policy": "no-referrer",
    },
  });
}
