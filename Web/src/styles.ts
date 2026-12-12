export const KTGK_STYLES = `
:root {
  color-scheme: dark;
  --ground: #000000;
  --ground-raised: #121212;
  --sheet: #141414;
  --bar-top: rgba(30, 30, 30, 0.85);
  --scrim: rgba(0, 0, 0, 0.55);
  --text: #ffffff;
  --text-2: rgba(255, 255, 255, 0.8);
  --text-3: rgba(255, 255, 255, 0.6);
  --hairline: rgba(255, 255, 255, 0.16);
  --fg: #ffffff;
  --fg-inv: #000000;
  --tint: #b8445c;
  --on-tint: #ffffff;
  --tint-wash: rgba(184, 68, 92, 0.07);
  --accent: var(--tint);
  --accent-text: var(--on-tint);
  --field: rgba(255, 255, 255, 0.06);
  --field-hover: rgba(255, 255, 255, 0.1);
  --field-edge: rgba(255, 255, 255, 0.18);
  --row-hover: rgba(255, 255, 255, 0.1);
  --ticket-hover: rgba(255, 255, 255, 0.06);
  --quiet-fill: rgba(255, 255, 255, 0.16);
  --quiet-edge: rgba(255, 255, 255, 0.35);
  --quiet-hover: rgba(255, 255, 255, 0.24);
  --danger: #ffb4ab;
  --danger-fill: rgba(255, 69, 58, 0.18);
  --danger-fill-hover: rgba(255, 69, 58, 0.3);
  --danger-edge: rgba(255, 105, 97, 0.5);
  --danger-text: #ffffff;
  --warn-fill: rgba(255, 204, 0, 0.1);
  --warn-edge: rgba(255, 204, 0, 0.32);
  --warn-text: #ffe9a3;
  --mark-yes: #30d158;
  --mark-maybe: #ff9f0a;
  --mark-no: #ff453a;
  --shadow-sheet: 0 24px 64px rgba(0, 0, 0, 0.5);
  --shadow-icon: 0 4px 12px rgba(0, 0, 0, 0.2);
  --space-2: 2px;
  --space-4: 4px;
  --space-6: 6px;
  --space-8: 8px;
  --space-10: 10px;
  --space-14: 14px;
  --space-16: 16px;
  --space-32: 32px;
  --radius-4: 4px;
  --radius-5: 5px;
  --radius-6: 6px;
  --radius-7: 7px;
  --radius-10: 10px;
  --control-height: 28px;
  --button-height: 30px;
  --sheet-width: 560px;
  --font-sans: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
}

@media (prefers-color-scheme: light) {
  :root {
    color-scheme: light;
    --ground: #f6f6f6;
    --ground-raised: #fbfbfb;
    --sheet: #fbfbfb;
    --bar-top: rgba(236, 236, 236, 0.85);
    --scrim: rgba(0, 0, 0, 0.22);
    --text: #000000;
    --text-2: rgba(0, 0, 0, 0.68);
    --text-3: rgba(0, 0, 0, 0.48);
    --hairline: rgba(0, 0, 0, 0.12);
    --fg: #000000;
    --fg-inv: #ffffff;
    --tint: #8d2a47;
    --on-tint: #ffffff;
    --tint-wash: rgba(141, 42, 71, 0.04);
    --accent: var(--tint);
    --accent-text: var(--on-tint);
    --field: rgba(0, 0, 0, 0.06);
    --field-hover: rgba(0, 0, 0, 0.1);
    --field-edge: rgba(0, 0, 0, 0.18);
    --row-hover: rgba(0, 0, 0, 0.1);
    --ticket-hover: rgba(0, 0, 0, 0.06);
    --quiet-fill: rgba(0, 0, 0, 0.16);
    --quiet-edge: rgba(0, 0, 0, 0.35);
    --quiet-hover: rgba(0, 0, 0, 0.24);
    --danger: #c4271b;
    --danger-text: #b3261e;
    --warn-fill: rgba(255, 204, 0, 0.16);
    --warn-edge: rgba(200, 150, 0, 0.45);
    --warn-text: #6b4e00;
    --mark-yes: #248a3d;
    --mark-maybe: #b25000;
    --mark-no: #d70015;
    --shadow-sheet: 0 24px 64px rgba(0, 0, 0, 0.14);
  }
}

* { box-sizing: border-box; }

html, body {
  margin: 0;
  min-height: 100%;
  background: linear-gradient(var(--tint-wash), var(--tint-wash)), var(--ground);
  color: var(--text);
  font-family: var(--font-sans);
  font-size: 13px;
  line-height: 1.4;
  -webkit-font-smoothing: antialiased;
  -webkit-user-select: none;
  user-select: none;
}

.page {
  min-height: 100dvh;
  padding: var(--space-32) var(--space-16);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: var(--space-14);
}

.sheet {
  width: 100%;
  max-width: var(--sheet-width);
  border: 1px solid var(--hairline);
  border-radius: var(--radius-10);
  background: linear-gradient(var(--tint-wash), var(--tint-wash)), var(--sheet);
  box-shadow: var(--shadow-sheet);
  overflow: hidden;
}

@media (max-width: 640px) {
  .page { padding: 0; gap: 0; }
  .sheet { border: 0; border-radius: 0; box-shadow: none; }
}

.title-bar {
  position: sticky;
  top: 0;
  z-index: 5;
  display: flex;
  align-items: center;
  gap: var(--space-10);
  padding: var(--space-10);
  border-bottom: 1px solid var(--hairline);
  background: linear-gradient(var(--tint-wash), var(--tint-wash)), var(--bar-top);
  -webkit-backdrop-filter: blur(24px);
  backdrop-filter: blur(24px);
}

.title-bar h1 {
  flex: 1;
  min-width: 0;
  margin: 0;
  font-size: 15px;
  font-weight: 600;
  line-height: 1.2;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.app-icon {
  width: 28px;
  height: 28px;
  flex: none;
  display: block;
  filter: drop-shadow(var(--shadow-icon));
}

.sheet-body {
  padding: var(--space-14) var(--space-10) var(--space-16);
}

.button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: var(--space-6);
  height: var(--button-height);
  padding: 0 14px;
  border: 0;
  border-radius: var(--radius-7);
  background: var(--accent);
  color: var(--accent-text);
  font: inherit;
  font-size: 13px;
  font-weight: 600;
  text-decoration: none;
  white-space: nowrap;
  cursor: default;
  transition: filter 70ms cubic-bezier(0.2, 0, 0.38, 0.9), opacity 70ms, background-color 70ms;
}
.button:hover { filter: brightness(0.9); }
.button:active { filter: brightness(0.85); }
.button:disabled { opacity: 0.4; pointer-events: none; }
.button:focus-visible { outline: 2px solid var(--fg); outline-offset: 2px; }
.button-small { height: var(--control-height); padding: 0 12px; }
.button-quiet { background: var(--quiet-fill); border: 1px solid var(--quiet-edge); color: var(--text); font-weight: 500; }
.button-quiet:hover { filter: none; background: var(--quiet-hover); }
.button-danger { background: var(--danger-fill); border: 1px solid var(--danger-edge); color: var(--danger-text); font-weight: 500; }
.button-danger:hover { filter: none; background: var(--danger-fill-hover); }

.meta {
  display: grid;
  grid-template-columns: max-content minmax(0, 1fr);
  gap: 4px 14px;
  margin: 0 0 var(--space-14);
  padding: 10px 12px;
  border-radius: var(--radius-7);
  background: var(--field);
  border: 1px solid var(--hairline);
  font-size: 12px;
}
.meta dt { color: var(--text-3); }
.meta dd { margin: 0; color: var(--text); -webkit-user-select: text; user-select: text; }

.field { margin: 0 0 var(--space-14); padding: 0; border: 0; }
.field-label {
  display: block;
  margin: 0 0 var(--space-6);
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.2px;
}
.optional { font-weight: 400; color: var(--text-3); }
.hint { margin: var(--space-4) 0 0; font-size: 12px; color: var(--text-3); }

.input, .select {
  display: block;
  width: 100%;
  height: 34px;
  padding: 0 9px;
  border-radius: var(--radius-6);
  border: 1px solid var(--field-edge);
  background: var(--field);
  color: var(--text);
  font: inherit;
  font-size: 13px;
  line-height: 1.45;
  -webkit-user-select: text;
  user-select: text;
  transition: border-color 70ms, background-color 70ms;
}
.input::placeholder { color: var(--text-3); }
.input:hover, .select:hover { background: var(--field-hover); }
.input:focus, .select:focus {
  outline: none;
  border-color: var(--fg);
  background: var(--field-hover);
  box-shadow: 0 0 0 2px var(--field-hover);
}
input[type="datetime-local"].input {
  position: relative;
  display: flex;
  align-items: center;
  line-height: normal;
  padding-top: 0;
  padding-bottom: 0;
}
input[type="datetime-local"].input::-webkit-datetime-edit {
  flex: 1;
  min-width: 0;
  display: inline-flex;
  align-items: center;
  padding: 0;
}
input[type="datetime-local"].input::-webkit-calendar-picker-indicator {
  position: absolute;
  right: 9px;
  top: 50%;
  transform: translateY(-50%);
  margin: 0;
}
input[type="datetime-local"].input::-webkit-date-and-time-value {
  text-align: left;
  margin: 0;
}
@media (max-width: 640px) {
  .input, .select { font-size: 16px; height: 40px; }
}

.row-2 {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: var(--space-10);
}

.notice {
  margin: 0 0 var(--space-14);
  padding: 8px 10px;
  border-radius: var(--radius-7);
  background: var(--warn-fill);
  border: 1px solid var(--warn-edge);
  color: var(--warn-text);
  font-size: 13px;
}

.status-error {
  margin: var(--space-8) 0 0;
  font-size: 12px;
  color: var(--danger);
}

.status-ok {
  margin: var(--space-8) 0 0;
  font-size: 12px;
  color: var(--text-2);
}

.seg {
  display: inline-flex;
  gap: 2px;
  padding: var(--space-2);
  border-radius: var(--radius-7);
  background: var(--ticket-hover);
}
.seg button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 28px;
  height: 24px;
  padding: 0 8px;
  border: 0;
  border-radius: var(--radius-5);
  background: none;
  color: var(--text-2);
  font: inherit;
  font-size: 12px;
  font-weight: 500;
  cursor: default;
  transition: background-color 70ms, color 70ms;
}
.seg button:hover { background: var(--row-hover); color: var(--text); }
.seg button[aria-selected="true"] { background: var(--accent); color: var(--accent-text); }
.seg button:focus-visible { outline: 2px solid var(--fg); outline-offset: 2px; }

.options {
  border-top: 1px solid var(--hairline);
  border-bottom: 1px solid var(--hairline);
}
.option-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: var(--space-6) var(--space-10);
  padding: var(--space-8) 0;
  border-bottom: 1px solid var(--hairline);
}
.option-row:last-child { border-bottom: 0; }
.option-left {
  display: flex;
  align-items: baseline;
  gap: var(--space-8);
  min-width: 0;
}
.option-num {
  font-size: 12px;
  font-weight: 600;
  color: var(--text-3);
  font-variant-numeric: tabular-nums;
  width: 18px;
  flex: none;
}
.option-date { font-size: 13px; font-weight: 600; }
.option-time { font-size: 12px; color: var(--text-3); font-variant-numeric: tabular-nums; }

.draft-option-row {
  display: flex;
  align-items: center;
  gap: var(--space-6);
  margin-bottom: var(--space-6);
}
.draft-option-row .input {
  flex: 1;
  height: 34px;
}
.icon-btn {
  width: 34px;
  height: 34px;
  flex: none;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  padding: 0;
  border: 1px solid var(--field-edge);
  border-radius: var(--radius-6);
  background: var(--field);
  color: var(--text-2);
  font: inherit;
  font-size: 20px;
  font-weight: 400;
  line-height: 1;
  cursor: default;
  transition: background-color 70ms, color 70ms;
}
@media (max-width: 640px) {
  .draft-option-row .input { height: 40px; }
  .icon-btn { width: 40px; height: 40px; font-size: 22px; }
}
.icon-btn:hover { background: var(--field-hover); color: var(--text); }

.actions {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-6);
  margin-bottom: var(--space-14);
}

.section {
  padding: var(--space-14) 0 0;
  border-top: 1px solid var(--hairline);
  margin-top: var(--space-14);
}
.section-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin: 0 0 var(--space-8);
}
.section h2 {
  margin: 0;
  font-size: 13px;
  font-weight: 600;
  color: var(--text-2);
}
.section-meta {
  font-size: 12px;
  color: var(--text-3);
  font-variant-numeric: tabular-nums;
}

.grid-wrap {
  overflow-x: auto;
  -webkit-overflow-scrolling: touch;
}
table {
  width: max-content;
  min-width: 100%;
  border-collapse: separate;
  border-spacing: 0;
  font-size: 13px;
}
th, td {
  text-align: center;
  padding: 6px 8px;
  min-width: 56px;
  white-space: nowrap;
  font-variant-numeric: tabular-nums;
}
th:first-child, td:first-child {
  position: sticky;
  left: 0;
  z-index: 1;
  background: linear-gradient(var(--tint-wash), var(--tint-wash)), var(--sheet);
  text-align: left;
  padding-left: 0;
  padding-right: 12px;
  min-width: 84px;
  max-width: 140px;
  overflow: hidden;
  text-overflow: ellipsis;
  box-shadow: inset -1px 0 0 var(--hairline);
}
thead th {
  font-size: 12px;
  font-weight: 600;
  color: var(--text-3);
  padding-top: 0;
  border-bottom: 1px solid var(--hairline);
}
tbody td { border-bottom: 1px solid var(--hairline); }
tbody tr:hover td { background: var(--ticket-hover); }
tbody tr:hover td:first-child { background: linear-gradient(var(--tint-wash), var(--tint-wash)), var(--sheet); }
tbody td:first-child { font-weight: 500; }
.mark-yes { color: var(--mark-yes); font-weight: 600; }
.mark-maybe { color: var(--mark-maybe); font-weight: 500; }
.mark-no { color: var(--mark-no); font-weight: 500; }
.mark-icon {
  width: 14px;
  height: 14px;
  display: inline-block;
  vertical-align: -2px;
}
.seg button[data-val="yes"] { color: var(--mark-yes); }
.seg button[data-val="maybe"] { color: var(--mark-maybe); }
.seg button[data-val="no"] { color: var(--mark-no); }
.seg button[aria-selected="true"] { background: var(--accent); color: var(--accent-text); }
tfoot td { padding-top: 8px; padding-bottom: 0; font-size: 12px; color: var(--text-3); }

.badge {
  display: inline-block;
  min-width: 18px;
  padding: 0 5px;
  border-radius: var(--radius-5);
  background: var(--accent);
  color: var(--accent-text);
  font-size: 11px;
  font-weight: 700;
  line-height: 16px;
  text-align: center;
  font-variant-numeric: tabular-nums;
}
.count-plain { font-size: 11px; font-weight: 700; line-height: 16px; color: var(--text-3); }

.page-footer {
  width: 100%;
  max-width: var(--sheet-width);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-wrap: wrap;
  gap: var(--space-14);
  padding: var(--space-10) var(--space-4);
  font-size: 12px;
  color: var(--text-2);
}
@media (max-width: 640px) {
  .page-footer {
    padding: var(--space-16) var(--space-10);
    border-top: 1px solid var(--hairline);
  }
}
.page-footer-brand {
  display: inline-flex;
  align-items: center;
  gap: var(--space-8);
  font-size: 13px;
  font-weight: 500;
  color: var(--text-2);
}
.page-footer-right {
  display: inline-flex;
  align-items: center;
  gap: var(--space-10);
}
.page-footer-link {
  color: var(--text-2);
  text-decoration: none;
  cursor: default;
  transition: color 70ms;
}
.page-footer-link:hover { color: var(--text); }
.app-store-badge {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  height: 44px;
  padding: 0 14px 0 11px;
  border: 1px solid #a6a6a6;
  border-radius: 9px;
  background: #000000;
  color: #ffffff;
  font-family: -apple-system, BlinkMacSystemFont, "Helvetica Neue", Helvetica, Arial, sans-serif;
  text-decoration: none;
  white-space: nowrap;
  cursor: default;
  transition: filter 70ms;
}
.app-store-badge:hover { filter: brightness(1.12); }
.app-store-badge svg {
  width: 20px;
  height: 24px;
  flex: none;
  fill: currentColor;
  margin-top: -2px;
}
.app-store-badge-label {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  font-size: 18px;
  font-weight: 500;
  line-height: 1;
  letter-spacing: -0.01em;
}
.app-store-badge-label small {
  font-size: 10px;
  font-weight: 400;
  letter-spacing: 0.02em;
  line-height: 1.1;
  margin: 2px 0;
}
`;
