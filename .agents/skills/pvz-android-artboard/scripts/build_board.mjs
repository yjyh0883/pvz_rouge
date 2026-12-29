import fs from 'node:fs';
import path from 'node:path';

const outDir = path.resolve(process.argv[2] || 'tmp/android_board');
const manifestPath = path.join(outDir, 'manifest.json');
if (!fs.existsSync(manifestPath)) {
  console.error(`[build_board] manifest.json not found: ${manifestPath}`);
  process.exit(1);
}

const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const embeddedJson = JSON.stringify(manifest).replace(/<\/script/gi, '<\\/script');

const html = `<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PVZ Roguelike · Android 设备画板 (${manifest.device.resolution[0]}×${manifest.device.resolution[1]})</title>
<style>
  :root {
    --bg: #0f1115;
    --surface: #171a21;
    --surface-2: #1f242e;
    --border: #2c3340;
    --text: #edf1f7;
    --muted: #98a2b3;
    --accent: #68d391;
    --warn: #f59e0b;
    --err: #ef4444;
    --info: #38bdf8;
    --mag: #e879f9;
    --card-min: 520px;
  }
  * { box-sizing: border-box; }
  html, body {
    margin: 0; padding: 0;
    background: var(--bg);
    color: var(--text);
    font-family: "Segoe UI", "Microsoft YaHei UI", "PingFang SC", system-ui, sans-serif;
    min-height: 100vh;
  }
  body.noscroll { overflow: hidden; }

  /* Studio dot grid background */
  .studio-bg {
    background-color: var(--bg);
    background-image: radial-gradient(rgba(255,255,255,0.06) 1px, transparent 1px);
    background-size: 24px 24px;
  }

  /* Sticky Top Toolbar */
  .toolbar {
    position: sticky; top: 0; z-index: 40;
    background: rgba(18, 21, 27, 0.94);
    backdrop-filter: blur(10px);
    border-bottom: 1px solid var(--border);
    padding: 12px 18px;
    display: flex; flex-direction: column; gap: 10px;
  }
  .toolbar-row {
    display: flex; align-items: center; justify-content: space-between;
    gap: 12px; flex-wrap: wrap;
  }
  .brand {
    display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
  }
  .brand h1 {
    margin: 0; font-size: 16px; font-weight: 700; letter-spacing: 0.2px;
  }
  .spec-pill {
    font-size: 12px; color: #dbeafe;
    background: rgba(56, 189, 248, 0.14);
    border: 1px solid rgba(56, 189, 248, 0.35);
    border-radius: 999px; padding: 3px 10px;
    font-variant-numeric: tabular-nums;
  }
  .kpis { display: flex; gap: 8px; flex-wrap: wrap; align-items: center; }
  .kpi {
    font-size: 12px; font-variant-numeric: tabular-nums;
    background: var(--surface-2); border: 1px solid var(--border);
    border-radius: 8px; padding: 4px 10px; color: var(--muted);
  }
  .kpi b { color: var(--text); margin-left: 3px; }
  .kpi.ok b { color: var(--accent); }
  .kpi.warn b { color: var(--warn); }
  .kpi.err b { color: var(--err); }

  .controls-group { display: flex; gap: 6px; flex-wrap: wrap; align-items: center; }
  .chip {
    cursor: pointer; user-select: none;
    border: 1px solid var(--border);
    background: var(--surface-2);
    color: var(--muted);
    font-size: 12px; padding: 5px 10px;
    border-radius: 8px; transition: 0.14s;
    display: inline-flex; align-items: center; gap: 5px;
  }
  .chip:hover { color: var(--text); border-color: #4b5563; }
  .chip.active {
    background: rgba(104, 211, 145, 0.16);
    border-color: rgba(104, 211, 145, 0.55);
    color: #dcfce7;
  }
  .chip.toggle.active-warn {
    background: rgba(245, 158, 11, 0.18);
    border-color: rgba(245, 158, 11, 0.65);
    color: #fef3c7;
  }
  .chip.toggle.active-err {
    background: rgba(232, 121, 249, 0.18);
    border-color: rgba(232, 121, 249, 0.65);
    color: #fae8ff;
  }
  .chip.toggle.active-safe {
    background: rgba(239, 68, 68, 0.18);
    border-color: rgba(239, 68, 68, 0.6);
    color: #fee2e2;
  }
  .chip.toggle.active-bezel {
    background: rgba(56, 189, 248, 0.18);
    border-color: rgba(56, 189, 248, 0.55);
    color: #e0f2fe;
  }
  .size-picker {
    display: inline-flex; align-items: center; gap: 6px;
    background: var(--surface-2); border: 1px solid var(--border);
    border-radius: 8px; padding: 3px 8px; font-size: 12px; color: var(--muted);
  }
  .size-btn {
    border: none; background: transparent; color: var(--muted);
    cursor: pointer; font-size: 12px; padding: 2px 7px; border-radius: 5px;
  }
  .size-btn:hover { color: var(--text); }
  .size-btn.active { background: #334155; color: #fff; }

  /* Artboard Grid */
  .board {
    padding: 22px 18px 48px;
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(var(--card-min), 1fr));
    gap: 22px;
    align-items: start;
  }
  .board.single-col {
    grid-template-columns: minmax(0, 1240px);
    justify-content: center;
  }
  .artboard-card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: 14px;
    padding: 12px;
    display: flex; flex-direction: column; gap: 10px;
    box-shadow: 0 12px 30px rgba(0,0,0,0.35);
    transition: border-color 0.15s, transform 0.15s;
  }
  .artboard-card:hover {
    border-color: #475569;
  }
  .card-head {
    display: flex; justify-content: space-between; align-items: flex-start; gap: 10px;
  }
  .card-title-wrap { min-width: 0; }
  .card-title {
    font-size: 14px; font-weight: 700; display: flex; align-items: center; gap: 6px; flex-wrap: wrap;
  }
  .cat-tag {
    font-size: 11px; font-weight: 500; color: #cbd5e1;
    background: #272f3d; border: 1px solid #394457; border-radius: 5px; padding: 1px 6px;
  }
  .ref-tag {
    font-size: 11px; font-weight: 600; color: #fde68a;
    background: rgba(245, 158, 11, 0.16); border: 1px solid rgba(245, 158, 11, 0.45);
    border-radius: 5px; padding: 1px 6px;
  }
  .card-id { font-size: 11px; color: var(--muted); font-family: ui-monospace, Consolas, monospace; margin-top: 2px; }
  .btn-inspect {
    cursor: pointer; white-space: nowrap;
    background: #253042; color: #e2e8f0; border: 1px solid #3b4b66;
    border-radius: 7px; padding: 5px 10px; font-size: 12px;
  }
  .btn-inspect:hover { background: #33435c; border-color: #60a5fa; }

  /* Android Landscape Device Frame */
  .device-stage {
    position: relative;
    cursor: zoom-in;
    border-radius: 10px;
    background: #07080a;
    transition: padding 0.15s, border-radius 0.15s;
  }
  body.show-bezel .device-stage {
    padding: 9px 11px;
    border-radius: 24px;
    background: linear-gradient(145deg, #272c35, #12151a 55%, #1e232b);
    box-shadow: inset 0 0 0 2px rgba(255,255,255,0.08), 0 8px 22px rgba(0,0,0,0.65);
  }
  .screen-wrap {
    position: relative;
    width: 100%;
    overflow: hidden;
    border-radius: 4px;
    background: #000;
  }
  body.show-bezel .screen-wrap {
    border-radius: 16px;
    box-shadow: inset 0 0 0 1px rgba(255,255,255,0.12);
  }
  .screen-wrap img {
    display: block; width: 100%; height: auto;
    user-select: none; -webkit-user-drag: none;
  }
  .overlay-svg {
    position: absolute; inset: 0; width: 100%; height: 100%;
    pointer-events: none;
  }
  .punch-hole {
    display: none;
    position: absolute;
    left: 2.3%;
    top: 50%;
    transform: translate(-50%, -50%);
    width: 1.55%;
    aspect-ratio: 1 / 1;
    border-radius: 50%;
    background: radial-gradient(circle at 38% 38%, #1e293b 0%, #05070a 62%, #000 100%);
    box-shadow: 0 0 0 1.5px rgba(255,255,255,0.14);
    pointer-events: none;
    z-index: 4;
  }
  body.show-bezel .punch-hole { display: block; }
  .gesture-pill {
    display: none;
    position: absolute;
    left: 50%; bottom: 1.3%;
    transform: translateX(-50%);
    width: 17%; height: 3px;
    border-radius: 999px;
    background: rgba(255,255,255,0.42);
    pointer-events: none;
    z-index: 4;
  }
  body.show-bezel .gesture-pill { display: block; }

  .card-foot {
    display: flex; flex-wrap: wrap; gap: 6px; align-items: center;
  }
  .badge {
    font-size: 11px; border-radius: 6px; padding: 2px 7px;
    font-variant-numeric: tabular-nums; border: 1px solid transparent;
  }
  .badge.ok { background: rgba(104, 211, 145, 0.14); color: #bbf7d0; border-color: rgba(104, 211, 145, 0.35); }
  .badge.warn { background: rgba(245, 158, 11, 0.15); color: #fde68a; border-color: rgba(245, 158, 11, 0.4); }
  .badge.err { background: rgba(239, 68, 68, 0.16); color: #fecaca; border-color: rgba(239, 68, 68, 0.45); }
  .badge.mag { background: rgba(232, 121, 249, 0.16); color: #f5d0fe; border-color: rgba(232, 121, 249, 0.45); }
  .badge.neutral { background: #232936; color: #cbd5e1; border-color: #353e50; }

  /* Lightbox Inspector */
  .lightbox {
    position: fixed; inset: 0; z-index: 100;
    background: rgba(8, 10, 14, 0.96);
    display: none; flex-direction: column;
  }
  .lightbox.open { display: flex; }
  .lb-bar {
    display: flex; align-items: center; justify-content: space-between;
    gap: 12px; padding: 10px 16px;
    background: #141820; border-bottom: 1px solid var(--border);
    flex-wrap: wrap;
  }
  .lb-title { font-size: 14px; font-weight: 700; display: flex; align-items: center; gap: 8px; }
  .lb-coords {
    font-family: ui-monospace, Consolas, monospace; font-size: 12px; color: #93c5fd;
    background: #0d1117; border: 1px solid #2b3545; border-radius: 6px; padding: 3px 9px;
    min-width: 265px; text-align: center;
  }
  .lb-body {
    flex: 1; display: grid; grid-template-columns: 1fr 330px; min-height: 0;
  }
  .lb-canvas-area {
    overflow: auto; position: relative;
    display: flex; align-items: center; justify-content: center;
    padding: 20px;
  }
  .lb-canvas-area.zoomed {
    align-items: flex-start; justify-content: flex-start;
  }
  .lb-frame {
    position: relative; flex-shrink: 0;
    background: #000;
    box-shadow: 0 20px 60px rgba(0,0,0,0.75);
  }
  .lb-frame img { display: block; width: 100%; height: 100%; user-select: none; }
  .lb-sidebar {
    background: #141820; border-left: 1px solid var(--border);
    display: flex; flex-direction: column; min-height: 0;
  }
  .lb-side-head {
    padding: 12px 14px; border-bottom: 1px solid var(--border);
    font-size: 13px; font-weight: 700; display: flex; justify-content: space-between; align-items: center;
  }
  .lb-issues {
    flex: 1; overflow-y: auto; padding: 10px;
    display: flex; flex-direction: column; gap: 7px;
  }
  .issue-item {
    background: #1b202b; border: 1px solid #2d3647; border-radius: 8px;
    padding: 8px 10px; cursor: pointer; font-size: 12px; transition: 0.12s;
  }
  .issue-item:hover { border-color: #60a5fa; background: #222938; }
  .issue-item.selected { border-color: #38bdf8; box-shadow: 0 0 0 1px #38bdf8; }
  .issue-item .i-top { display: flex; justify-content: space-between; gap: 6px; margin-bottom: 3px; }
  .issue-item .i-msg { font-weight: 600; color: #f1f5f9; }
  .issue-item .i-txt { color: #cbd5e1; margin-bottom: 2px; word-break: break-all; }
  .issue-item .i-path { color: var(--muted); font-family: ui-monospace, Consolas, monospace; font-size: 10.5px; word-break: break-all; }
  .empty-state {
    padding: 20px; text-align: center; color: var(--accent); font-size: 13px;
  }

  /* Pulse highlight for selected audit box */
  @keyframes boxPulse {
    0%, 100% { stroke-opacity: 1; fill-opacity: 0.25; }
    50% { stroke-opacity: 0.45; fill-opacity: 0.08; }
  }
  .pulse-box { animation: boxPulse 0.9s ease-in-out infinite; }
  .empty-grid {
    grid-column: 1 / -1; text-align: center; padding: 60px 20px; color: var(--muted); font-size: 14px;
  }
  @media (max-width: 960px) {
    .lb-body { grid-template-columns: 1fr; grid-template-rows: 1fr 240px; }
    .lb-sidebar { border-left: none; border-top: 1px solid var(--border); }
  }
</style>
</head>
<body class="studio-bg show-bezel">

<header class="toolbar">
  <div class="toolbar-row">
    <div class="brand">
      <h1>PVZ Roguelike · Android 设备画板</h1>
      <span class="spec-pill" id="specPill"></span>
    </div>
    <div class="kpis" id="kpiBar"></div>
  </div>
  <div class="toolbar-row">
    <div class="controls-group" id="catFilters"></div>
    <div class="controls-group">
      <button class="chip toggle active-bezel" id="togBezel">📱 手机边框 & 挖孔</button>
      <button class="chip toggle active-safe" id="togSafe">📐 安全区 & 1280×720 线</button>
      <button class="chip toggle" id="togFont">🔤 小字标注 (&lt;18px)</button>
      <button class="chip toggle" id="togLayout">⚠ 重叠 / 越界标注</button>
      <div class="size-picker">
        <span>画板宽度</span>
        <button class="size-btn" data-size="400">小</button>
        <button class="size-btn active" data-size="560">中</button>
        <button class="size-btn" data-size="780">大</button>
        <button class="size-btn" data-size="single">单列大图</button>
      </div>
    </div>
  </div>
</header>

<main class="board" id="boardGrid"></main>

<div class="lightbox" id="lightbox">
  <div class="lb-bar">
    <div class="lb-title">
      <button class="chip" id="lbPrev">← 上一张</button>
      <span id="lbTitle"></span>
      <button class="chip" id="lbNext">下一张 →</button>
    </div>
    <div class="lb-coords" id="lbCoords">移动鼠标查看物理 / 逻辑坐标</div>
    <div class="controls-group">
      <button class="chip" data-zoom="fit">适应窗口</button>
      <button class="chip" data-zoom="0.5">50%</button>
      <button class="chip" data-zoom="0.75">75%</button>
      <button class="chip" data-zoom="1">100% (1:1)</button>
      <button class="chip" data-zoom="1.5">150%</button>
      <button class="chip toggle active-safe" id="lbTogSafe">安全区</button>
      <button class="chip toggle active-warn" id="lbTogFont">小字</button>
      <button class="chip toggle active-err" id="lbTogLayout">布局告警</button>
      <button class="chip" id="lbClose">关闭 (Esc)</button>
    </div>
  </div>
  <div class="lb-body">
    <div class="lb-canvas-area studio-bg" id="lbCanvasArea">
      <div class="lb-frame" id="lbFrame">
        <img id="lbImg" alt="">
        <svg class="overlay-svg" id="lbSvg"></svg>
      </div>
    </div>
    <aside class="lb-sidebar">
      <div class="lb-side-head">
        <span>UI 体检诊断列表</span>
        <span id="lbIssueCount" style="color:var(--muted);font-weight:500;"></span>
      </div>
      <div class="lb-issues" id="lbIssues"></div>
    </aside>
  </div>
</div>

<script>
window.ANDROID_BOARD_DATA = ${embeddedJson};
</script>
<script>
(() => {
  const DATA = window.ANDROID_BOARD_DATA;
  const DEV = DATA.device;
  const PHYS_W = DEV.resolution[0];
  const PHYS_H = DEV.resolution[1];
  const LOG_W = DEV.logical_size[0];
  const LOG_H = DEV.logical_size[1];
  const SAFE_L = Number(DEV.safe_margins.left || 0);
  const SAFE_T = Number(DEV.safe_margins.top || 0);
  const SAFE_R = Number(DEV.safe_margins.right || 0);
  const SAFE_B = Number(DEV.safe_margins.bottom || 0);
  const STAGE_X = Math.round(SAFE_L + Math.max(0, (Math.max(1280, LOG_W - SAFE_L - SAFE_R) - 1280) * 0.5));
  const SCREENS = DATA.screens || [];

  const state = {
    category: '全部',
    onlyIssues: false,
    showBezel: true,
    showSafe: true,
    showFont: false,
    showLayout: false,
    lbShowSafe: true,
    lbShowFont: true,
    lbShowLayout: true,
    lbIndex: -1,
    lbZoom: 'fit',
    selectedIssueIdx: -1,
  };

  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));

  // Device spec pill
  document.getElementById('specPill').textContent =
    \`\${PHYS_W}×\${PHYS_H} · 逻辑 \${LOG_W}×\${LOG_H} · \${DEV.aspect_ratio.toFixed(2)}:1 · 左挖孔 \${SAFE_L}px · 字号 \${DEV.font_preset}(\${DEV.font_scale}×)\`;

  // KPI summary
  let cleanCnt = 0, totalFontSmall = 0, totalLayoutErr = 0, totalSafe = 0;
  for (const s of SCREENS) {
    const sm = s.audit.summary;
    totalFontSmall += sm.font_small_count;
    totalLayoutErr += sm.overlap_count + sm.out_of_bounds_count;
    totalSafe += sm.safe_area_count;
    if (sm.issue_count === 0) cleanCnt++;
  }
  document.getElementById('kpiBar').innerHTML = \`
    <span class="kpi">画面 <b>\${SCREENS.length}</b></span>
    <span class="kpi ok">零告警 <b>\${cleanCnt}</b></span>
    <span class="kpi \${totalFontSmall ? 'warn' : 'ok'}">小字(&lt;18px) <b>\${totalFontSmall}</b></span>
    <span class="kpi \${totalLayoutErr ? 'err' : 'ok'}">重叠/越界 <b>\${totalLayoutErr}</b></span>
    <span class="kpi \${totalSafe ? 'warn' : 'ok'}">侵入挖孔 <b>\${totalSafe}</b></span>
  \`;

  // Categories
  const cats = ['全部', ...Array.from(new Set(SCREENS.map((s) => s.category)))];
  const catBox = document.getElementById('catFilters');
  function renderCats() {
    catBox.innerHTML = cats.map((c) =>
      \`<button class="chip \${(!state.onlyIssues && state.category === c) ? 'active' : ''}" data-cat="\${esc(c)}">\${esc(c)}</button>\`
    ).join('') + \`<button class="chip \${state.onlyIssues ? 'active' : ''}" data-only-issues="1">仅看有告警</button>\`;
  }
  catBox.addEventListener('click', (e) => {
    const btn = e.target.closest('button');
    if (!btn) return;
    if (btn.dataset.onlyIssues) {
      state.onlyIssues = !state.onlyIssues;
    } else if (btn.dataset.cat) {
      state.onlyIssues = false;
      state.category = btn.dataset.cat;
    }
    renderCats();
    renderBoard();
  });

  function buildOverlaySvg(screen, opts) {
    const parts = [];
    if (opts.safe) {
      const id = 'stripe-' + screen.id;
      parts.push(\`<defs><pattern id="\${id}" width="10" height="10" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="10" height="10" fill="rgba(239,68,68,0.14)"/><line x1="0" y1="0" x2="0" y2="10" stroke="rgba(248,113,113,0.45)" stroke-width="3"/></pattern></defs>\`);
      if (SAFE_L > 0) {
        parts.push(\`<rect x="0" y="0" width="\${SAFE_L}" height="\${LOG_H}" fill="url(#\${id})"/>\`);
        parts.push(\`<line x1="\${SAFE_L}" y1="0" x2="\${SAFE_L}" y2="\${LOG_H}" stroke="#f87171" stroke-width="2" stroke-dasharray="6 4"/>\`);
        parts.push(\`<text x="6" y="20" fill="#fecaca" font-size="11" font-family="monospace">SAFE \${SAFE_L}</text>\`);
      }
      if (SAFE_R > 0) {
        parts.push(\`<rect x="\${LOG_W - SAFE_R}" y="0" width="\${SAFE_R}" height="\${LOG_H}" fill="url(#\${id})"/>\`);
      }
      // 1280x720 centered reference frame
      parts.push(\`<rect x="\${STAGE_X}" y="1" width="1280" height="\${LOG_H - 2}" fill="none" stroke="rgba(56,189,248,0.55)" stroke-width="1.6" stroke-dasharray="8 6"/>\`);
      parts.push(\`<text x="\${STAGE_X + 8}" y="\${LOG_H - 10}" fill="rgba(186,230,253,0.85)" font-size="11" font-family="monospace">1280×720 居中基准 (x=\${STAGE_X})</text>\`);
    }

    const issues = screen.audit.issues || [];
    issues.forEach((it, idx) => {
      const isSelected = opts.selectedIdx === idx;
      const isFont = it.type === 'font_small';
      const isLayout = it.type === 'overlap' || it.type === 'out_of_bounds' || it.type === 'safe_area' || it.type === 'text_clip';
      if (!isSelected && !((isFont && opts.font) || (isLayout && opts.layout))) return;
      const [x, y, w, h] = it.rect || [0, 0, 0, 0];
      if (w <= 0 || h <= 0) return;
      let stroke = '#f59e0b', fill = 'rgba(245,158,11,0.12)', tagText = '';
      if (it.type === 'font_small') {
        stroke = it.severity === 'error' ? '#ef4444' : '#f59e0b';
        fill = it.severity === 'error' ? 'rgba(239,68,68,0.16)' : 'rgba(245,158,11,0.12)';
        tagText = \`\${it.font_size}px\`;
      } else if (it.type === 'overlap') {
        stroke = '#e879f9'; fill = 'rgba(232,121,249,0.22)'; tagText = '重叠';
      } else if (it.type === 'out_of_bounds') {
        stroke = '#ef4444'; fill = 'rgba(239,68,68,0.22)'; tagText = '越界';
      } else if (it.type === 'safe_area') {
        stroke = '#fb7185'; fill = 'rgba(251,113,133,0.18)'; tagText = '挖孔';
      } else if (it.type === 'text_clip') {
        stroke = '#38bdf8'; fill = 'rgba(56,189,248,0.15)'; tagText = '截断';
      }
      const cls = isSelected ? ' class="pulse-box"' : '';
      const sw = isSelected ? 3.2 : 1.8;
      parts.push(\`<rect\${cls} x="\${x}" y="\${y}" width="\${w}" height="\${h}" fill="\${fill}" stroke="\${stroke}" stroke-width="\${sw}" rx="2"/>\`);
      if (tagText) {
        const ty = y > 16 ? y - 14 : y + 2;
        const tw = Math.max(30, tagText.length * 8 + 8);
        parts.push(\`<rect x="\${x}" y="\${ty}" width="\${tw}" height="14" rx="3" fill="\${stroke}"/>\`);
        parts.push(\`<text x="\${x + 4}" y="\${ty + 10.5}" fill="#0b0e14" font-size="10" font-weight="700" font-family="monospace">\${esc(tagText)}</text>\`);
      }
    });
    return parts.join('');
  }

  function renderBadges(sm) {
    const out = [];
    if (sm.min_font_size > 0) {
      out.push(\`<span class="badge \${sm.min_font_size < 15 ? 'err' : (sm.min_font_size < 18 ? 'warn' : 'ok')}">最小字号 \${sm.min_font_size}px</span>\`);
    }
    if (sm.font_small_count > 0) out.push(\`<span class="badge warn">小字 \${sm.font_small_count}</span>\`);
    if (sm.overlap_count > 0) out.push(\`<span class="badge mag">重叠 \${sm.overlap_count}</span>\`);
    if (sm.out_of_bounds_count > 0) out.push(\`<span class="badge err">越界 \${sm.out_of_bounds_count}</span>\`);
    if (sm.safe_area_count > 0) out.push(\`<span class="badge err">侵入挖孔 \${sm.safe_area_count}</span>\`);
    if (sm.text_clip_count > 0) out.push(\`<span class="badge neutral">可能截断 \${sm.text_clip_count}</span>\`);
    if (sm.issue_count === 0) out.push(\`<span class="badge ok">✓ 布局与字号无告警</span>\`);
    return out.join('');
  }

  const grid = document.getElementById('boardGrid');
  function renderBoard() {
    const list = SCREENS.filter((s) => {
      if (state.onlyIssues && s.audit.summary.issue_count === 0) return false;
      if (!state.onlyIssues && state.category !== '全部' && s.category !== state.category) return false;
      return true;
    });
    if (!list.length) {
      grid.innerHTML = '<div class="empty-grid">当前筛选条件下没有画面</div>';
      return;
    }
    grid.innerHTML = list.map((s) => {
      const realIdx = SCREENS.indexOf(s);
      const svgContent = buildOverlaySvg(s, {safe: state.showSafe, font: state.showFont, layout: state.showLayout, selectedIdx: -1});
      return \`
        <article class="artboard-card" data-idx="\${realIdx}">
          <div class="card-head">
            <div class="card-title-wrap">
              <div class="card-title">
                <span>\${esc(s.title)}</span>
                <span class="cat-tag">\${esc(s.category)}</span>
                \${s.ref_note ? \`<span class="ref-tag">\${esc(s.ref_note)}</span>\` : ''}
              </div>
              <div class="card-id">\${esc(s.id)} · \${PHYS_W}×\${PHYS_H}</div>
            </div>
            <button class="btn-inspect" data-open="\${realIdx}">1:1 精检</button>
          </div>
          <div class="device-stage" data-open="\${realIdx}">
            <div class="screen-wrap" style="aspect-ratio:\${PHYS_W}/\${PHYS_H};">
              <img src="\${esc(s.image)}" alt="\${esc(s.title)}" loading="lazy">
              <svg class="overlay-svg" viewBox="0 0 \${LOG_W} \${LOG_H}" preserveAspectRatio="none">\${svgContent}</svg>
              <div class="punch-hole" title="模拟前置挖孔摄像头"></div>
              <div class="gesture-pill"></div>
            </div>
          </div>
          <div class="card-foot">\${renderBadges(s.audit.summary)}</div>
        </article>
      \`;
    }).join('');
  }

  grid.addEventListener('click', (e) => {
    const target = e.target.closest('[data-open]');
    if (!target) return;
    openLightbox(Number(target.dataset.open));
  });

  // Global toggles
  function bindToggle(id, key, activeCls) {
    const el = document.getElementById(id);
    el.addEventListener('click', () => {
      state[key] = !state[key];
      el.classList.toggle(activeCls, state[key]);
      if (key === 'showBezel') document.body.classList.toggle('show-bezel', state.showBezel);
      else renderBoard();
    });
  }
  bindToggle('togBezel', 'showBezel', 'active-bezel');
  bindToggle('togSafe', 'showSafe', 'active-safe');
  bindToggle('togFont', 'showFont', 'active-warn');
  bindToggle('togLayout', 'showLayout', 'active-err');

  document.querySelectorAll('.size-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('.size-btn').forEach((b) => b.classList.remove('active'));
      btn.classList.add('active');
      const sz = btn.dataset.size;
      if (sz === 'single') {
        grid.classList.add('single-col');
      } else {
        grid.classList.remove('single-col');
        document.documentElement.style.setProperty('--card-min', sz + 'px');
      }
    });
  });

  // Lightbox
  const lb = document.getElementById('lightbox');
  const lbImg = document.getElementById('lbImg');
  const lbSvg = document.getElementById('lbSvg');
  const lbFrame = document.getElementById('lbFrame');
  const lbArea = document.getElementById('lbCanvasArea');
  const lbIssues = document.getElementById('lbIssues');
  const lbCoords = document.getElementById('lbCoords');

  function applyLbZoom() {
    if (state.lbIndex < 0) return;
    if (state.lbZoom === 'fit') {
      lbArea.classList.remove('zoomed');
      const maxW = Math.max(320, lbArea.clientWidth - 40);
      const maxH = Math.max(200, lbArea.clientHeight - 40);
      const ratio = Math.min(maxW / PHYS_W, maxH / PHYS_H);
      lbFrame.style.width = Math.round(PHYS_W * ratio) + 'px';
      lbFrame.style.height = Math.round(PHYS_H * ratio) + 'px';
    } else {
      const z = Number(state.lbZoom);
      lbArea.classList.add('zoomed');
      lbFrame.style.width = Math.round(PHYS_W * z) + 'px';
      lbFrame.style.height = Math.round(PHYS_H * z) + 'px';
    }
    document.querySelectorAll('[data-zoom]').forEach((b) => {
      b.classList.toggle('active', b.dataset.zoom === String(state.lbZoom));
    });
  }

  function renderLbSvg() {
    if (state.lbIndex < 0) return;
    const s = SCREENS[state.lbIndex];
    lbSvg.setAttribute('viewBox', \`0 0 \${LOG_W} \${LOG_H}\`);
    lbSvg.innerHTML = buildOverlaySvg(s, {
      safe: state.lbShowSafe,
      font: state.lbShowFont,
      layout: state.lbShowLayout,
      selectedIdx: state.selectedIssueIdx,
    });
  }

  function renderLbIssues() {
    const s = SCREENS[state.lbIndex];
    const issues = s.audit.issues || [];
    document.getElementById('lbIssueCount').textContent = \`共 \${s.audit.summary.issue_count} 项\`;
    if (!issues.length) {
      lbIssues.innerHTML = '<div class="empty-state">✓ 本画面未检测到小字、重叠、越界或挖孔侵入告警。</div>';
      return;
    }
    const typeLabel = {
      font_small: '字号偏小', overlap: '重叠', out_of_bounds: '越界',
      safe_area: '侵入挖孔', text_clip: '可能截断',
    };
    lbIssues.innerHTML = issues.map((it, idx) => \`
      <div class="issue-item \${state.selectedIssueIdx === idx ? 'selected' : ''}" data-iidx="\${idx}">
        <div class="i-top">
          <span class="i-msg">\${esc(typeLabel[it.type] || it.type)} · \${esc(it.message)}</span>
        </div>
        \${it.text ? \`<div class="i-txt">“\${esc(it.text)}”</div>\` : ''}
        <div class="i-path">\${esc(it.node_path)}</div>
      </div>
    \`).join('');
  }

  function openLightbox(idx) {
    state.lbIndex = (idx + SCREENS.length) % SCREENS.length;
    state.selectedIssueIdx = -1;
    const s = SCREENS[state.lbIndex];
    document.getElementById('lbTitle').textContent = \`[\${state.lbIndex + 1}/\${SCREENS.length}] \${s.title} (\${s.id})\`;
    lbImg.src = s.image;
    lb.classList.add('open');
    document.body.classList.add('noscroll');
    applyLbZoom();
    renderLbSvg();
    renderLbIssues();
  }

  function closeLightbox() {
    lb.classList.remove('open');
    document.body.classList.remove('noscroll');
    state.lbIndex = -1;
  }

  lbIssues.addEventListener('click', (e) => {
    const item = e.target.closest('[data-iidx]');
    if (!item) return;
    const idx = Number(item.dataset.iidx);
    state.selectedIssueIdx = (state.selectedIssueIdx === idx) ? -1 : idx;
    renderLbIssues();
    renderLbSvg();
  });

  lbFrame.addEventListener('mousemove', (e) => {
    const rect = lbFrame.getBoundingClientRect();
    const rx = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width));
    const ry = Math.max(0, Math.min(1, (e.clientY - rect.top) / rect.height));
    const px = Math.round(rx * PHYS_W), py = Math.round(ry * PHYS_H);
    const lx = Math.round(rx * LOG_W), ly = Math.round(ry * LOG_H);
    lbCoords.textContent = \`物理 (\${px}, \${py}) · 逻辑 (\${lx}, \${ly})\`;
  });
  lbFrame.addEventListener('mouseleave', () => {
    lbCoords.textContent = '移动鼠标查看物理 / 逻辑坐标';
  });

  document.getElementById('lbClose').addEventListener('click', closeLightbox);
  document.getElementById('lbPrev').addEventListener('click', () => openLightbox(state.lbIndex - 1));
  document.getElementById('lbNext').addEventListener('click', () => openLightbox(state.lbIndex + 1));
  document.querySelectorAll('[data-zoom]').forEach((b) => {
    b.addEventListener('click', () => { state.lbZoom = b.dataset.zoom; applyLbZoom(); });
  });
  function bindLbToggle(id, key, cls) {
    const el = document.getElementById(id);
    el.addEventListener('click', () => {
      state[key] = !state[key];
      el.classList.toggle(cls, state[key]);
      renderLbSvg();
    });
  }
  bindLbToggle('lbTogSafe', 'lbShowSafe', 'active-safe');
  bindLbToggle('lbTogFont', 'lbShowFont', 'active-warn');
  bindLbToggle('lbTogLayout', 'lbShowLayout', 'active-err');

  window.addEventListener('resize', () => { if (state.lbIndex >= 0 && state.lbZoom === 'fit') applyLbZoom(); });
  window.addEventListener('keydown', (e) => {
    if (state.lbIndex < 0) return;
    if (e.key === 'Escape') closeLightbox();
    else if (e.key === 'ArrowLeft') openLightbox(state.lbIndex - 1);
    else if (e.key === 'ArrowRight') openLightbox(state.lbIndex + 1);
  });

  renderCats();
  renderBoard();
})();
</script>
</body>
</html>
`;

const outHtml = path.join(outDir, 'board.html');
fs.writeFileSync(outHtml, html, 'utf8');
console.log(`[build_board] OK -> ${outHtml} (${manifest.screens.length} screens)`);
