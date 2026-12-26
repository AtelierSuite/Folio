export const CLIENT_SCRIPT = `
(() => {
  const isJa = (navigator.language || "ja").toLowerCase().startsWith("ja");
  document.documentElement.lang = isJa ? "ja" : "en";

  const T = isJa
    ? {
        createTitle: "日程調整",
        createBtn: "作成",
        creating: "作成中...",
        titleLabel: "タイトル",
        titlePlaceholder: "ケイちゃんの誕生日パーティー",
        locationLabel: "場所",
        optional: "任意",
        locationPlaceholder: "渋谷",
        durationLabel: "所要時間",
        expiryLabel: "有効期限",
        expiryAfterDays: d => \`最終候補日の\${d}日後\`,
        optionsLabel: "候補日",
        addOption: "+ 候補を追加",
        removeOption: "削除",
        minOptionsError: "候補日を2つ以上入力してください。",
        titleRequiredError: "タイトルを入力してください。",
        sendBtn: "送信",
        updateBtn: "更新",
        sending: "送信中...",
        nameLabel: "名前",
        namePlaceholder: "名前",
        nameRequiredError: "名前を入力してください。",
        tzHint: "時刻はご利用の端末のタイムゾーンで表示されます。",
        responsesLabel: "回答",
        count: n => \`\${n}件\`,
        total: "合計",
        marks: { yes: "◯", maybe: "△", no: "×" },
        num: i => String(i + 1),
        duration: s => s < 3600 ? \`\${s / 60}分\` : s % 3600 === 0 ? \`\${s / 3600}時間\` : \`\${Math.floor(s / 3600)}時間\${(s % 3600) / 60}分\`,
        metaDuration: "所要時間",
        metaLocation: "場所",
        metaExpires: "有効期限",
        copyLink: "リンクをコピー",
        copied: "コピーしました",
        openInFolio: "Atelier Folio で開く",
        addToCalendar: "カレンダーに追加 (.ics)",
        newPoll: "作成",
        getFolio: "Atelier Folio を入手",
        appStoreLabelHtml: "App Store<small>からダウンロード</small>",
        appStoreAria: "App Storeからダウンロード",
        saved: "回答を保存しました。後から変更できます。",
        notFound: "イベントが見つかりませんでした。",
        confirmedLabel: "日時",
        hostSection: "主催者操作",
        confirmBtn: "確定",
        deletePoll: "日程調整を削除",
        deleteConfirm: "この日程調整を削除しますか？",
        deleted: "日程調整を削除しました。",
        loadError: "読み込みに失敗しました。",
        actionError: "処理に失敗しました。もう一度お試しください。"
      }
    : {
        createTitle: "Schedule Poll",
        createBtn: "Create",
        creating: "Creating...",
        titleLabel: "Title",
        titlePlaceholder: "Kei's Birthday Party",
        locationLabel: "Location",
        optional: "Optional",
        locationPlaceholder: "Shibuya",
        durationLabel: "Duration",
        expiryLabel: "Expires",
        expiryAfterDays: d => d === 1 ? "1 day after last option" : \`\${d} days after last option\`,
        optionsLabel: "Options",
        addOption: "+ Add Option",
        removeOption: "Remove",
        minOptionsError: "Add at least two options.",
        titleRequiredError: "Enter a title.",
        sendBtn: "Send",
        updateBtn: "Update",
        sending: "Sending...",
        nameLabel: "Name",
        namePlaceholder: "Name",
        nameRequiredError: "Enter your name.",
        tzHint: "Times are shown in your local time zone.",
        responsesLabel: "Responses",
        count: n => \`\${n}\`,
        total: "Yes",
        marks: { yes: "Yes", maybe: "Maybe", no: "No" },
        num: i => String(i + 1),
        duration: s => s < 3600 ? \`\${s / 60} min\` : s % 3600 === 0 ? \`\${s / 3600} hr\` : \`\${Math.floor(s / 3600)} hr \${(s % 3600) / 60} min\`,
        metaDuration: "Duration",
        metaLocation: "Location",
        metaExpires: "Expires",
        copyLink: "Copy Link",
        copied: "Copied",
        openInFolio: "Open in Atelier Folio",
        addToCalendar: "Add to Calendar (.ics)",
        newPoll: "Create",
        getFolio: "Get Atelier Folio",
        appStoreLabelHtml: "<small>Download on the</small>App Store",
        appStoreAria: "Download on the App Store",
        saved: "Saved. You can update your response anytime.",
        notFound: "Event not found.",
        confirmedLabel: "Date & Time",
        hostSection: "Host",
        confirmBtn: "Confirm",
        deletePoll: "Delete Poll",
        deleteConfirm: "Delete this poll?",
        deleted: "Poll deleted.",
        loadError: "Could not load this poll.",
        actionError: "Something went wrong. Please try again."
      };

  const appStoreUrl = document.body.dataset.appStoreUrl || "https://apps.apple.com/search?term=Atelier+Folio";
  const pageMode = document.body.dataset.mode || "create";
  const pollId = document.body.dataset.pollId || "";
  const root = document.getElementById("app");

  function esc(str) {
    return String(str).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  }

  function toBase64Url(bytes) {
    let bin = "";
    for (let i = 0; i < bytes.length; i += 1) bin += String.fromCharCode(bytes[i]);
    return btoa(bin).replace(/\\+/g, "-").replace(/\\//g, "_").replace(/=+$/, "");
  }

  function fromBase64Url(str) {
    const padded = str.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - (str.length % 4)) % 4);
    const bin = atob(padded);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i += 1) out[i] = bin.charCodeAt(i);
    return out;
  }

  function randomToken(bytes = 24) {
    const buf = new Uint8Array(bytes);
    crypto.getRandomValues(buf);
    return toBase64Url(buf);
  }

  async function importAesKey(keyStr) {
    const raw = fromBase64Url(keyStr);
    return crypto.subtle.importKey("raw", raw, { name: "AES-GCM" }, false, ["encrypt", "decrypt"]);
  }

  async function encryptJson(obj, cryptoKey) {
    const nonce = new Uint8Array(12);
    crypto.getRandomValues(nonce);
    const plaintext = new TextEncoder().encode(JSON.stringify(obj));
    const encrypted = new Uint8Array(await crypto.subtle.encrypt({ name: "AES-GCM", iv: nonce }, cryptoKey, plaintext));
    const combined = new Uint8Array(nonce.length + encrypted.length);
    combined.set(nonce, 0);
    combined.set(encrypted, nonce.length);
    return "v1." + toBase64Url(combined);
  }

  async function decryptJson(ciphertext, cryptoKey) {
    if (typeof ciphertext !== "string" || !ciphertext.startsWith("v1.")) {
      throw new Error("Unsupported ciphertext format");
    }
    const combined = fromBase64Url(ciphertext.slice(3));
    const nonce = combined.slice(0, 12);
    const body = combined.slice(12);
    const plain = await crypto.subtle.decrypt({ name: "AES-GCM", iv: nonce }, cryptoKey, body);
    return JSON.parse(new TextDecoder().decode(plain));
  }

  function toLocalInputValue(date) {
    const pad = n => String(n).padStart(2, "0");
    return \`\${date.getFullYear()}-\${pad(date.getMonth() + 1)}-\${pad(date.getDate())}T\${pad(date.getHours())}:\${pad(date.getMinutes())}\`;
  }

  function formatOptionDate(unixSec) {
    const d = new Date(unixSec * 1000);
    return new Intl.DateTimeFormat(isJa ? "ja-JP" : "en-US", {
      month: isJa ? "numeric" : "short",
      day: "numeric",
      weekday: "short"
    }).format(d);
  }

  function formatTimeRange(unixSec, durationSec) {
    const start = new Date(unixSec * 1000);
    const end = new Date((unixSec + durationSec) * 1000);
    const fmt = new Intl.DateTimeFormat(isJa ? "ja-JP" : "en-US", { hour: "numeric", minute: "2-digit" });
    return \`\${fmt.format(start)} – \${fmt.format(end)}\`;
  }

  function formatExpiryDate(unixSec) {
    const d = new Date(unixSec * 1000);
    return new Intl.DateTimeFormat(isJa ? "ja-JP" : "en-US", { month: "short", day: "numeric" }).format(d);
  }

  function downloadIcs(poll, option) {
    const fmtIcs = d => d.toISOString().replace(/[-:]/g, "").replace(/\\.\\d{3}Z$/, "Z");
    const escIcs = s => String(s || "").replace(/[\\\\;,]/g, m => "\\\\" + m).replace(/\\r\\n|\\r|\\n/g, "\\\\n");
    const start = new Date(option.start * 1000);
    const end = new Date((option.start + poll.duration) * 1000);
    const lines = [
      "BEGIN:VCALENDAR",
      "VERSION:2.0",
      "PRODID:-//Atelier Folio//Schedule Poll//EN",
      "BEGIN:VEVENT",
      \`UID:\${pollId}-\${escIcs(option.id)}@folio.poll\`,
      \`DTSTAMP:\${fmtIcs(new Date())}\`,
      \`DTSTART:\${fmtIcs(start)}\`,
      \`DTEND:\${fmtIcs(end)}\`,
      \`SUMMARY:\${escIcs(poll.title)}\`,
      poll.location ? \`LOCATION:\${escIcs(poll.location)}\` : "",
      \`URL:\${location.href}\`,
      "END:VEVENT",
      "END:VCALENDAR"
    ].filter(Boolean).join("\\r\\n");
    const blob = new Blob([lines], { type: "text/calendar;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const anchor = document.createElement("a");
    anchor.href = url;
    anchor.download = \`\${(poll.title || "event").replace(/[^\\w\\u3040-\\u30ff\\u4e00-\\u9faf-]+/g, "_")}.ics\`;
    document.body.appendChild(anchor);
    anchor.click();
    anchor.remove();
    URL.revokeObjectURL(url);
  }

  const MARK_SVGS = {
    yes: '<svg class="mark-icon" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="8" cy="8" r="5.25"/></svg>',
    maybe: '<svg class="mark-icon" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" aria-hidden="true"><path d="M8 2.75L13.5 12.75H2.5Z"/></svg>',
    no: '<svg class="mark-icon" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M3.75 3.75L12.25 12.25M12.25 3.75L3.75 12.25"/></svg>'
  };

  const ANSWER_VALUES = ["yes", "maybe", "no"];

  function parseAnswers(raw) {
    return Object.fromEntries(
      Object.entries(raw || {}).filter(([, value]) => ANSWER_VALUES.includes(value))
    );
  }

  function renderMark(val) {
    return isJa ? MARK_SVGS[val] : esc(T.marks[val]);
  }

  const APPLE_SVG = '<svg viewBox="9.9 8.7 17.9 21.8" aria-hidden="true"><path d="M24.76888,20.30068a4.94881,4.94881,0,0,1,2.35656-4.15206,5.06566,5.06566,0,0,0-3.99116-2.15768c-1.67924-.17626-3.30719,1.00483-4.1629,1.00483-.87227,0-2.18977-.98733-3.6085-.95814a5.31529,5.31529,0,0,0-4.47292,2.72787c-1.934,3.34842-.49141,8.26947,1.3612,10.97608.9269,1.32535,2.01018,2.8058,3.42763,2.7533,1.38706-.05753,1.9051-.88448,3.5794-.88448,1.65876,0,2.14479.88448,3.591.8511,1.48838-.02416,2.42613-1.33124,3.32051-2.66914a10.962,10.962,0,0,0,1.51842-3.09251A4.78205,4.78205,0,0,1,24.76888,20.30068Z"/><path d="M22.03725,12.21089a4.87248,4.87248,0,0,0,1.11452-3.49062,4.95746,4.95746,0,0,0-3.20758,1.65961,4.63634,4.63634,0,0,0-1.14371,3.36139A4.09905,4.09905,0,0,0,22.03725,12.21089Z"/></svg>';

  function renderFooter() {
    return \`
      <footer class="page-footer">
        <div class="page-footer-brand">
          <span>\${esc(T.getFolio)}</span>
        </div>
        <div class="page-footer-right">
          <a class="app-store-badge" href="\${esc(appStoreUrl)}" target="_blank" rel="noopener" aria-label="\${esc(T.appStoreAria)}">
            \${APPLE_SVG}
            <span class="app-store-badge-label">\${T.appStoreLabelHtml}</span>
          </a>
        </div>
      </footer>
    \`;
  }

  function renderCreatePage() {
    document.title = \`\${T.createTitle} | Atelier Folio\`;
    const now = new Date();
    now.setMinutes(0, 0, 0);
    const opt1 = new Date(now.getTime() + 24 * 3600 * 1000);
    opt1.setHours(19);
    const opt2 = new Date(opt1.getTime() + 24 * 3600 * 1000);
    const opt3 = new Date(opt2.getTime() + 24 * 3600 * 1000);

    let draftOptions = [toLocalInputValue(opt1), toLocalInputValue(opt2), toLocalInputValue(opt3)];
    let title = "";
    let locationText = "";
    let duration = 3600;
    let expiryDays = 7;
    let error = "";
    let busy = false;

    const durations = [1800, 3600, 5400, 7200, 10800, 14400];

    function canCreate() {
      if (busy || !title.trim()) return false;
      const valid = draftOptions
        .map(v => Math.floor(new Date(v).getTime() / 1000))
        .filter(n => Number.isFinite(n));
      return new Set(valid).size >= 2 && valid.length === draftOptions.length;
    }

    function syncCreateButton() {
      const btn = document.getElementById("create-btn");
      if (btn) btn.disabled = !canCreate();
    }

    function draw() {
      root.innerHTML = \`
        <div class="sheet">
          <div class="title-bar">
            <img class="app-icon" src="/favicon.svg" alt="Atelier Folio" width="28" height="28">
            <h1>\${esc(T.createTitle)}</h1>
            <button type="button" class="button button-small" id="create-btn" \${!canCreate() ? "disabled" : ""}>\${esc(busy ? T.creating : T.createBtn)}</button>
          </div>
          <div class="sheet-body">
            <div class="field">
              <label class="field-label" for="title-input">\${esc(T.titleLabel)}</label>
              <input id="title-input" class="input" type="text" value="\${esc(title)}" placeholder="\${esc(T.titlePlaceholder)}">
            </div>
            <div class="field">
              <label class="field-label" for="location-input">\${esc(T.locationLabel)} <span class="optional">\${esc(T.optional)}</span></label>
              <input id="location-input" class="input" type="text" value="\${esc(locationText)}" placeholder="\${esc(T.locationPlaceholder)}">
            </div>
            <div class="row-2">
              <div class="field">
                <label class="field-label" for="duration-select">\${esc(T.durationLabel)}</label>
                <select id="duration-select" class="select">
                  \${durations.map(s => \`<option value="\${s}" \${duration === s ? "selected" : ""}>\${esc(T.duration(s))}</option>\`).join("")}
                </select>
              </div>
              <div class="field">
                <label class="field-label" for="expiry-select">\${esc(T.expiryLabel)}</label>
                <select id="expiry-select" class="select">
                  \${[1, 7, 14, 30].map(d => \`<option value="\${d}" \${expiryDays === d ? "selected" : ""}>\${esc(T.expiryAfterDays(d))}</option>\`).join("")}
                </select>
              </div>
            </div>
            <div class="field">
              <div class="field-label">\${esc(T.optionsLabel)}</div>
              \${draftOptions.map((val, i) => \`
                <div class="draft-option-row">
                  <span class="option-num">\${esc(T.num(i))}</span>
                  <input class="input" type="datetime-local" data-opt-idx="\${i}" value="\${esc(val)}">
                  \${draftOptions.length > 2 ? \`<button type="button" class="icon-btn" data-remove-idx="\${i}" aria-label="\${esc(T.removeOption)}"><svg width="12" height="12" viewBox="0 0 12 12" fill="none" aria-hidden="true"><path d="M2.5 2.5L9.5 9.5M9.5 2.5L2.5 9.5" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/></svg></button>\` : ""}
                </div>
              \`).join("")}
              <button type="button" class="button button-small button-quiet" id="add-opt-btn">\${esc(T.addOption)}</button>
              \${error ? \`<p class="status-error">\${esc(error)}</p>\` : ""}
            </div>
          </div>
        </div>
        \${renderFooter()}
      \`;

      document.getElementById("title-input").addEventListener("input", e => { title = e.target.value; syncCreateButton(); });
      document.getElementById("location-input").addEventListener("input", e => { locationText = e.target.value; });
      document.getElementById("duration-select").addEventListener("change", e => { duration = Number(e.target.value); });
      document.getElementById("expiry-select").addEventListener("change", e => { expiryDays = Number(e.target.value); });
      root.querySelectorAll("input[data-opt-idx]").forEach(el => {
        el.addEventListener("change", e => { draftOptions[Number(el.dataset.optIdx)] = e.target.value; syncCreateButton(); });
        el.addEventListener("input", e => { draftOptions[Number(el.dataset.optIdx)] = e.target.value; syncCreateButton(); });
      });
      root.querySelectorAll("button[data-remove-idx]").forEach(el => {
        el.addEventListener("click", () => {
          draftOptions.splice(Number(el.dataset.removeIdx), 1);
          draw();
        });
      });
      document.getElementById("add-opt-btn").addEventListener("click", () => {
        const last = draftOptions[draftOptions.length - 1];
        const base = last ? new Date(last) : new Date();
        const next = new Date(base.getTime() + 24 * 3600 * 1000);
        draftOptions.push(toLocalInputValue(next));
        draw();
      });
      document.getElementById("create-btn").addEventListener("click", submitCreate);
    }

    async function submitCreate() {
      error = "";
      const cleanTitle = title.trim();
      if (!cleanTitle) { error = T.titleRequiredError; draw(); return; }
      const parsed = draftOptions
        .map(v => Math.floor(new Date(v).getTime() / 1000))
        .filter(n => Number.isFinite(n))
        .sort((a, b) => a - b);
      const unique = Array.from(new Set(parsed));
      if (unique.length < 2) { error = T.minOptionsError; draw(); return; }

      busy = true;
      draw();
      try {
        const keyBytes = new Uint8Array(16);
        crypto.getRandomValues(keyBytes);
        const keyStr = toBase64Url(keyBytes);
        const cryptoKey = await importAesKey(keyStr);
        const hostToken = randomToken(24);
        const options = unique.map((start, idx) => ({ id: \`o\${idx + 1}\`, start }));
        const payload = {
          v: 1,
          title: cleanTitle,
          location: locationText.trim() || null,
          duration,
          options,
          confirmedOptionId: null
        };
        const ciphertext = await encryptJson(payload, cryptoKey);
        const lastEnd = unique[unique.length - 1] + duration;
        const expiresAt = Math.max(lastEnd + expiryDays * 86400, Math.floor(Date.now() / 1000) + 86400);

        const res = await fetch("/api/polls", {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ ciphertext, hostToken, expiresAt })
        });
        if (!res.ok) throw new Error("create_failed");
        const created = await res.json();
        try { localStorage.setItem(\`folio-poll-host-\${created.id}\`, hostToken); } catch {}
        location.href = \`/p/\${created.id}#\${keyStr}\`;
      } catch {
        busy = false;
        error = T.loadError;
        draw();
      }
    }

    draw();
  }

  async function renderPollPage() {
    const keyStr = location.hash.replace(/^#/, "").trim();
    if (!keyStr) {
      renderMessage(T.notFound);
      return;
    }

    let cryptoKey;
    try {
      cryptoKey = await importAesKey(keyStr);
    } catch {
      renderMessage(T.notFound);
      return;
    }

    let pollData = null;
    let responses = [];
    let expiresAt = 0;
    let voterName = (() => { try { return localStorage.getItem("folio-poll-voter-name") || ""; } catch { return ""; } })();
    let draftAnswers = {};
    let statusMsg = "";
    let errorMsg = "";
    let hostErrorMsg = "";
    let saving = false;

    const hostToken = (() => { try { return localStorage.getItem(\`folio-poll-host-\${pollId}\`); } catch { return null; } })();
    let voterToken = (() => { try { return localStorage.getItem(\`folio-poll-voter-\${pollId}\`); } catch { return null; } })();
    let voterResponseId = (() => { try { return localStorage.getItem(\`folio-poll-response-\${pollId}\`); } catch { return null; } })();
    let hydratedFromMine = false;

    async function load() {
      const res = await fetch(\`/api/polls/\${encodeURIComponent(pollId)}\`, { cache: "no-store" });
      if (res.status === 410 || res.status === 404) { renderMessage(T.notFound); return; }
      if (!res.ok) throw new Error("load_failed");
      const json = await res.json();
      expiresAt = json.ex;
      try {
        pollData = await decryptJson(json.ct, cryptoKey);
        responses = [];
        for (const item of json.rs || []) {
          try {
            const dec = await decryptJson(item.ct, cryptoKey);
            responses.push({ id: item.id, name: typeof dec.name === "string" && dec.name ? dec.name : "Guest", answers: parseAnswers(dec.answers) });
          } catch {}
        }
      } catch {
        renderMessage(T.notFound);
        return;
      }
      const mine = voterResponseId ? responses.find(r => r.id === voterResponseId) : null;
      if (mine && !hydratedFromMine) {
        voterName = mine.name;
        draftAnswers = { ...mine.answers };
        hydratedFromMine = true;
      }
      for (const opt of pollData.options || []) {
        if (!draftAnswers[opt.id]) draftAnswers[opt.id] = "yes";
      }
      draw();
    }

    function bestOptionId() {
      if (!responses.length || !pollData?.options?.length) return null;
      let bestId = null;
      let bestScore = -Infinity;
      for (const opt of pollData.options) {
        let score = 0;
        for (const r of responses) {
          const a = r.answers[opt.id];
          if (a === "yes") score += 2;
          else if (a === "maybe") score += 1;
          else if (a === "no") score -= 3;
        }
        if (score > bestScore) { bestScore = score; bestId = opt.id; }
      }
      return bestScore > 0 ? bestId : null;
    }

    function draw() {
      document.title = \`\${pollData.title} | Atelier Folio\`;
      const folioUrl = \`folio://poll/\${encodeURIComponent(pollId)}#\${keyStr}\`;
      const confirmedOpt = pollData.confirmedOptionId
        ? pollData.options.find(o => o.id === pollData.confirmedOptionId)
        : null;
      const bestId = bestOptionId();

      const metaRows = [
        confirmedOpt
          ? [T.confirmedLabel, \`\${formatOptionDate(confirmedOpt.start)} \${formatTimeRange(confirmedOpt.start, pollData.duration)}\`]
          : null,
        [T.metaDuration, T.duration(pollData.duration)],
        pollData.location ? [T.metaLocation, pollData.location] : null,
        [T.metaExpires, \`\${formatExpiryDate(expiresAt)}\${isJa ? "まで" : ""}\`]
      ].filter(Boolean);

      root.innerHTML = \`
        <div class="sheet">
          <div class="title-bar">
            <img class="app-icon" src="/favicon.svg" alt="Atelier Folio" width="28" height="28">
            <h1>\${esc(pollData.title)}</h1>
            \${!confirmedOpt ? \`<button type="button" class="button button-small" id="send-btn" \${saving || !voterName.trim() ? "disabled" : ""}>\${esc(saving ? T.sending : (voterResponseId ? T.updateBtn : T.sendBtn))}</button>\` : ""}
          </div>
          <div class="sheet-body">
            <dl class="meta">
              \${metaRows.map(([k, v], i) => \`<dt>\${esc(k)}</dt><dd\${confirmedOpt && i === 0 ? ' style="font-weight:600"' : ""}>\${esc(v)}</dd>\`).join("")}
            </dl>

            <div class="actions">
              <a class="button button-small button-quiet" href="\${esc(folioUrl)}">\${esc(T.openInFolio)}</a>
              <button type="button" class="button button-small button-quiet" id="copy-btn">\${esc(T.copyLink)}</button>
              \${confirmedOpt ? \`<button type="button" class="button button-small button-quiet" id="ics-btn">\${esc(T.addToCalendar)}</button>\` : ""}
            </div>

            \${!confirmedOpt ? \`
              <div class="field">
                <label class="field-label" for="voter-name">\${esc(T.nameLabel)}</label>
                <input id="voter-name" class="input" type="text" value="\${esc(voterName)}" placeholder="\${esc(T.namePlaceholder)}">
              </div>

              <div class="field">
                <div class="field-label">\${esc(T.optionsLabel)}</div>
                <div class="options">
                  \${pollData.options.map((opt, idx) => \`
                    <div class="option-row">
                      <div class="option-left">
                        <span class="option-num">\${esc(T.num(idx))}</span>
                        <span class="option-date">\${esc(formatOptionDate(opt.start))}</span>
                        <span class="option-time">\${esc(formatTimeRange(opt.start, pollData.duration))}</span>
                      </div>
                      <div class="seg" role="radiogroup">
                        \${ANSWER_VALUES.map(val => \`
                          <button type="button" aria-selected="\${draftAnswers[opt.id] === val}" data-opt-id="\${esc(opt.id)}" data-val="\${val}" aria-label="\${esc(T.marks[val])}">\${renderMark(val)}</button>
                        \`).join("")}
                      </div>
                    </div>
                  \`).join("")}
                </div>
                <p class="hint">\${esc(T.tzHint)}</p>
                \${errorMsg ? \`<p class="status-error">\${esc(errorMsg)}</p>\` : ""}
                \${statusMsg ? \`<p class="status-ok">\${esc(statusMsg)}</p>\` : ""}
              </div>
            \` : ""}

            <div class="section">
              <div class="section-head">
                <h2>\${esc(T.responsesLabel)}</h2>
                <span class="section-meta">\${esc(T.count(responses.length))}</span>
              </div>
              <div class="grid-wrap">
                <table>
                  <thead>
                    <tr>
                      <th></th>
                      \${pollData.options.map((_, i) => \`<th>\${esc(T.num(i))}</th>\`).join("")}
                    </tr>
                  </thead>
                  <tbody>
                    \${responses.map(r => \`
                      <tr>
                        <td>\${esc(r.name)}</td>
                        \${pollData.options.map(opt => {
                          const a = r.answers[opt.id];
                          return a ? \`<td class="mark-\${esc(a)}">\${renderMark(a)}</td>\` : \`<td class="mark-no">–</td>\`;
                        }).join("")}
                      </tr>
                    \`).join("")}
                  </tbody>
                  <tfoot>
                    <tr>
                      <td>\${isJa ? \`<span class="mark-yes">\${MARK_SVGS.yes}</span> \${esc(T.total)}\` : esc(T.total)}</td>
                      \${pollData.options.map(opt => {
                        const count = responses.filter(r => r.answers[opt.id] === "yes").length;
                        return opt.id === bestId
                          ? \`<td><span class="badge">\${count}</span></td>\`
                          : \`<td><span class="count-plain">\${count}</span></td>\`;
                      }).join("")}
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>

            \${hostToken ? \`
              <div class="section">
                <div class="section-head"><h2>\${esc(T.hostSection)}</h2></div>
                \${!confirmedOpt ? \`
                  <div class="actions">
                    \${pollData.options.map((opt, idx) => \`
                      <button type="button" class="button button-small button-quiet" data-confirm-id="\${esc(opt.id)}">\${esc(T.confirmBtn)} \${esc(T.num(idx))}</button>
                    \`).join("")}
                  </div>
                \` : ""}
                <button type="button" class="button button-small button-danger" id="delete-btn">\${esc(T.deletePoll)}</button>
                \${hostErrorMsg ? \`<p class="status-error">\${esc(hostErrorMsg)}</p>\` : ""}
              </div>
            \` : ""}
          </div>
        </div>
        \${renderFooter()}
      \`;

      document.getElementById("copy-btn")?.addEventListener("click", async e => {
        try {
          await navigator.clipboard.writeText(location.href);
          e.target.textContent = T.copied;
          setTimeout(() => { e.target.textContent = T.copyLink; }, 1600);
        } catch {}
      });

      document.getElementById("ics-btn")?.addEventListener("click", () => {
        if (confirmedOpt) downloadIcs(pollData, confirmedOpt);
      });

      document.getElementById("voter-name")?.addEventListener("input", e => {
        voterName = e.target.value;
        const btn = document.getElementById("send-btn");
        if (btn) btn.disabled = saving || !voterName.trim();
      });

      root.querySelectorAll("button[data-opt-id]").forEach(btn => {
        btn.addEventListener("click", () => {
          draftAnswers[btn.dataset.optId] = btn.dataset.val;
          draw();
        });
      });

      document.getElementById("send-btn")?.addEventListener("click", submitVote);

      root.querySelectorAll("button[data-confirm-id]").forEach(btn => {
        btn.addEventListener("click", () => confirmOption(btn.dataset.confirmId));
      });

      document.getElementById("delete-btn")?.addEventListener("click", deletePoll);
    }

    async function submitVote() {
      errorMsg = "";
      statusMsg = "";
      const name = voterName.trim();
      if (!name) { errorMsg = T.nameRequiredError; draw(); return; }
      if (!voterToken) {
        voterToken = randomToken(24);
        try { localStorage.setItem(\`folio-poll-voter-\${pollId}\`, voterToken); } catch {}
      }
      saving = true;
      draw();
      try {
        const ciphertext = await encryptJson({ v: 1, name, answers: draftAnswers }, cryptoKey);
        const res = await fetch(\`/api/polls/\${encodeURIComponent(pollId)}/responses\`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ ciphertext, voterToken })
        });
        if (!res.ok) throw new Error("submit_failed");
        const savedJson = await res.json().catch(() => null);
        if (savedJson && savedJson.id) {
          voterResponseId = savedJson.id;
          try { localStorage.setItem(\`folio-poll-response-\${pollId}\`, savedJson.id); } catch {}
        }
        try { localStorage.setItem("folio-poll-voter-name", name); } catch {}
        hydratedFromMine = true;
        statusMsg = T.saved;
        saving = false;
        await load();
      } catch {
        saving = false;
        errorMsg = T.loadError;
        draw();
      }
    }

    async function sendHostRequest(init) {
      hostErrorMsg = "";
      try {
        const res = await fetch(\`/api/polls/\${encodeURIComponent(pollId)}\`, init);
        if (res.ok) return true;
      } catch {}
      hostErrorMsg = T.actionError;
      draw();
      return false;
    }

    async function confirmOption(optionId) {
      if (!hostToken) return;
      const updated = { ...pollData, confirmedOptionId: optionId };
      const ciphertext = await encryptJson(updated, cryptoKey);
      const shortExpiry = Math.floor(Date.now() / 1000) + 48 * 3600;
      const confirmed = await sendHostRequest({
        method: "PATCH",
        headers: { "content-type": "application/json", authorization: \`Bearer \${hostToken}\` },
        body: JSON.stringify({ ciphertext, expiresAt: shortExpiry })
      });
      if (!confirmed) return;
      pollData = updated;
      expiresAt = shortExpiry;
      draw();
      await load().catch(() => {});
    }

    async function deletePoll() {
      if (!hostToken || !confirm(T.deleteConfirm)) return;
      const deleted = await sendHostRequest({
        method: "DELETE",
        headers: { authorization: \`Bearer \${hostToken}\` }
      });
      if (deleted) renderMessage(T.deleted);
    }

    try {
      await load();
    } catch {
      renderMessage(T.loadError);
    }
  }

  function renderMessage(message) {
    root.innerHTML = \`
      <div class="sheet">
        <div class="title-bar">
          <img class="app-icon" src="/favicon.svg" alt="Atelier Folio" width="28" height="28">
          <h1>Atelier Folio</h1>
          <a class="button button-small" href="/">\${esc(T.newPoll)}</a>
        </div>
        <div class="sheet-body">
          <div class="notice">\${esc(message)}</div>
        </div>
      </div>
      \${renderFooter()}
    \`;
  }

  if (pageMode === "poll") {
    renderPollPage();
  } else {
    renderCreatePage();
  }
})();
`;
