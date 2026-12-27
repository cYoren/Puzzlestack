"""Self-contained Puzzlestack HTML playtest artifact exporter.

Produces a single offline HTML file styled with DESIGN.md tokens (paper, ink,
hairline, indigo signal, light + AMOLED dark mode) so Gus can playtest newly
validated procedural puzzles in seconds with zero Flutter build overhead.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any


def export_playtest_html(
    pack: dict[str, Any],
    output_path: str | Path,
) -> Path:
    """Write a self-contained interactive playtest HTML artifact."""
    out = Path(output_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    payload_json = (
        json.dumps(pack, separators=(",", ":"))
        .replace("<", "\\u003c")
        .replace("\u2028", "\\u2028")
        .replace("\u2029", "\\u2029")
    )
    html = _HTML_TEMPLATE.replace("__PUZZLE_PACK_JSON__", payload_json)
    out.write_text(html, encoding="utf-8")
    return out


_HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Puzzlestack Lab: Playtest Artifact</title>
<style>
  :root {
    --paper: #EBE6D8;
    --card: #FFFEFB;
    --hair: #D8D1BE;
    --ink: #14130E;
    --muted: #5C574B;
    --signal: #4338CA;
    --signal-soft: rgba(67, 56, 202, 0.12);
    --signal-text: #FFFFFF;
    --shadow-tint: rgba(20, 19, 14, 0.11);
    --success: #065F46;
    --success-soft: rgba(6, 95, 70, 0.10);
    --warn: #92400E;
    --warn-soft: rgba(146, 64, 14, 0.10);
    --error: #991B1B;
    --error-soft: rgba(153, 27, 27, 0.10);
    --cell-bg: #FFFFFF;
    --bed: #F4F0E5;
    --card-shadow: 0 10px 28px rgba(20, 19, 14, 0.09), 0 2px 6px rgba(20, 19, 14, 0.05);
  }
  [data-theme="dark"] {
    --paper: #08080A;
    --card: #141416;
    --hair: #26262A;
    --ink: #F1EFE7;
    --muted: #A6A296;
    --signal: #9C97FF;
    --signal-soft: rgba(156, 151, 255, 0.18);
    --signal-text: #08080A;
    --shadow-tint: rgba(156, 151, 255, 0.12);
    --success: #34D399;
    --success-soft: rgba(52, 211, 153, 0.16);
    --warn: #FBBF24;
    --warn-soft: rgba(251, 191, 36, 0.16);
    --error: #F87171;
    --error-soft: rgba(248, 113, 113, 0.16);
    --cell-bg: #1E1E22;
    --bed: #0E0E11;
    --card-shadow: 0 12px 32px rgba(0, 0, 0, 0.55);
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body {
    margin: 0;
    background: var(--paper);
    color: var(--ink);
    font-family: ui-sans-serif, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    display: flex;
    flex-direction: column;
    align-items: center;
    padding: 16px 12px 24px;
  }
  .shell {
    width: 100%;
    max-width: 440px;
    display: flex;
    flex-direction: column;
    gap: 12px;
  }
  .topbar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 0 2px;
  }
  .brand {
    display: flex;
    align-items: center;
    gap: 9px;
  }
  .deck-mark {
    width: 24px;
    height: 24px;
    position: relative;
  }
  .deck-mark span {
    position: absolute;
    inset: 2px;
    border-radius: 4px;
    border: 1.5px solid var(--ink);
    background: var(--card);
  }
  .deck-mark span:nth-child(1) { transform: translate(-2px, 2px); opacity: 0.45; }
  .deck-mark span:nth-child(2) { transform: translate(0, 0); opacity: 0.75; }
  .deck-mark span:nth-child(3) {
    transform: translate(2px, -2px);
    background: var(--signal);
    border-color: var(--signal);
  }
  .wordmark {
    font-weight: 800;
    letter-spacing: 0.04em;
    font-size: 13px;
    line-height: 1.05;
  }
  .wordmark small {
    display: block;
    font-weight: 600;
    color: var(--muted);
    font-size: 11px;
    letter-spacing: 0.01em;
  }
  .icon-btn {
    border: 1px solid var(--hair);
    background: var(--card);
    color: var(--ink);
    border-radius: 10px;
    padding: 6px 10px;
    font-size: 12px;
    font-weight: 600;
    cursor: pointer;
    display: inline-flex;
    align-items: center;
    gap: 5px;
  }
  .icon-btn:hover { border-color: var(--ink); }

  /* Game selector strip */
  .tabs {
    display: flex;
    gap: 6px;
    overflow-x: auto;
    padding-bottom: 2px;
  }
  .tab {
    flex: 1;
    min-width: 0;
    border: 1px solid var(--hair);
    background: var(--card);
    color: var(--muted);
    border-radius: 12px;
    padding: 8px 10px;
    text-align: left;
    cursor: pointer;
    transition: transform 90ms ease-out, border-color 120ms ease;
  }
  .tab:active { transform: scale(0.98); }
  .tab.active {
    border-color: var(--signal);
    color: var(--ink);
    box-shadow: inset 0 0 0 1px var(--signal);
  }
  .tab-title {
    font-weight: 700;
    font-size: 13px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 4px;
  }
  .tab-sub {
    font-size: 11px;
    color: var(--muted);
    margin-top: 2px;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }
  .badge-pass {
    font-size: 9px;
    font-weight: 800;
    padding: 1px 5px;
    border-radius: 99px;
    background: var(--success-soft);
    color: var(--success);
  }
  .badge-warn {
    font-size: 9px;
    font-weight: 800;
    padding: 1px 5px;
    border-radius: 99px;
    background: var(--warn-soft);
    color: var(--warn);
  }
  .badge-fail {
    font-size: 9px;
    font-weight: 800;
    padding: 1px 5px;
    border-radius: 99px;
    background: var(--error-soft);
    color: var(--error);
  }
  .glyph-svg {
    width: 24px;
    height: 24px;
    display: block;
    pointer-events: none;
  }

  /* Deck stack card */
  .card-wrap {
    position: relative;
    padding-bottom: 10px;
  }
  .card-back {
    position: absolute;
    left: 10px;
    right: 10px;
    bottom: 4px;
    height: 26px;
    border-radius: 20px;
    background: var(--card);
    border: 1px solid var(--hair);
    opacity: 0.75;
    pointer-events: none;
  }
  .card-back.back2 {
    left: 20px;
    right: 20px;
    bottom: 0;
    opacity: 0.45;
  }
  .card {
    position: relative;
    background: var(--card);
    border: 1px solid var(--hair);
    border-radius: 22px;
    box-shadow: var(--card-shadow);
    overflow: hidden;
  }
  .card-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 12px 16px 10px;
    border-bottom: 1px solid var(--hair);
  }
  .meta-left {
    display: flex;
    align-items: center;
    gap: 8px;
  }
  .kind-pill {
    font-size: 11px;
    font-weight: 700;
    color: var(--muted);
    text-transform: uppercase;
    letter-spacing: 0.06em;
  }
  .card-index {
    font-variant-numeric: tabular-nums;
    font-weight: 800;
    font-size: 14px;
    letter-spacing: 0.03em;
  }
  .timer {
    font-variant-numeric: tabular-nums;
    font-size: 12px;
    font-weight: 600;
    color: var(--muted);
  }

  .board-nav {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 8px 16px 0;
    gap: 6px;
  }
  .board-dots {
    display: flex;
    gap: 5px;
    flex-wrap: wrap;
  }
  .bdot {
    border: 1px solid var(--hair);
    background: transparent;
    color: var(--muted);
    border-radius: 8px;
    padding: 4px 8px;
    font-size: 11px;
    font-weight: 700;
    cursor: pointer;
    font-variant-numeric: tabular-nums;
  }
  .bdot.active {
    background: var(--signal);
    border-color: var(--signal);
    color: var(--signal-text);
  }
  .bdot.solved {
    border-color: var(--success);
    color: var(--success);
  }
  .bdot.active.solved {
    background: var(--success);
    color: #fff;
  }

  .proof-line {
    font-size: 11px;
    color: var(--muted);
    padding: 6px 16px 0;
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
    align-items: center;
  }
  .proof-chip {
    background: var(--bed);
    border: 1px solid var(--hair);
    border-radius: 6px;
    padding: 2px 6px;
    font-size: 10.5px;
    font-weight: 600;
  }

  .stage {
    padding: 14px 16px 10px;
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 10px;
  }
  .goal-bar {
    width: 100%;
    text-align: center;
    font-size: 14px;
    font-weight: 600;
    line-height: 1.3;
    color: var(--ink);
  }
  .hint-box {
    width: 100%;
    min-height: 22px;
    font-size: 12px;
    line-height: 1.35;
    text-align: center;
    color: var(--signal);
    font-weight: 600;
  }
  .hint-box.muted { color: var(--muted); font-weight: 500; }
  .hint-box.solved { color: var(--success); font-weight: 700; }
  .hint-box.error { color: var(--error); font-weight: 700; }

  .board-frame {
    width: 100%;
    max-width: 350px;
    background: var(--bed);
    border: 1.5px solid var(--hair);
    border-radius: 16px;
    padding: 10px;
    user-select: none;
    touch-action: manipulation;
  }

  /* Grid Toggle renderer (Sunfall, etc.) */
  .sun-strip {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 6px;
    font-size: 11px;
    font-weight: 700;
    color: var(--muted);
    margin-bottom: 8px;
    letter-spacing: 0.04em;
    text-transform: uppercase;
  }
  .grid-wrap {
    display: grid;
    gap: 4px;
    align-items: center;
  }
  .row-clue {
    text-align: center;
    font-weight: 800;
    font-size: 15px;
    font-variant-numeric: tabular-nums;
    color: var(--ink);
    padding: 4px 0;
    border-radius: 6px;
  }
  .row-clue.ok { color: var(--success); background: var(--success-soft); }
  .row-clue.bad { color: var(--error); background: var(--error-soft); }
  .gcell {
    aspect-ratio: 1 / 1;
    min-width: 0;
    border-radius: 8px;
    border: 1.5px solid var(--hair);
    background: var(--cell-bg);
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 20px;
    font-weight: 700;
    cursor: pointer;
    position: relative;
    transition: transform 90ms ease-out, background 120ms ease, border-color 120ms ease;
  }
  @media (max-width: 380px) {
    body { padding: 8px 6px 20px; }
    .stage { padding: 10px 8px 8px; }
    .board-frame { padding: 6px; }
    .grid-wrap, .dual-grid { gap: 3px; }
  }
  .gcell:active { transform: scale(0.95); }
  .gcell.shaded {
    background: var(--shadow-tint);
    border-color: var(--hair);
  }
  .gcell.wall {
    background: var(--signal);
    border-color: var(--signal);
    color: var(--signal-text);
  }
  .gcell.wall::after {
    content: "";
    width: 48%;
    height: 48%;
    border-radius: 4px;
    border: 2px solid currentColor;
    opacity: 0.55;
  }
  .gcell.dot::after {
    content: "";
    width: 7px;
    height: 7px;
    border-radius: 99px;
    background: var(--muted);
    opacity: 0.55;
  }
  .gcell.locked { cursor: default; }
  .gcell.conflict {
    border-color: var(--error) !important;
    box-shadow: inset 0 0 0 1.5px var(--error);
    background: var(--error-soft) !important;
  }
  .gcell.wall.conflict {
    background: var(--error) !important;
  }
  .gcell.satisfied {
    border-color: var(--success);
    background: var(--success-soft);
  }
  .gcell.hint-ring {
    box-shadow: 0 0 0 2.5px var(--signal);
  }
  .gcell.win-pop {
    animation: pop 260ms ease-out;
  }
  @keyframes pop {
    0% { transform: scale(1); }
    50% { transform: scale(1.07); }
    100% { transform: scale(1); }
  }

  /* Dual Token Move renderer (Counterstep) */
  .dual-hud {
    display: flex;
    justify-content: space-between;
    align-items: center;
    width: 100%;
    max-width: 350px;
    font-size: 12px;
    font-weight: 700;
    color: var(--muted);
    padding: 0 2px;
  }
  .dual-hud strong { color: var(--ink); font-variant-numeric: tabular-nums; }
  .dual-grid {
    display: grid;
    gap: 4px;
  }
  .dcell {
    aspect-ratio: 1 / 1;
    min-height: 48px;
    border-radius: 8px;
    border: 1.5px solid var(--hair);
    background: var(--cell-bg);
    position: relative;
    display: flex;
    align-items: center;
    justify-content: center;
    cursor: pointer;
  }
  .dcell.block {
    background: var(--ink);
    border-color: var(--ink);
    cursor: default;
  }
  .target-a {
    position: absolute;
    width: 72%;
    height: 72%;
    border-radius: 99px;
    border: 2.5px dashed var(--signal);
    opacity: 0.75;
  }
  .target-b {
    position: absolute;
    width: 66%;
    height: 66%;
    border-radius: 6px;
    border: 2.5px dashed var(--ink);
    opacity: 0.65;
  }
  .disc-a {
    width: 58%;
    height: 58%;
    border-radius: 99px;
    background: var(--signal);
    border: 2px solid var(--card);
    z-index: 2;
    box-shadow: 0 2px 6px rgba(0, 0, 0, 0.18);
  }
  .disc-b {
    width: 54%;
    height: 54%;
    border-radius: 6px;
    background: var(--ink);
    border: 2px solid var(--card);
    z-index: 2;
    box-shadow: 0 2px 6px rgba(0, 0, 0, 0.18);
  }
  .dcell.on-target {
    border-color: var(--success);
    background: var(--success-soft);
  }
  .dpad {
    display: grid;
    grid-template-columns: repeat(3, 56px);
    grid-template-rows: repeat(2, 46px);
    gap: 6px;
    margin-top: 4px;
  }
  .dbtn {
    border: 1.5px solid var(--hair);
    background: var(--card);
    color: var(--ink);
    border-radius: 12px;
    font-size: 18px;
    font-weight: 800;
    cursor: pointer;
    display: flex;
    align-items: center;
    justify-content: center;
    transition: transform 90ms ease-out, border-color 100ms ease;
  }
  .dbtn:active { transform: scale(0.94); }
  .dbtn.hint-btn {
    border-color: var(--signal);
    background: var(--signal-soft);
    color: var(--signal);
  }
  .legend {
    display: flex;
    justify-content: center;
    gap: 14px;
    font-size: 11px;
    color: var(--muted);
    font-weight: 600;
  }
  .legend span { display: inline-flex; align-items: center; gap: 5px; }
  .swatch-a { width: 10px; height: 10px; border-radius: 99px; background: var(--signal); display: inline-block; }
  .swatch-b { width: 10px; height: 10px; border-radius: 2px; background: var(--ink); display: inline-block; }

  /* Edge Path renderer (Seam) */
  .seam-svg {
    width: 100%;
    height: auto;
    display: block;
    touch-action: none;
  }
  .seam-node { cursor: pointer; }

  /* Card footer */
  .card-foot {
    padding: 10px 16px 14px;
    border-top: 1px solid var(--hair);
    display: flex;
    flex-direction: column;
    gap: 10px;
  }
  .foot-row {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
  }
  .title-block h2 {
    margin: 0;
    font-size: 18px;
    font-weight: 800;
    letter-spacing: -0.01em;
  }
  .title-block p {
    margin: 2px 0 0;
    font-size: 12px;
    color: var(--muted);
  }
  .actions {
    display: flex;
    gap: 6px;
    flex-wrap: wrap;
  }
  .btn {
    border: 1px solid var(--hair);
    background: var(--card);
    color: var(--ink);
    border-radius: 10px;
    padding: 8px 11px;
    font-size: 12px;
    font-weight: 700;
    cursor: pointer;
    min-height: 36px;
  }
  .btn:hover { border-color: var(--ink); }
  .btn.primary {
    background: var(--signal);
    border-color: var(--signal);
    color: var(--signal-text);
  }
  .btn.primary:hover { opacity: 0.92; }

  /* Gus Playtest Verdict panel */
  .verdict-card {
    background: var(--card);
    border: 1px solid var(--hair);
    border-radius: 16px;
    padding: 12px 14px;
    display: flex;
    flex-direction: column;
    gap: 8px;
  }
  .verdict-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    font-size: 12px;
    font-weight: 700;
  }
  .verdict-head span { color: var(--muted); font-weight: 500; }
  .verdict-pills {
    display: flex;
    gap: 6px;
    flex-wrap: wrap;
  }
  .vpill {
    flex: 1;
    min-width: 82px;
    border: 1px solid var(--hair);
    background: transparent;
    color: var(--ink);
    border-radius: 10px;
    padding: 7px 8px;
    font-size: 11.5px;
    font-weight: 700;
    cursor: pointer;
    text-align: center;
  }
  .vpill.selected {
    background: var(--signal);
    border-color: var(--signal);
    color: var(--signal-text);
  }
  .verdict-note {
    width: 100%;
    border: 1px solid var(--hair);
    background: var(--bed);
    color: var(--ink);
    border-radius: 10px;
    padding: 8px 10px;
    font-size: 12px;
    font-family: inherit;
    resize: none;
  }
  .verdict-foot {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 8px;
  }
  .copy-status { font-size: 11px; color: var(--success); font-weight: 700; }
</style>
</head>
<body>
<div class="shell">
  <div class="topbar">
    <div class="brand">
      <div class="deck-mark"><span></span><span></span><span></span></div>
      <div class="wordmark">PUZZLESTACK LAB<small>Validated Procedural Playtest</small></div>
    </div>
    <button class="icon-btn" id="themeBtn" type="button">Dark mode</button>
  </div>

  <div class="tabs" id="gameTabs"></div>

  <div class="card-wrap">
    <div class="card-back back2"></div>
    <div class="card-back"></div>
    <div class="card">
      <div class="card-head">
        <div class="meta-left">
          <span class="kind-pill" id="kindPill">THINK</span>
          <span class="card-index" id="cardIndex">01 / 05</span>
        </div>
        <span class="timer" id="timerEl">0:00</span>
      </div>

      <div class="board-nav">
        <div class="board-dots" id="boardDots"></div>
      </div>

      <div class="proof-line" id="proofLine"></div>

      <div class="stage">
        <div class="goal-bar" id="goalBar"></div>
        <div id="boardMount" style="width:100%; display:flex; flex-direction:column; align-items:center; gap:8px;"></div>
        <div class="hint-box muted" id="hintBox"></div>
      </div>

      <div class="card-foot">
        <div class="foot-row">
          <div class="title-block">
            <h2 id="gameTitle"></h2>
            <p id="gamePitch"></p>
          </div>
        </div>
        <div class="foot-row">
          <div class="actions">
            <button class="btn" id="undoBtn" type="button">Undo</button>
            <button class="btn" id="resetBtn" type="button">Reset</button>
            <button class="btn" id="hintBtn" type="button">Hint</button>
          </div>
          <button class="btn primary" id="nextBtn" type="button">NEXT</button>
        </div>
      </div>
    </div>
  </div>

  <div class="verdict-card">
    <div class="verdict-head">
      Playtest Verdict <span id="verdictFor"></span>
    </div>
    <div class="verdict-pills" id="verdictPills">
      <button class="vpill" data-v="Ship it" type="button">Ship it</button>
      <button class="vpill" data-v="Tweak" type="button">Tweak</button>
      <button class="vpill" data-v="Homework" type="button">Homework</button>
      <button class="vpill" data-v="Confusing" type="button">Confusing</button>
    </div>
    <textarea class="verdict-note" id="verdictNote" rows="2" placeholder="Quick note on feel, clarity, or what surprised you..."></textarea>
    <div class="verdict-foot">
      <span class="copy-status" id="copyStatus"></span>
      <button class="btn" id="copyVerdictsBtn" type="button">Copy all verdicts</button>
    </div>
  </div>
</div>

<script>
const PACK = __PUZZLE_PACK_JSON__;

const state = {
  gameIdx: 0,
  boardIdx: 0,
  solvedMap: {},
  verdicts: {},
  elapsed: 0,
  timerId: null,
  controller: null,
};

function currentGame() { return PACK.puzzles[state.gameIdx]; }
function currentBoard() { return currentGame().boards[state.boardIdx]; }
function boardKey(gIdx, bIdx) { return `${PACK.puzzles[gIdx].meta.id}#${bIdx}`; }

function fmtTime(sec) {
  const m = Math.floor(sec / 60);
  const s = sec % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

function restartTimer() {
  if (state.timerId) clearInterval(state.timerId);
  state.elapsed = 0;
  document.getElementById('timerEl').textContent = '0:00';
  state.timerId = setInterval(() => {
    if (!state.solvedMap[boardKey(state.gameIdx, state.boardIdx)]) {
      state.elapsed += 1;
      document.getElementById('timerEl').textContent = fmtTime(state.elapsed);
    }
  }, 1000);
}

function setHint(text, tone = 'muted') {
  const el = document.getElementById('hintBox');
  el.textContent = text;
  el.className = `hint-box ${tone}`;
}

function markSolved() {
  const key = boardKey(state.gameIdx, state.boardIdx);
  if (!state.solvedMap[key]) {
    state.solvedMap[key] = state.elapsed;
  }
  setHint(`Solved in ${fmtTime(state.solvedMap[key])}! Tap NEXT for the next board.`, 'solved');
  renderBoardDots();
}

function clearSolved() {
  const key = boardKey(state.gameIdx, state.boardIdx);
  if (state.solvedMap[key] !== undefined) {
    delete state.solvedMap[key];
    renderBoardDots();
  }
}

function renderTabs() {
  const el = document.getElementById('gameTabs');
  el.innerHTML = '';
  PACK.puzzles.forEach((p, idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'tab' + (idx === state.gameIdx ? ' active' : '');
    const status = p.report.overall_status;
    const badgeCls = status === 'PASS' ? 'badge-pass' : (status === 'WARN' ? 'badge-warn' : 'badge-fail');
    const titleRow = document.createElement('div');
    titleRow.className = 'tab-title';
    const nameSpan = document.createElement('span');
    nameSpan.textContent = p.meta.name;
    const badgeSpan = document.createElement('span');
    badgeSpan.className = badgeCls;
    badgeSpan.textContent = status;
    titleRow.appendChild(nameSpan);
    titleRow.appendChild(badgeSpan);
    const sub = document.createElement('div');
    sub.className = 'tab-sub';
    sub.textContent = p.meta.renderer.replaceAll('_', ' ');
    btn.appendChild(titleRow);
    btn.appendChild(sub);
    btn.onclick = () => {
      state.gameIdx = idx;
      state.boardIdx = 0;
      renderAll();
    };
    el.appendChild(btn);
  });
}

function renderBoardDots() {
  const el = document.getElementById('boardDots');
  el.innerHTML = '';
  const g = currentGame();
  g.boards.forEach((b, idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    const isSolved = Boolean(state.solvedMap[boardKey(state.gameIdx, idx)]);
    btn.className = 'bdot' + (idx === state.boardIdx ? ' active' : '') + (isSolved ? ' solved' : '');
    btn.textContent = `${idx + 1} · ${b.label || b.tier}`;
    btn.onclick = () => {
      state.boardIdx = idx;
      renderBoard();
    };
    el.appendChild(btn);
  });
  document.getElementById('cardIndex').textContent =
    `${String(state.boardIdx + 1).padStart(2, '0')} / ${String(g.boards.length).padStart(2, '0')}`;
}

function renderVerdictUI() {
  const g = currentGame();
  const id = g.meta.id;
  const v = state.verdicts[id] || { choice: '', note: '' };
  document.getElementById('verdictFor').textContent = g.meta.name;
  document.getElementById('verdictNote').value = v.note || '';
  document.querySelectorAll('#verdictPills .vpill').forEach((btn) => {
    btn.classList.toggle('selected', btn.dataset.v === v.choice);
  });
}

function renderAll() {
  renderTabs();
  renderVerdictUI();
  renderBoard();
}

function renderBoard() {
  if (state.controller && typeof state.controller.destroy === 'function') {
    state.controller.destroy();
    state.controller = null;
  }
  const g = currentGame();
  const b = currentBoard();
  renderBoardDots();
  document.getElementById('kindPill').textContent = (g.meta.kind || 'think').toUpperCase();
  document.getElementById('goalBar').textContent = g.meta.goal_line;
  document.getElementById('gameTitle').textContent = g.meta.name;
  document.getElementById('gamePitch').textContent = g.meta.mechanic_pitch;

  const proofEl = document.getElementById('proofLine');
  proofEl.innerHTML = '';
  (b.proof_chips || []).forEach((c) => {
    const chip = document.createElement('span');
    chip.className = 'proof-chip';
    chip.textContent = c;
    proofEl.appendChild(chip);
  });

  const mount = document.getElementById('boardMount');
  mount.innerHTML = '';
  restartTimer();

  if (g.meta.renderer === 'grid_toggle') {
    state.controller = mountGridToggle(mount, b);
  } else if (g.meta.renderer === 'dual_token_move') {
    state.controller = mountDualTokenMove(mount, b);
  } else if (g.meta.renderer === 'edge_path') {
    state.controller = mountEdgePath(mount, b);
  } else {
    mount.textContent = `Unsupported renderer: ${g.meta.renderer}`;
  }
}

// =========================================================================
// Renderer 1: grid_toggle (Sunfall & shading/placement logic puzzles)
// =========================================================================
const SUN_SVG = `<svg class="glyph-svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="12" cy="12" r="4.2" fill="#D97706" stroke="#D97706"/><path stroke="#D97706" d="M12 2.5v2.5M12 19v2.5M2.5 12H5M19 12h2.5M5.3 5.3l1.8 1.8M16.9 16.9l1.8 1.8M18.7 5.3l-1.8 1.8M7.1 16.9l-1.8 1.8"/></svg>`;
const MOON_SVG = `<svg class="glyph-svg" viewBox="0 0 24 24" fill="none"><path d="M19 14.5A7.5 7.5 0 0 1 9.5 5a7.5 7.5 0 1 0 9.5 9.5Z" fill="var(--ink)" stroke="var(--ink)" stroke-width="1.6" stroke-linejoin="round"/></svg>`;
const MOON_LIT_SVG = `<svg class="glyph-svg" viewBox="0 0 24 24" fill="none"><path d="M19 14.5A7.5 7.5 0 0 1 9.5 5a7.5 7.5 0 1 0 9.5 9.5Z" fill="var(--success)" stroke="var(--success)" stroke-width="1.6" stroke-linejoin="round"/></svg>`;

function mountGridToggle(mount, board) {
  const h = board.height;
  const w = board.width;
  // 0 = empty, 1 = wall, 2 = dot (player note)
  const cells = Array.from({ length: h }, () => Array(w).fill(0));
  const history = [];
  let hintCell = null;

  const sunSet = new Set((board.suns || []).map(([r, c]) => `${r},${c}`));
  const moonSet = new Set((board.moons || []).map(([r, c]) => `${r},${c}`));
  const solSet = new Set((board.solution_walls || []).map(([r, c]) => `${r},${c}`));

  const frame = document.createElement('div');
  frame.className = 'board-frame';
  mount.appendChild(frame);

  setHint('Left numbers = walls per row. Walls cannot touch orthogonally. Tap: Wall -> Dot -> Clear.', 'muted');

  function computeShadow() {
    const shaded = Array.from({ length: h }, () => Array(w).fill(false));
    for (let c = 0; c < w; c++) {
      let blocked = false;
      for (let r = 0; r < h; r++) {
        if (cells[r][c] === 1) {
          blocked = true;
        } else if (blocked) {
          shaded[r][c] = true;
        }
      }
    }
    return shaded;
  }

  function hasAdjacentWall(r, c) {
    const dirs = [[1,0],[-1,0],[0,1],[0,-1]];
    return dirs.some(([dr, dc]) => {
      const nr = r + dr, nc = c + dc;
      return nr >= 0 && nr < h && nc >= 0 && nc < w && cells[nr][nc] === 1;
    });
  }

  function checkSolved(shaded) {
    for (let r = 0; r < h; r++) {
      let rowWalls = 0;
      for (let c = 0; c < w; c++) {
        if (cells[r][c] === 1) {
          rowWalls++;
          if (hasAdjacentWall(r, c)) return false;
          if (sunSet.has(`${r},${c}`) || moonSet.has(`${r},${c}`)) return false;
        }
      }
      if (board.row_counts && board.row_counts[r] !== null && rowWalls !== board.row_counts[r]) {
        return false;
      }
    }
    for (const key of sunSet) {
      const [r, c] = key.split(',').map(Number);
      if (shaded[r][c] || cells[r][c] === 1) return false;
    }
    for (const key of moonSet) {
      const [r, c] = key.split(',').map(Number);
      if (!shaded[r][c] || cells[r][c] === 1) return false;
    }
    return true;
  }

  function draw(justWon = false) {
    const shaded = computeShadow();
    frame.innerHTML = '';

    if (board.light_dir === 'down') {
      const strip = document.createElement('div');
      strip.className = 'sun-strip';
      strip.innerHTML = 'Sunlight shines straight down ↓';
      frame.appendChild(strip);
    }

    const grid = document.createElement('div');
    grid.className = 'grid-wrap';
    const hasRows = Array.isArray(board.row_counts);
    grid.style.gridTemplateColumns = hasRows ? `28px repeat(${w}, 1fr)` : `repeat(${w}, 1fr)`;

    for (let r = 0; r < h; r++) {
      if (hasRows) {
        const rc = document.createElement('div');
        const target = board.row_counts[r];
        const cur = cells[r].filter((v) => v === 1).length;
        rc.className = 'row-clue';
        if (target !== null) {
          rc.textContent = String(target);
          if (cur === target) rc.classList.add('ok');
          else if (cur > target) rc.classList.add('bad');
        } else {
          rc.textContent = '·';
          rc.style.color = 'var(--muted)';
        }
        grid.appendChild(rc);
      }
      for (let c = 0; c < w; c++) {
        const key = `${r},${c}`;
        const isSun = sunSet.has(key);
        const isMoon = moonSet.has(key);
        const val = cells[r][c];
        const cell = document.createElement('button');
        cell.type = 'button';
        cell.className = 'gcell';

        if (isSun || isMoon) cell.classList.add('locked');
        if (val === 1) cell.classList.add('wall');
        else if (val === 2 && !isSun && !isMoon) cell.classList.add('dot');
        if (shaded[r][c] && val !== 1) cell.classList.add('shaded');

        if (isSun) {
          cell.innerHTML = SUN_SVG;
          if (shaded[r][c]) cell.classList.add('conflict');
        } else if (isMoon) {
          cell.innerHTML = shaded[r][c] ? MOON_LIT_SVG : MOON_SVG;
          if (shaded[r][c]) cell.classList.add('satisfied');
        }

        if (val === 1 && hasAdjacentWall(r, c)) {
          cell.classList.add('conflict');
        }
        if (hintCell && hintCell[0] === r && hintCell[1] === c) {
          cell.classList.add('hint-ring');
        }
        if (justWon) cell.classList.add('win-pop');

        cell.onclick = () => {
          if (isSun || isMoon) return;
          hintCell = null;
          history.push(cells.map((row) => row.slice()));
          cells[r][c] = (cells[r][c] + 1) % 3;
          const sh = computeShadow();
          const won = checkSolved(sh);
          draw(won);
          if (won) markSolved();
          else {
            clearSolved();
            const anyBad = frame.querySelector('.conflict');
            if (anyBad) setHint('Rule conflict: walls cannot touch, and suns must stay lit.', 'error');
            else setHint('Tap to cycle Wall → Dot → Empty.', 'muted');
          }
        };
        cell.oncontextmenu = (e) => {
          e.preventDefault();
          if (isSun || isMoon) return;
          hintCell = null;
          history.push(cells.map((row) => row.slice()));
          cells[r][c] = cells[r][c] === 2 ? 0 : 2;
          draw(false);
        };
        grid.appendChild(cell);
      }
    }
    frame.appendChild(grid);
  }

  draw();
  return {
    destroy() {},
    undo() {
      if (!history.length) return;
      clearSolved();
      const prev = history.pop();
      for (let r = 0; r < h; r++) cells[r] = prev[r];
      hintCell = null;
      draw();
    },
    reset() {
      clearSolved();
      history.length = 0;
      for (let r = 0; r < h; r++) cells[r].fill(0);
      hintCell = null;
      setHint('Board reset.', 'muted');
      draw();
    },
    hint() {
      // First fix any wrong wall placed by the player
      for (let r = 0; r < h; r++) {
        for (let c = 0; c < w; c++) {
          const shouldWall = solSet.has(`${r},${c}`);
          if (cells[r][c] === 1 && !shouldWall) {
            hintCell = [r, c];
            setHint(`Hint: Remove the wall at row ${r + 1}, col ${c + 1}.`, '');
            draw();
            return;
          }
        }
      }
      // Otherwise reveal the earliest logical wall from solver hints
      const ordered = board.ordered_hints || [];
      for (const hItem of ordered) {
        const [r, c] = hItem.cell;
        if (hItem.value === 1 && cells[r][c] !== 1) {
          hintCell = [r, c];
          setHint(`Hint (${hItem.rule}): Place a wall at row ${r + 1}, col ${c + 1}.`, '');
          draw();
          return;
        }
      }
      for (const key of solSet) {
        const [r, c] = key.split(',').map(Number);
        if (cells[r][c] !== 1) {
          hintCell = [r, c];
          setHint(`Hint: A wall belongs at row ${r + 1}, col ${c + 1}.`, '');
          draw();
          return;
        }
      }
    },
  };
}

// =========================================================================
// Renderer 2: dual_token_move (Counterstep)
// =========================================================================
function mountDualTokenMove(mount, board) {
  const h = board.height;
  const w = board.width;
  const wallSet = new Set(board.walls.map(([r, c]) => `${r},${c}`));
  let posA = board.start_a.slice();
  let posB = board.start_b.slice();
  const goalA = board.goal_a;
  const goalB = board.goal_b;
  const history = [];
  let hintDir = null;

  const hud = document.createElement('div');
  hud.className = 'dual-hud';
  mount.appendChild(hud);

  const frame = document.createElement('div');
  frame.className = 'board-frame';
  mount.appendChild(frame);

  const legend = document.createElement('div');
  legend.className = 'legend';
  legend.innerHTML =
    '<span><i class="swatch-a"></i>Indigo follows tap</span>' +
    '<span><i class="swatch-b"></i>Ink moves opposite</span>';
  mount.appendChild(legend);

  const dpad = document.createElement('div');
  dpad.className = 'dpad';
  mount.appendChild(dpad);

  const DIRS = {
    U: [-1, 0],
    D: [1, 0],
    L: [0, -1],
    R: [0, 1],
  };
  const OPP = { U: 'D', D: 'U', L: 'R', R: 'L' };

  function stepOne(pos, dir) {
    const [dr, dc] = DIRS[dir];
    const nr = pos[0] + dr, nc = pos[1] + dc;
    if (nr < 0 || nr >= h || nc < 0 || nc >= w || wallSet.has(`${nr},${nc}`)) {
      return pos.slice();
    }
    return [nr, nc];
  }

  function applyDir(a, b, dir) {
    const na = stepOne(a, dir);
    const nb = stepOne(b, OPP[dir]);
    // Prevent discs swapping through or occupying the same cell
    if (na[0] === nb[0] && na[1] === nb[1]) return [a.slice(), b.slice()];
    if (na[0] === b[0] && na[1] === b[1] && nb[0] === a[0] && nb[1] === a[1]) {
      return [a.slice(), b.slice()];
    }
    return [na, nb];
  }

  function isGoal(a, b) {
    return a[0] === goalA[0] && a[1] === goalA[1] && b[0] === goalB[0] && b[1] === goalB[1];
  }

  function bfsNextMove(startA, startB) {
    const startKey = `${startA[0]},${startA[1]}|${startB[0]},${startB[1]}`;
    const q = [[startA, startB, null]];
    const seen = new Set([startKey]);
    let head = 0;
    while (head < q.length) {
      const [ca, cb, firstDir] = q[head++];
      if (isGoal(ca, cb)) return firstDir;
      for (const dir of ['U', 'D', 'L', 'R']) {
        const [na, nb] = applyDir(ca, cb, dir);
        const k = `${na[0]},${na[1]}|${nb[0]},${nb[1]}`;
        if (!seen.has(k)) {
          seen.add(k);
          q.push([na, nb, firstDir || dir]);
        }
      }
    }
    return null;
  }

  function doMove(dir) {
    const [na, nb] = applyDir(posA, posB, dir);
    if (na[0] === posA[0] && na[1] === posA[1] && nb[0] === posB[0] && nb[1] === posB[1]) {
      setHint('Blocked! Both discs hit a wall or each other.', 'error');
      return;
    }
    const aBlocked = na[0] === posA[0] && na[1] === posA[1];
    const bBlocked = nb[0] === posB[0] && nb[1] === posB[1];
    history.push([posA.slice(), posB.slice()]);
    posA = na;
    posB = nb;
    hintDir = null;
    const won = isGoal(posA, posB);
    draw();
    if (won) {
      markSolved();
    } else {
      clearSolved();
      if (aBlocked || bBlocked) {
        setHint('Wall catch! One disc held still while the other shifted.', '');
      } else {
        setHint('Use walls to catch one disc and shift their alignment.', 'muted');
      }
    }
  }

  function draw() {
    hud.innerHTML = `<span>Moves: <strong>${history.length}</strong></span><span>Par: <strong>${board.par}</strong></span>`;
    frame.innerHTML = '';
    const grid = document.createElement('div');
    grid.className = 'dual-grid';
    grid.style.gridTemplateColumns = `repeat(${w}, 1fr)`;

    for (let r = 0; r < h; r++) {
      for (let c = 0; c < w; c++) {
        const cell = document.createElement('div');
        cell.className = 'dcell';
        const isWall = wallSet.has(`${r},${c}`);
        if (isWall) {
          cell.classList.add('block');
        } else {
          const isGA = r === goalA[0] && c === goalA[1];
          const isGB = r === goalB[0] && c === goalB[1];
          const isPA = r === posA[0] && c === posA[1];
          const isPB = r === posB[0] && c === posB[1];
          if (isGA) {
            const t = document.createElement('div');
            t.className = 'target-a';
            cell.appendChild(t);
          }
          if (isGB) {
            const t = document.createElement('div');
            t.className = 'target-b';
            cell.appendChild(t);
          }
          if (isPA) {
            const d = document.createElement('div');
            d.className = 'disc-a';
            cell.appendChild(d);
            if (isGA) cell.classList.add('on-target');
          }
          if (isPB) {
            const d = document.createElement('div');
            d.className = 'disc-b';
            cell.appendChild(d);
            if (isGB) cell.classList.add('on-target');
          }
          // Tap cell adjacent to Indigo disc to move in that direction
          cell.onclick = () => {
            const dr = r - posA[0], dc = c - posA[1];
            if (dr === -1 && dc === 0) doMove('U');
            else if (dr === 1 && dc === 0) doMove('D');
            else if (dr === 0 && dc === -1) doMove('L');
            else if (dr === 0 && dc === 1) doMove('R');
          };
        }
        grid.appendChild(cell);
      }
    }
    frame.appendChild(grid);

    dpad.innerHTML = '';
    const layout = [
      null, ['U', '↑'], null,
      ['L', '←'], ['D', '↓'], ['R', '→'],
    ];
    for (const item of layout) {
      if (!item) {
        dpad.appendChild(document.createElement('div'));
        continue;
      }
      const [dir, label] = item;
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'dbtn' + (hintDir === dir ? ' hint-btn' : '');
      btn.textContent = label;
      btn.onclick = () => doMove(dir);
      dpad.appendChild(btn);
    }
  }

  let active = true;
  const keyHandler = (e) => {
    if (!active) return;
    if (document.activeElement && document.activeElement.tagName === 'TEXTAREA') return;
    const map = { ArrowUp: 'U', w: 'U', ArrowDown: 'D', s: 'D', ArrowLeft: 'L', a: 'L', ArrowRight: 'R', d: 'R' };
    if (map[e.key]) {
      e.preventDefault();
      doMove(map[e.key]);
    }
  };
  if (window._dualKeyHandler) window.removeEventListener('keydown', window._dualKeyHandler);
  window._dualKeyHandler = keyHandler;
  window.addEventListener('keydown', keyHandler);

  setHint('Tap arrows (or cells next to Indigo). Walls catch one disc!', 'muted');
  draw();

  return {
    destroy() {
      active = false;
      window.removeEventListener('keydown', keyHandler);
      if (window._dualKeyHandler === keyHandler) window._dualKeyHandler = null;
    },
    undo() {
      if (!history.length) return;
      clearSolved();
      const [pa, pb] = history.pop();
      posA = pa;
      posB = pb;
      hintDir = null;
      draw();
    },
    reset() {
      clearSolved();
      history.length = 0;
      posA = board.start_a.slice();
      posB = board.start_b.slice();
      hintDir = null;
      setHint('Board reset.', 'muted');
      draw();
    },
    hint() {
      const next = bfsNextMove(posA, posB);
      if (!next) {
        setHint('Already solved!', 'solved');
        return;
      }
      hintDir = next;
      const names = { U: 'Up (↑)', D: 'Down (↓)', L: 'Left (←)', R: 'Right (→)' };
      setHint(`Optimal next move from here: ${names[next]}.`, '');
      draw();
    },
  };
}

// =========================================================================
// Renderer 3: edge_path (paper-slicing region partition + edge counts)
// =========================================================================
function mountEdgePath(mount, board) {
  const rows = board.height; // cells
  const cols = board.width;
  const start = board.start; // [vr, vc]
  const exit = board.exit;   // [vr, vc]
  const solPath = board.solution_path; // [[vr,vc], ...]

  let path = [start.slice()];
  const history = [];
  let hintEdge = null;
  let dragging = false;

  const frame = document.createElement('div');
  frame.className = 'board-frame';
  mount.appendChild(frame);

  const cellGem = {};
  (board.gems || []).forEach((g) => { cellGem[`${g.r},${g.c}`] = g.kind; });
  const cellCount = {};
  (board.edge_counts || []).forEach((e) => { cellCount[`${e.r},${e.c}`] = e.count; });

  function edgeKey(a, b) {
    if (a[0] < b[0] || (a[0] === b[0] && a[1] < b[1])) return `${a[0]},${a[1]}-${b[0]},${b[1]}`;
    return `${b[0]},${b[1]}-${a[0]},${a[1]}`;
  }

  function currentEdgeSet() {
    const s = new Set();
    for (let i = 0; i < path.length - 1; i++) s.add(edgeKey(path[i], path[i + 1]));
    return s;
  }

  function cellTouchedCount(r, c, eSet) {
    let n = 0;
    if (eSet.has(edgeKey([r, c], [r, c + 1]))) n++;
    if (eSet.has(edgeKey([r + 1, c], [r + 1, c + 1]))) n++;
    if (eSet.has(edgeKey([r, c], [r + 1, c]))) n++;
    if (eSet.has(edgeKey([r, c + 1], [r + 1, c + 1]))) n++;
    return n;
  }

  function computeRegions(eSet) {
    const reg = Array.from({ length: rows }, () => Array(cols).fill(-1));
    let id = 0;
    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        if (reg[r][c] !== -1) continue;
        const q = [[r, c]];
        reg[r][c] = id;
        while (q.length) {
          const [cr, cc] = q.shift();
          // Up
          if (cr > 0 && reg[cr - 1][cc] === -1 && !eSet.has(edgeKey([cr, cc], [cr, cc + 1]))) {
            reg[cr - 1][cc] = id; q.push([cr - 1, cc]);
          }
          // Down
          if (cr + 1 < rows && reg[cr + 1][cc] === -1 && !eSet.has(edgeKey([cr + 1, cc], [cr + 1, cc + 1]))) {
            reg[cr + 1][cc] = id; q.push([cr + 1, cc]);
          }
          // Left
          if (cc > 0 && reg[cr][cc - 1] === -1 && !eSet.has(edgeKey([cr, cc], [cr + 1, cc]))) {
            reg[cr][cc - 1] = id; q.push([cr, cc - 1]);
          }
          // Right
          if (cc + 1 < cols && reg[cr][cc + 1] === -1 && !eSet.has(edgeKey([cr, cc + 1], [cr + 1, cc + 1]))) {
            reg[cr][cc + 1] = id; q.push([cr, cc + 1]);
          }
        }
        id++;
      }
    }
    return { reg, count: id };
  }

  function checkSolved(eSet) {
    const tip = path[path.length - 1];
    if (tip[0] !== exit[0] || tip[1] !== exit[1]) return false;
    // Check edge counts
    for (const key in cellCount) {
      const [r, c] = key.split(',').map(Number);
      if (cellTouchedCount(r, c, eSet) !== cellCount[key]) return false;
    }
    // Check gem separation
    const { reg } = computeRegions(eSet);
    const regKinds = {};
    for (const key in cellGem) {
      const [r, c] = key.split(',').map(Number);
      const rid = reg[r][c];
      const k = cellGem[key];
      if (regKinds[rid] && regKinds[rid] !== k) return false;
      regKinds[rid] = k;
    }
    return true;
  }

  function stepVertex(vr, vc) {
    const tip = path[path.length - 1];
    if (tip[0] === vr && tip[1] === vc) return;
    // Backtrack if tapping previous vertex
    if (path.length >= 2) {
      const prev = path[path.length - 2];
      if (prev[0] === vr && prev[1] === vc) {
        history.push(path.map((p) => p.slice()));
        path.pop();
        hintEdge = null;
        draw();
        return;
      }
    }
    // Trim back to an earlier vertex on the path if tapped
    const idx = path.findIndex((p) => p[0] === vr && p[1] === vc);
    if (idx !== -1) {
      history.push(path.map((p) => p.slice()));
      path = path.slice(0, idx + 1);
      hintEdge = null;
      draw();
      return;
    }
    // Must be adjacent to tip
    if (Math.abs(tip[0] - vr) + Math.abs(tip[1] - vc) !== 1) return;
    history.push(path.map((p) => p.slice()));
    path.push([vr, vc]);
    hintEdge = null;
    const eSet = currentEdgeSet();
    const won = checkSolved(eSet);
    draw();
    if (won) {
      markSolved();
    } else {
      clearSolved();
      if (vr === exit[0] && vc === exit[1]) {
        setHint('Reached exit, but a gem pair is unsplit or an edge count is off.', 'error');
      } else {
        setHint('Tap or drag to adjacent dots. Tap behind to backtrack.', 'muted');
      }
    }
  }

  function draw() {
    const eSet = currentEdgeSet();
    const { reg } = computeRegions(eSet);
    const pad = 28;
    const step = 72;
    const width = pad * 2 + cols * step;
    const height = pad * 2 + rows * step;
    const ns = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(ns, 'svg');
    svg.setAttribute('viewBox', `0 0 ${width} ${height}`);
    svg.classList.add('seam-svg');

    // Identify mixed regions for error highlighting
    const regKinds = {};
    const badRegs = new Set();
    for (const key in cellGem) {
      const [r, c] = key.split(',').map(Number);
      const rid = reg[r][c];
      const k = cellGem[key];
      if (regKinds[rid] && regKinds[rid] !== k) badRegs.add(rid);
      regKinds[rid] = k;
    }
    const atExit = path[path.length - 1][0] === exit[0] && path[path.length - 1][1] === exit[1];

    // 1. Cells
    for (let r = 0; r < rows; r++) {
      for (let c = 0; c < cols; c++) {
        const x = pad + c * step;
        const y = pad + r * step;
        const rect = document.createElementNS(ns, 'rect');
        rect.setAttribute('x', x + 4);
        rect.setAttribute('y', y + 4);
        rect.setAttribute('width', step - 8);
        rect.setAttribute('height', step - 8);
        rect.setAttribute('rx', 10);
        const rid = reg[r][c];
        const fill = (atExit && badRegs.has(rid))
          ? 'var(--error-soft)'
          : (rid % 2 === 1 ? 'var(--signal-soft)' : 'var(--cell-bg)');
        rect.setAttribute('fill', fill);
        rect.setAttribute('stroke', 'var(--hair)');
        rect.setAttribute('stroke-width', '1.5');
        svg.appendChild(rect);

        const cx = x + step / 2;
        const cy = y + step / 2;
        const gem = cellGem[`${r},${c}`];
        const cnt = cellCount[`${r},${c}`];

        if (gem) {
          const gy = cnt !== undefined ? cy - 10 : cy;
          const poly = document.createElementNS(ns, 'polygon');
          const d = 11;
          poly.setAttribute('points', `${cx},${gy - d} ${cx + d},${gy} ${cx},${gy + d} ${cx - d},${gy}`);
          if (gem === 'dark') {
            poly.setAttribute('fill', 'var(--ink)');
            poly.setAttribute('stroke', 'var(--ink)');
          } else {
            poly.setAttribute('fill', 'var(--card)');
            poly.setAttribute('stroke', 'var(--signal)');
          }
          poly.setAttribute('stroke-width', '2.5');
          svg.appendChild(poly);
        }

        if (cnt !== undefined) {
          const touched = cellTouchedCount(r, c, eSet);
          const txt = document.createElementNS(ns, 'text');
          txt.setAttribute('x', cx);
          txt.setAttribute('y', gem ? cy + 19 : cy + 6);
          txt.setAttribute('text-anchor', 'middle');
          txt.setAttribute('font-size', gem ? '15' : '19');
          txt.setAttribute('font-weight', '800');
          let color = 'var(--ink)';
          if (touched === cnt) color = 'var(--success)';
          else if (touched > cnt || (atExit && touched !== cnt)) color = 'var(--error)';
          txt.setAttribute('fill', color);
          txt.textContent = String(cnt);
          svg.appendChild(txt);
        }
      }
    }

    // 2. Grid tracks (clickable edges)
    const addTrack = (a, b) => {
      const x1 = pad + a[1] * step, y1 = pad + a[0] * step;
      const x2 = pad + b[1] * step, y2 = pad + b[0] * step;
      const line = document.createElementNS(ns, 'line');
      line.setAttribute('x1', x1); line.setAttribute('y1', y1);
      line.setAttribute('x2', x2); line.setAttribute('y2', y2);
      line.setAttribute('stroke', 'var(--hair)');
      line.setAttribute('stroke-width', '3');
      line.setAttribute('stroke-linecap', 'round');
      svg.appendChild(line);

      // Invisible fat hit area
      const hit = document.createElementNS(ns, 'line');
      hit.setAttribute('x1', x1); hit.setAttribute('y1', y1);
      hit.setAttribute('x2', x2); hit.setAttribute('y2', y2);
      hit.setAttribute('stroke', 'transparent');
      hit.setAttribute('stroke-width', '26');
      hit.style.cursor = 'pointer';
      hit.onclick = () => {
        const tip = path[path.length - 1];
        if (tip[0] === a[0] && tip[1] === a[1]) stepVertex(b[0], b[1]);
        else if (tip[0] === b[0] && tip[1] === b[1]) stepVertex(a[0], a[1]);
      };
      svg.appendChild(hit);
    };
    for (let vr = 0; vr <= rows; vr++) {
      for (let vc = 0; vc <= cols; vc++) {
        if (vc < cols) addTrack([vr, vc], [vr, vc + 1]);
        if (vr < rows) addTrack([vr, vc], [vr + 1, vc]);
      }
    }

    // 3. Hint segment
    if (hintEdge) {
      const [a, b] = hintEdge;
      const hl = document.createElementNS(ns, 'line');
      hl.setAttribute('x1', pad + a[1] * step); hl.setAttribute('y1', pad + a[0] * step);
      hl.setAttribute('x2', pad + b[1] * step); hl.setAttribute('y2', pad + b[0] * step);
      hl.setAttribute('stroke', 'var(--success)');
      hl.setAttribute('stroke-width', '7');
      hl.setAttribute('stroke-dasharray', '6 6');
      hl.setAttribute('stroke-linecap', 'round');
      svg.appendChild(hl);
    }

    // 4. Drawn seam path
    if (path.length >= 2) {
      const pts = path.map(([vr, vc]) => `${pad + vc * step},${pad + vr * step}`).join(' ');
      const pl = document.createElementNS(ns, 'polyline');
      pl.setAttribute('points', pts);
      pl.setAttribute('fill', 'none');
      pl.setAttribute('stroke', 'var(--signal)');
      pl.setAttribute('stroke-width', '6.5');
      pl.setAttribute('stroke-linejoin', 'round');
      pl.setAttribute('stroke-linecap', 'round');
      svg.appendChild(pl);
    }

    // 5. Vertices (Start, Exit, Tip, and tappable dots)
    const tip = path[path.length - 1];
    for (let vr = 0; vr <= rows; vr++) {
      for (let vc = 0; vc <= cols; vc++) {
        const cx = pad + vc * step;
        const cy = pad + vr * step;
        const isStart = vr === start[0] && vc === start[1];
        const isExit = vr === exit[0] && vc === exit[1];
        const isTip = vr === tip[0] && vc === tip[1];
        const isAdj = Math.abs(tip[0] - vr) + Math.abs(tip[1] - vc) === 1;

        const g = document.createElementNS(ns, 'g');
        g.classList.add('seam-node');

        const dot = document.createElementNS(ns, 'circle');
        dot.setAttribute('cx', cx);
        dot.setAttribute('cy', cy);
        if (isStart) {
          dot.setAttribute('r', '10');
          dot.setAttribute('fill', 'var(--signal)');
        } else if (isExit) {
          dot.setAttribute('r', '10');
          dot.setAttribute('fill', 'var(--card)');
          dot.setAttribute('stroke', 'var(--signal)');
          dot.setAttribute('stroke-width', '3.5');
        } else if (isTip) {
          dot.setAttribute('r', '7.5');
          dot.setAttribute('fill', 'var(--signal)');
          dot.setAttribute('stroke', 'var(--card)');
          dot.setAttribute('stroke-width', '2');
        } else {
          dot.setAttribute('r', isAdj ? '5.5' : '3.5');
          dot.setAttribute('fill', isAdj ? 'var(--signal)' : 'var(--muted)');
          dot.setAttribute('opacity', isAdj ? '0.65' : '0.45');
        }
        g.appendChild(dot);

        // Large touch target
        const hit = document.createElementNS(ns, 'circle');
        hit.setAttribute('cx', cx);
        hit.setAttribute('cy', cy);
        hit.setAttribute('r', '22');
        hit.setAttribute('fill', 'transparent');
        hit.onpointerdown = (e) => {
          e.preventDefault();
          dragging = true;
          stepVertex(vr, vc);
        };
        hit.onpointerenter = () => {
          if (dragging) stepVertex(vr, vc);
        };
        g.appendChild(hit);
        svg.appendChild(g);
      }
    }

    frame.innerHTML = '';
    frame.appendChild(svg);
  }

  const pointerUpHandler = () => { dragging = false; };
  window.addEventListener('pointerup', pointerUpHandler);
  setHint('Start at the filled dot ● and draw one seam to the ring ◎.', 'muted');
  draw();

  return {
    destroy() {
      window.removeEventListener('pointerup', pointerUpHandler);
    },
    undo() {
      if (!history.length) return;
      clearSolved();
      path = history.pop();
      hintEdge = null;
      draw();
    },
    reset() {
      clearSolved();
      history.length = 0;
      path = [start.slice()];
      hintEdge = null;
      setHint('Seam reset.', 'muted');
      draw();
    },
    hint() {
      // Find first divergence from unique solution path
      let match = 0;
      while (
        match < path.length &&
        match < solPath.length &&
        path[match][0] === solPath[match][0] &&
        path[match][1] === solPath[match][1]
      ) {
        match++;
      }
      if (match < path.length) {
        hintEdge = [solPath[match - 1], solPath[match]];
        setHint(`Backtrack to step ${match} and follow the green dashed seam.`, '');
      } else if (match < solPath.length) {
        hintEdge = [solPath[match - 1], solPath[match]];
        setHint('Follow the green dashed edge next.', '');
      }
      draw();
    },
  };
}

// =========================================================================
// Global controls & Verdict persistence
// =========================================================================
document.getElementById('undoBtn').onclick = () => state.controller && state.controller.undo();
document.getElementById('resetBtn').onclick = () => state.controller && state.controller.reset();
document.getElementById('hintBtn').onclick = () => state.controller && state.controller.hint();
document.getElementById('nextBtn').onclick = () => {
  const g = currentGame();
  if (state.boardIdx + 1 < g.boards.length) {
    state.boardIdx += 1;
  } else {
    state.gameIdx = (state.gameIdx + 1) % PACK.puzzles.length;
    state.boardIdx = 0;
  }
  renderAll();
};

document.getElementById('themeBtn').onclick = () => {
  const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
  document.documentElement.setAttribute('data-theme', isDark ? 'light' : 'dark');
  document.getElementById('themeBtn').textContent = isDark ? 'Dark mode' : 'Paper mode';
};

document.querySelectorAll('#verdictPills .vpill').forEach((btn) => {
  btn.onclick = () => {
    const id = currentGame().meta.id;
    state.verdicts[id] = state.verdicts[id] || { choice: '', note: '' };
    state.verdicts[id].choice = btn.dataset.v;
    renderVerdictUI();
  };
});

document.getElementById('verdictNote').oninput = (e) => {
  const id = currentGame().meta.id;
  state.verdicts[id] = state.verdicts[id] || { choice: '', note: '' };
  state.verdicts[id].note = e.target.value;
};

document.getElementById('copyVerdictsBtn').onclick = async () => {
  const lines = PACK.puzzles.map((p) => {
    const v = state.verdicts[p.meta.id] || {};
    const solved = p.boards.filter((_, i) => Boolean(state.solvedMap[`${p.meta.id}#${i}`])).length;
    return `- ${p.meta.name}: ${v.choice || 'Unrated'} (${solved}/${p.boards.length} solved)${v.note ? ': ' + v.note : ''}`;
  });
  const text = `Playtest verdicts:\n${lines.join('\n')}`;
  try {
    await navigator.clipboard.writeText(text);
    document.getElementById('copyStatus').textContent = 'Copied to clipboard!';
  } catch {
    prompt('Copy your verdicts:', text);
  }
};

renderAll();
</script>
</body>
</html>
"""
