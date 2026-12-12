/* Dashboard core - Faza Al-Farabi portfolio
   State, tabs, filter bar, KPI tiles, chart/table cards and ECharts helpers shared by all three dashboards.
   Every chart re-renders from one filter state, so the numbers on a page always agree. */
(function () {
  'use strict';
  const D = (window.D = {});
  const doc = document;
  const el = (tag, cls, text) => { const e = doc.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  D.el = el; D.esc = esc;

  /* ---------------- icons (static strings only) ---------------- */
  const svg = p => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${p}</svg>`;
  D.icon = {
    up: svg('<path d="M7 17 17 7"/><path d="M8 7h9v9"/>'),
    down: svg('<path d="M7 7l10 10"/><path d="M17 8v9H8"/>'),
    chart: svg('<path d="M4 20V10"/><path d="M10 20V4"/><path d="M16 20v-7"/><path d="M21 20H3"/>'),
    table: svg('<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 10h18M3 15h18M9 4v16"/>'),
    sun: svg('<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>'),
    moon: svg('<path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"/>'),
    github: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 .5a11.5 11.5 0 0 0-3.64 22.41c.58.1.79-.25.79-.56v-2c-3.2.7-3.88-1.37-3.88-1.37-.53-1.34-1.29-1.7-1.29-1.7-1.05-.72.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.77 2.71 1.26 3.37.96.1-.75.4-1.26.73-1.55-2.56-.29-5.25-1.28-5.25-5.69 0-1.26.45-2.29 1.19-3.1-.12-.29-.52-1.47.11-3.06 0 0 .97-.31 3.17 1.18a11 11 0 0 1 5.77 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.23 2.77.11 3.06.74.81 1.19 1.84 1.19 3.1 0 4.42-2.7 5.39-5.27 5.68.41.36.78 1.06.78 2.14v3.17c0 .31.21.67.8.56A11.5 11.5 0 0 0 12 .5z"/></svg>',
    linkedin: '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M20.45 20.45h-3.56v-5.57c0-1.33-.02-3.04-1.85-3.04-1.86 0-2.14 1.45-2.14 2.94v5.67H9.35V9h3.41v1.56h.05c.48-.9 1.64-1.85 3.37-1.85 3.6 0 4.27 2.37 4.27 5.46v6.28zM5.34 7.43a2.07 2.07 0 1 1 0-4.13 2.07 2.07 0 0 1 0 4.13zM7.12 20.45H3.56V9h3.56v11.45zM22.22 0H1.77C.79 0 0 .77 0 1.73v20.54C0 23.23.79 24 1.77 24h20.45c.98 0 1.78-.77 1.78-1.73V1.73C24 .77 23.2 0 22.22 0z"/></svg>',
    info: svg('<circle cx="12" cy="12" r="9"/><path d="M12 16v-4M12 8h.01"/>'),
    check: svg('<path d="M20 6 9 17l-5-5"/>'),
    x: svg('<path d="M18 6 6 18M6 6l12 12"/>'),
    alert: svg('<path d="M12 9v4M12 17h.01"/><path d="M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z"/>')
  };

  /* ---------------- formatting ---------------- */
  const NF = {};
  const nf = (min, max = min) => NF[min + ':' + max] || (NF[min + ':' + max] = new Intl.NumberFormat('en-US', { minimumFractionDigits: min, maximumFractionDigits: max }));
  D.cur = '$';
  const F = (D.fmt = {
    int: v => nf(0).format(Math.round(v)),
    num: (v, d = 1) => nf(d).format(v),
    pct: (r, d = 1) => (r == null || !isFinite(r) ? '–' : nf(d).format(r * 100) + '%'),
    pp: (r, d = 1) => (r >= 0 ? '+' : '−') + nf(d).format(Math.abs(r * 100)) + ' pp',
    signedPct: (r, d = 0) => (r >= 0 ? '+' : '−') + nf(d).format(Math.abs(r * 100)) + '%',
    compact(v, d = 1) {
      const a = Math.abs(v);
      if (a >= 1e9) return nf(d).format(v / 1e9) + 'B';
      if (a >= 1e6) return nf(d).format(v / 1e6) + 'M';
      if (a >= 1e5) return nf(0).format(v / 1e3) + 'K';
      if (a >= 1e4) return nf(0, 1).format(v / 1e3) + 'K';
      return nf(0).format(v);
    },
    axis(v) {
      const a = Math.abs(v);
      if (a >= 1e6) return nf(0, 1).format(v / 1e6) + 'M';
      if (a >= 1e4) return nf(0).format(v / 1e3) + 'K';
      return nf(0).format(v);
    },
    money: (v, d = 2) => D.cur + F.compact(v, d),
    money0: v => D.cur + nf(0).format(Math.round(v)),
    money2: v => D.cur + nf(2).format(v)
  });

  /* ---------------- theme tokens ---------------- */
  const mq = window.matchMedia ? window.matchMedia('(prefers-color-scheme: dark)') : { matches: false, addEventListener() {} };
  let saved = null;
  try { saved = localStorage.getItem('fa-dash-theme'); } catch (e) { /* storage blocked */ }
  if (saved === 'dark' || saved === 'light') doc.documentElement.dataset.theme = saved;
  D.isDark = () => (doc.documentElement.dataset.theme ? doc.documentElement.dataset.theme === 'dark' : mq.matches);
  const SEQ = ['#cce3fd', '#b6d5f8', '#9dc8f7', '#84b9f3', '#6aabf1', '#519ced', '#338ced', '#257de0', '#2370cd', '#1b64be', '#1757ac', '#0f4a96', '#0e3d7e'];
  let T = {};
  function readTokens() {
    const cs = getComputedStyle(doc.documentElement);
    const g = n => cs.getPropertyValue(n).trim();
    const dark = D.isDark();
    T = {
      dark, font: g('--font'), plane: g('--plane'), surface: g('--surface'), ink: g('--ink'), ink2: g('--ink-2'), ink3: g('--ink-3'),
      spark: g('--spark'), grid: g('--grid'), axis: g('--axis'), border: g('--border'), accent: g('--accent'),
      s: [1, 2, 3, 4, 5, 6, 7, 8].map(i => g('--s' + i)), critical: g('--critical'), good: g('--good-text'), bad: g('--bad-text'),
      seq: dark ? SEQ.slice(1).reverse() : SEQ.slice(0, 12),
      // diverging red <-> neutral <-> blue (5 steps) used for 1-5 star review mixes
      div5: dark ? ['#eb6263', '#8e3d3e', '#4a4a4a', '#1f5fae', '#6aabf1'] : ['#d93b3c', '#f3a3a3', '#d6d6d6', '#84b9f3', '#2370cd'],
      neutral: dark ? '#5a5a5a' : '#c9c9c9'
    };
    D.T = T;
  }
  D.hexA = (hex, a) => {
    const h = hex.replace('#', '');
    const n = parseInt(h.length === 3 ? h.split('').map(c => c + c).join('') : h, 16);
    return `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`;
  };
  D.textOn = hex => {          // white or near-black label inside a fill, by luminance
    const h = hex.replace('#', ''); const n = parseInt(h, 16);
    const [r, g, b] = [(n >> 16) & 255, (n >> 8) & 255, n & 255].map(v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
    const L = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    return (1.05) / (L + 0.05) >= 3.2 ? '#ffffff' : '#0b0b0b';
  };
  D.seqColor = t => { const s = T.seq; const i = Math.max(0, Math.min(s.length - 1, Math.round(t * (s.length - 1)))); return s[i]; };

  /* ---------------- ECharts building blocks ---------------- */
  D.grid = o => Object.assign({ left: 4, right: 14, top: 36, bottom: 2, containLabel: true }, o);
  D.legend = o => Object.assign({ top: 0, left: 0, itemWidth: 10, itemHeight: 10, itemGap: 16, icon: 'roundRect',
    textStyle: { color: T.ink2, fontSize: 12, fontFamily: T.font }, inactiveColor: T.axis }, o);
  D.catAxis = (data, o = {}) => Object.assign({
    type: 'category', data, axisTick: { show: false }, axisLine: { lineStyle: { color: T.axis } },
    axisLabel: Object.assign({ color: T.ink2, fontSize: 11, hideOverlap: true, fontFamily: T.font }, o.axisLabel || {})
  }, o, { axisLabel: Object.assign({ color: T.ink2, fontSize: 11, hideOverlap: true, fontFamily: T.font }, o.axisLabel || {}) });
  D.valAxis = (o = {}) => Object.assign({
    type: 'value', splitLine: { lineStyle: { color: T.grid, width: 1 } }, axisLine: { show: false }, axisTick: { show: false },
    axisLabel: { color: T.ink2, fontSize: 11, fontFamily: T.font, hideOverlap: true, formatter: o.fmt || F.axis }
  }, o, { axisLabel: Object.assign({ color: T.ink2, fontSize: 11, fontFamily: T.font, hideOverlap: true, formatter: o.fmt || F.axis }, o.axisLabel || {}) });
  D.tooltip = o => Object.assign({
    trigger: 'axis', confine: true, backgroundColor: T.surface, borderColor: T.border, borderWidth: 1, padding: [10, 12],
    extraCssText: 'box-shadow:var(--tip-shadow);border-radius:10px;', textStyle: { color: T.ink, fontFamily: T.font, fontSize: 12 },
    axisPointer: { type: 'line', lineStyle: { color: T.axis, width: 1 }, shadowStyle: { color: D.hexA(T.dark ? '#ffffff' : '#000000', 0.035) } },
    transitionDuration: 0.15
  }, o);
  /** Tooltip body: values lead, names follow, line keys for series. rows: [{color, value, name, sq}] */
  D.tip = (head, rows, foot) => {
    let h = '<div class="tt">';
    if (head) h += `<div class="tt-h">${esc(head)}</div>`;
    for (const r of rows) {
      h += `<div class="tt-r">${r.color ? `<i class="key${r.sq ? ' sq' : ''}" style="background:${r.color}"></i>` : ''}<b>${esc(r.value)}</b><span>${esc(r.name || '')}</span></div>`;
    }
    if (foot) h += `<div class="tt-f">${esc(foot)}</div>`;
    return h + '</div>';
  };
  D.bar = o => {
    const horiz = !!o.horizontal; delete o.horizontal;
    const stacked = !!o.stack;
    return Object.assign({
      type: 'bar', barMaxWidth: 24,
      itemStyle: Object.assign(stacked ? { borderRadius: 0, borderColor: T.surface, borderWidth: 1 } : { borderRadius: horiz ? [0, 4, 4, 0] : [4, 4, 0, 0] }, o.itemStyle || {}),
      emphasis: { focus: 'none', itemStyle: { opacity: 0.85 } }
    }, o, { itemStyle: Object.assign(stacked ? { borderRadius: 0, borderColor: T.surface, borderWidth: 1 } : { borderRadius: horiz ? [0, 4, 4, 0] : [4, 4, 0, 0] }, { color: o.color }, o.itemStyle || {}) });
  };
  D.line = o => {
    const s = Object.assign({
      type: 'line', symbol: 'circle', symbolSize: 8, showSymbol: false, smooth: false, connectNulls: false,
      lineStyle: { width: 2, color: o.color, cap: 'round', join: 'round' },
      itemStyle: { color: o.color, borderColor: T.surface, borderWidth: 2 },
      emphasis: { focus: 'none', scale: 1.25 }
    }, o);
    if (o.area) { s.areaStyle = { color: D.hexA(o.color, 0.1) }; delete s.area; }
    return s;
  };
  D.valueLabel = (fmt, pos = 'top', o = {}) => Object.assign({ show: true, position: pos, color: T.ink, fontSize: 11, fontWeight: 600, fontFamily: T.font, formatter: p => fmt(Array.isArray(p.value) ? p.value[p.encode && p.encode.x ? 0 : 1] : p.value) }, o);
  D.markLabel = text => ({ show: true, formatter: text, color: T.ink2, fontSize: 11, fontFamily: T.font, fontWeight: 600 });

  /* Brazil-style tile grid / any tile map: tiles [{code, x, y, value, sub}] */
  D.tileMap = (tiles, o) => {
    const vals = tiles.filter(t => t.value != null && isFinite(t.value)).map(t => t.value);
    const lo = o.min != null ? o.min : Math.min(...vals), hi = o.max != null ? o.max : Math.max(...vals);
    const cols = Math.max(...tiles.map(t => t.x)) + 1, rows = Math.max(...tiles.map(t => t.y)) + 1;
    const data = tiles.map(t => [t.x, t.y, t.value, t.code, t.sub || '']);
    const empty = T.dark ? '#242424' : '#f1f1f1';
    return {
      animation: false,
      tooltip: D.tooltip({ trigger: 'item', formatter: p => D.tip(o.name(p.data[3]), [{ value: p.data[2] == null ? 'No orders' : o.fmt(p.data[2]), name: o.metric }], p.data[4] || (o.clickHint || null)) }),
      grid: { left: 0, right: 0, top: 4, bottom: 34 },
      xAxis: { type: 'value', min: -0.5, max: cols - 0.5, show: false },
      yAxis: { type: 'value', min: -0.5, max: rows - 0.5, inverse: true, show: false },
      series: [{
        type: 'custom', data, cursor: o.onClick ? 'pointer' : 'default',
        renderItem: (params, api) => {
          const cs = params.coordSys, x = api.value(0), y = api.value(1), v = api.value(2), code = data[params.dataIndex][3];
          const cell = Math.min(cs.width / cols, cs.height / rows), size = cell - 5;
          if (!(size > 2)) return null;
          const ox = cs.x + (cs.width - cell * cols) / 2, oy = cs.y + (cs.height - cell * rows) / 2;
          const cx = ox + (x + 0.5) * cell, cy = oy + (y + 0.5) * cell;
          const t = v == null || !isFinite(v) ? null : (hi === lo ? 1 : (v - lo) / (hi - lo));
          const fill = t == null ? empty : D.seqColor(o.reverse ? 1 - t : t);
          const sel = o.selected === code;
          return {
            type: 'group', children: [
              { type: 'rect', shape: { x: cx - size / 2, y: cy - size / 2, width: size, height: size, r: Math.max(4, size / 7) },
                style: { fill, stroke: sel ? T.ink : null, lineWidth: sel ? 2.5 : 0 }, emphasis: { style: { stroke: T.ink, lineWidth: 1.5 } } },
              { type: 'text', x: cx, y: cy, silent: true, style: { text: code, fill: t == null ? T.ink3 : D.textOn(fill), font: `650 ${Math.max(9, Math.min(13, size / 3))}px ${T.font}`, align: 'center', verticalAlign: 'middle' } }
            ]
          };
        }
      }],
      graphic: [{
        type: 'group', left: 'center', bottom: 4, children: [
          { type: 'text', style: { text: o.fmt(o.reverse ? hi : lo), fill: T.ink2, font: `11px ${T.font}` }, left: 0, top: 0 },
          ...T.seq.map((c, i) => ({ type: 'rect', shape: { x: 46 + i * 14, y: 1, width: 13, height: 10, r: 2 }, style: { fill: o.reverse ? T.seq[T.seq.length - 1 - i] : c } })),
          { type: 'text', style: { text: o.fmt(o.reverse ? lo : hi), fill: T.ink2, font: `11px ${T.font}` }, x: 46 + T.seq.length * 14 + 6, y: 0 }
        ]
      }]
    };
  };


  /* Heat grid on category axes: cells [[xi, yi, value]]; text inside when it fits */
  D.heatmap = (xLabels, yLabels, cells, o) => {
    const vals = cells.map(c => c[2]).filter(v => v != null && isFinite(v));
    const lo = o.min != null ? o.min : Math.min(...vals), hi = o.max != null ? o.max : Math.max(...vals);
    return {
      tooltip: D.tooltip({ trigger: 'item', formatter: p => o.tip(p.data) }),
      grid: D.grid(Object.assign({ top: 8, bottom: 2 }, o.grid || {})),
      xAxis: D.catAxis(xLabels, { position: o.xTop ? 'top' : 'bottom', axisLine: { show: false }, axisLabel: Object.assign({ interval: 0 }, o.xLabel || {}) }),
      yAxis: D.catAxis(yLabels, { inverse: true, axisLine: { show: false }, axisLabel: { color: T.ink, fontSize: 12 } }),
      series: [{
        type: 'custom', data: cells,
        renderItem: (params, api) => {
          const v = api.value(2); const c = api.coord([api.value(0), api.value(1)]); const s = api.size([1, 1]);
          const w = s[0] - 3, h = s[1] - 3; if (!(w > 1 && h > 1)) return null; const t = v == null || !isFinite(v) ? null : (hi === lo ? 1 : (v - lo) / (hi - lo));
          const fill = t == null ? (T.dark ? '#242424' : '#f1f1f1') : D.seqColor(t);
          const kids = [{ type: 'rect', shape: { x: c[0] - w / 2, y: c[1] - h / 2, width: w, height: h, r: Math.min(5, w / 4, h / 4) }, style: { fill }, emphasis: { style: { stroke: T.ink, lineWidth: 1.5 } } }];
          if (o.label && w > 34 && h > 16 && t != null) kids.push({ type: 'text', x: c[0], y: c[1], silent: true, style: { text: o.label(v), fill: D.textOn(fill), font: `600 11px ${T.font}`, align: 'center', verticalAlign: 'middle' } });
          return { type: 'group', children: kids };
        }
      }]
    };
  };

  /* ---------------- small DOM builders ---------------- */
  D.table = (head, rows, align) => {
    const wrap = el('div', 'tbl-wrap'); const t = el('table', 'tbl');
    const thead = el('thead'); const tr = el('tr');
    head.forEach(h => tr.appendChild(el('th', null, h))); thead.appendChild(tr); t.appendChild(thead);
    const tb = el('tbody');
    rows.forEach(r => { const row = el('tr'); r.forEach((c, i) => { const td = el('td', null, c); if (align && align[i]) td.style.textAlign = align[i]; row.appendChild(td); }); tb.appendChild(row); });
    t.appendChild(tb); wrap.appendChild(t); return wrap;
  };
  D.segbar = (parts, fmtShare) => {
    const box = el('div'); const bar = el('div', 'segbar'); const total = parts.reduce((a, p) => a + p.value, 0);
    parts.forEach(p => {
      if (!p.value) return;
      const share = p.value / total; const d = el('div');
      d.style.flex = String(share); d.style.background = p.color;
      if (D.textOn(p.color) !== '#ffffff') d.classList.add('dark-text');
      const label = fmtShare ? fmtShare(share) : F.pct(share, 0);
      if (share > 0.07) d.textContent = label;
      d.title = `${p.label}: ${label}${p.extra ? ' · ' + p.extra : ''}`; d.tabIndex = 0; d.setAttribute('aria-label', d.title);
      bar.appendChild(d);
    });
    const lg = el('div', 'legend-html');
    parts.forEach(p => { const s = el('span'); const i = el('i'); i.style.background = p.color; s.appendChild(i); s.appendChild(doc.createTextNode(p.label)); lg.appendChild(s); });
    box.appendChild(bar); box.appendChild(lg); return box;
  };
  function sparkSVG(values) {
    let a = 0, b = values.length - 1;
    while (a < b && (values[a] == null || !isFinite(values[a]))) a++;
    while (b > a && (values[b] == null || !isFinite(values[b]))) b--;
    values = values.slice(a, b + 1);
    const ok = values.map((x, i) => [x, i]).filter(p => p[0] != null && isFinite(p[0]));
    if (ok.length < 2) return null;
    const W = 200, H = 30, lo = Math.min(...ok.map(p => p[0])), hi = Math.max(...ok.map(p => p[0])), span = hi - lo || 1, n = values.length - 1 || 1;
    const P = (x, i) => [(i / n * W).toFixed(1), (H - 4 - ((x - lo) / span) * (H - 8)).toFixed(1)];
    let d = '', pen = false;
    values.forEach((x, i) => { if (x == null || !isFinite(x)) { pen = false; return; } const p = P(x, i); d += (pen ? 'L' : 'M') + p[0] + ' ' + p[1] + ' '; pen = true; });
    const last = P(ok[ok.length - 1][0], ok[ok.length - 1][1]);
    const dot = `M${last[0]} ${last[1]}h0.01`;
    return `<svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="none" aria-hidden="true"><path d="${d}" fill="none" stroke="${T.spark}" stroke-width="1.5" vector-effect="non-scaling-stroke" stroke-linejoin="round" stroke-linecap="round"/>` +
      `<path d="${dot}" stroke="${T.surface}" stroke-width="11" stroke-linecap="round" vector-effect="non-scaling-stroke"/><path d="${dot}" stroke="${T.accent}" stroke-width="7" stroke-linecap="round" vector-effect="non-scaling-stroke"/></svg>`;
  }

  /* ---------------- app scaffolding ---------------- */
  const tabs = []; const cards = []; const kpiDefs = {}; const extras = {};
  let cfg = null, ctx = null, active = null;
  const dirty = new Set();
  D.state = {};
  D.card = def => { def.controls = def.controls || []; def.ctl = {}; def.controls.forEach(c => (def.ctl[c.key] = c.value)); def.view = 'chart'; cards.push(def); return def; };
  D.kpis = (tab, fn) => { kpiDefs[tab] = fn; };
  D.after = (tab, fn) => { extras[tab] = fn; };

  D.init = c => {
    cfg = c; D.cur = c.currency || '$';
    readTokens();
    c.filters.forEach(f => { if (f.type === 'period') { D.state.from = f.presets[0].from; D.state.to = f.presets[0].to; } else D.state[f.key] = 'all'; });
    D.defaults = Object.assign({}, D.state);
  };

  function buildFilters() {
    const bar = doc.getElementById('filters'); bar.textContent = '';
    const row = el('div', 'filter-row wrap'); bar.appendChild(row);
    const live = el('div', 'filter-row'); live.style.flex = '1'; live.style.padding = '0';
    const staticNote = el('div', 'static-note'); staticNote.innerHTML = D.icon.info; staticNote.appendChild(el('span', null, ''));
    row.appendChild(live); row.appendChild(staticNote);
    const ctrls = [];
    cfg.filters.forEach(f => {
      if (f.type === 'period') {
        const g = el('div', 'f-group'); g.appendChild(el('span', 'f-label', f.label || 'Period'));
        const seg = el('div', 'seg'); seg.setAttribute('role', 'group'); seg.setAttribute('aria-label', 'Period presets');
        f.presets.forEach(p => {
          const b = el('button', null, p.label); b.type = 'button';
          b.addEventListener('click', () => D.set({ from: p.from, to: p.to })); seg.appendChild(b);
          ctrls.push(() => b.setAttribute('aria-pressed', String(D.state.from === p.from && D.state.to === p.to)));
        });
        g.appendChild(seg);
        const mk = (key, aria) => {
          const s = el('select', 'sel'); s.setAttribute('aria-label', aria);
          f.labels.forEach((l, i) => { const o = el('option', null, f.fmt ? f.fmt(l) : l); o.value = i; s.appendChild(o); });
          s.addEventListener('change', () => {
            const v = +s.value; const p = { [key]: v };
            if (key === 'from' && v > D.state.to) p.to = v; if (key === 'to' && v < D.state.from) p.from = v;
            D.set(p);
          });
          ctrls.push(() => { s.value = D.state[key]; });
          return s;
        };
        g.appendChild(mk('from', 'From')); g.appendChild(el('span', 'f-label', '–')); g.appendChild(mk('to', 'To'));
        live.appendChild(g);
      } else {
        const g = el('div', 'f-group'); g.appendChild(el('span', 'f-label', f.label));
        const s = el('select', 'sel'); s.setAttribute('aria-label', f.label);
        [['all', f.all || 'All']].concat(f.options).forEach(([v, l]) => { const o = el('option', null, l); o.value = v; s.appendChild(o); });
        s.addEventListener('change', () => D.set({ [f.key]: s.value }));
        ctrls.push(() => { s.value = D.state[f.key]; s.classList.toggle('active', D.state[f.key] !== 'all'); });
        g.appendChild(s); live.appendChild(g);
      }
    });
    const reset = el('button', 'reset', 'Reset'); reset.type = 'button';
    reset.addEventListener('click', () => D.set(Object.assign({}, D.defaults)));
    ctrls.push(() => { reset.hidden = Object.keys(D.defaults).every(k => D.defaults[k] === D.state[k]); });
    live.appendChild(reset);
    const scope = el('div', 'scope'); live.appendChild(scope);
    D._syncFilters = () => {
      ctrls.forEach(f => f());
      const t = tabs.find(x => x.id === active);
      const isStatic = t && t.static;
      live.style.display = isStatic ? 'none' : 'flex';
      staticNote.style.display = isStatic ? 'inline-flex' : 'none';
      if (isStatic) staticNote.lastChild.textContent = t.static;
      scope.textContent = '';
      if (!isStatic && cfg.scope && ctx) { const s = cfg.scope(ctx); scope.innerHTML = s; }
    };
    // sticky shadow
    const sentinel = el('div'); sentinel.style.height = '1px'; bar.parentNode.insertBefore(sentinel, bar);
    if ('IntersectionObserver' in window) new IntersectionObserver(([e]) => bar.classList.toggle('stuck', !e.isIntersecting)).observe(sentinel);
  }

  function buildTabs() {
    const nav = doc.getElementById('tabs'); const main = doc.getElementById('panels');
    cfg.tabs.forEach(t => {
      const b = el('button', 'tab', t.label); b.type = 'button'; b.setAttribute('role', 'tab'); b.id = 'tab-' + t.id;
      b.setAttribute('aria-controls', 'panel-' + t.id); b.addEventListener('click', () => D.show(t.id)); nav.appendChild(b);
      const p = el('section', 'panel'); p.id = 'panel-' + t.id; p.setAttribute('role', 'tabpanel'); p.setAttribute('aria-labelledby', b.id); p.hidden = true;
      if (t.intro) p.appendChild(el('p', 'lede', t.intro));
      const k = el('div', 'kpis'); k.id = 'kpis-' + t.id; p.appendChild(k);
      const g = el('div', 'grid'); g.id = 'grid-' + t.id; p.appendChild(g);
      const x = el('div'); x.id = 'extra-' + t.id; p.appendChild(x);
      main.appendChild(p);
      tabs.push(Object.assign({ btn: b, panel: p }, t));
    });
  }

  function buildCard(c) {
    const card = el('article', 'card span-' + (c.span || 6)); card.id = 'card-' + c.id;
    const head = el('div', 'card-head'); const hl = el('div');
    hl.appendChild(el('h3', 'card-title', c.title)); c.subEl = el('p', 'card-sub'); hl.appendChild(c.subEl); head.appendChild(hl);
    const tools = el('div', 'card-tools');
    c.controls.forEach(ct => {
      const seg = el('div', 'seg sm'); seg.setAttribute('role', 'group'); seg.setAttribute('aria-label', ct.label || ct.key);
      ct.options.forEach(([v, l]) => {
        const b = el('button', null, l); b.type = 'button'; b.setAttribute('aria-pressed', String(c.ctl[ct.key] === v));
        b.addEventListener('click', () => { c.ctl[ct.key] = v; seg.querySelectorAll('button').forEach(x => x.setAttribute('aria-pressed', String(x === b))); renderCard(c); });
        seg.appendChild(b);
      });
      tools.appendChild(seg);
    });
    if (!c.noTable) {
      const seg = el('div', 'seg sm icons'); seg.setAttribute('role', 'group'); seg.setAttribute('aria-label', 'Chart or table view');
      [['chart', 'Chart view'], ['table', 'Table view']].forEach(([v, l]) => {
        const b = el('button'); b.type = 'button'; b.innerHTML = D.icon[v]; b.title = l; b.setAttribute('aria-label', l); b.setAttribute('aria-pressed', String(v === 'chart'));
        b.addEventListener('click', () => { c.view = v; seg.querySelectorAll('button').forEach(x => x.setAttribute('aria-pressed', String(x === b))); renderCard(c); });
        seg.appendChild(b);
      });
      tools.appendChild(seg);
    }
    head.appendChild(tools); card.appendChild(head);
    const body = el('div', 'card-body');
    c.chartEl = el('div', 'chart'); c.chartEl.style.height = (c.height || 300) + 'px'; c.chartEl.setAttribute('role', 'img');
    c.tableEl = el('div'); c.tableEl.style.maxHeight = (c.height || 300) + 'px'; c.tableEl.style.overflow = 'auto'; c.tableEl.hidden = true;
    c.htmlEl = el('div'); c.htmlEl.hidden = true;
    body.appendChild(c.chartEl); body.appendChild(c.htmlEl); body.appendChild(c.tableEl); card.appendChild(body);
    c.noteEl = el('p', 'card-note'); c.noteEl.hidden = true; card.appendChild(c.noteEl);
    c.el = card;
    return card;
  }

  function ensureChart(c) {
    if (c.chart || !window.echarts) return c.chart;
    c.chart = echarts.init(c.chartEl, null, { renderer: 'canvas' });
    c.chart.on('click', p => { if (c.out && c.out.onClick) c.out.onClick(p); });
    if ('ResizeObserver' in window) new ResizeObserver(() => c.chart && c.chart.resize()).observe(c.chartEl);
    return c.chart;
  }

  function renderCard(c) {
    let out;
    try { out = c.render(ctx, c.ctl, c) || {}; } catch (e) { console.error('card ' + c.id, e); out = { html: el('p', 'card-sub', 'This view could not be drawn.') }; }
    c.out = out;
    const sub = typeof c.sub === 'function' ? c.sub(ctx, c.ctl, out) : c.sub;
    c.subEl.innerHTML = sub || '';
    c.chartEl.setAttribute('aria-label', c.title + '. ' + c.subEl.textContent);
    if (out.note) { c.noteEl.textContent = out.note; c.noteEl.hidden = false; } else c.noteEl.hidden = true;
    const showTable = c.view === 'table' && out.table;
    c.tableEl.hidden = !showTable;
    if (showTable) { c.tableEl.textContent = ''; c.tableEl.appendChild(D.table(out.table.head, out.table.rows, out.table.align)); }
    if (out.html) {
      c.chartEl.hidden = true; c.htmlEl.hidden = !!showTable;
      if (!showTable) { c.htmlEl.textContent = ''; c.htmlEl.appendChild(out.html); }
    } else {
      c.htmlEl.hidden = true; c.chartEl.hidden = !!showTable;
      if (!showTable && out.option) {
        const ch = ensureChart(c);
        if (ch) {
          const opt = Object.assign({ backgroundColor: 'transparent', animationDuration: 450, animationDurationUpdate: 350,
            textStyle: { fontFamily: T.font, color: T.ink2 } }, out.option);
          ch.setOption(opt, true);
          ch.resize();
        }
      }
    }
  }

  function renderKpis(tabId) {
    const box = doc.getElementById('kpis-' + tabId); if (!box) return;
    const fn = kpiDefs[tabId]; if (!fn) { box.hidden = true; return; }
    box.textContent = '';
    fn(ctx).forEach(k => {
      const t = el('div', 'kpi' + (k.hero ? ' hero' : ''));
      const lab = el('div', 'k-label', k.label); t.appendChild(lab);
      t.appendChild(el('div', 'k-value', k.value));
      const sub = el('div', 'k-sub');
      if (k.delta && k.delta.text) {
        const d = el('span', 'delta ' + (k.delta.tone || 'flat'));
        d.innerHTML = k.delta.dir === 'up' ? D.icon.up : k.delta.dir === 'down' ? D.icon.down : '';
        d.appendChild(doc.createTextNode(k.delta.text)); sub.appendChild(d);
      }
      if (k.sub) sub.appendChild(el('span', null, k.sub));
      t.appendChild(sub);
      if (k.spark) { const s = sparkSVG(k.spark); if (s) { const sp = el('div', 'k-spark'); sp.innerHTML = s; t.appendChild(sp); } }
      if (k.title) t.title = k.title;
      box.appendChild(t);
    });
  }

  function renderTab(id) {
    renderKpis(id);
    cards.filter(c => c.tab === id).forEach(renderCard);
    if (extras[id]) extras[id](ctx, doc.getElementById('extra-' + id));
    dirty.delete(id);
  }

  D.show = (id, fromHash) => {
    if (!tabs.find(t => t.id === id)) id = tabs[0].id;
    active = id;
    tabs.forEach(t => { const on = t.id === id; t.btn.setAttribute('aria-selected', String(on)); t.btn.tabIndex = on ? 0 : -1; t.panel.hidden = !on; });
    if (!fromHash) { try { history.replaceState(null, '', '#' + id); } catch (e) { /* file:// */ } }
    D._syncFilters();
    if (dirty.has(id)) renderTab(id);
    cards.filter(c => c.tab === id && c.chart).forEach(c => c.chart.resize());
  };

  D.set = patch => {
    Object.assign(D.state, patch);
    cards.forEach(c => c.chart && c.chartEl.classList.add('busy'));
    ctx = cfg.compute(D.state);
    tabs.forEach(t => dirty.add(t.id));
    D._syncFilters();
    renderTab(active);
    requestAnimationFrame(() => cards.forEach(c => c.chart && c.chartEl.classList.remove('busy')));
  };

  D.setTheme = mode => {
    doc.documentElement.dataset.theme = mode;
    try { localStorage.setItem('fa-dash-theme', mode); } catch (e) { /* ignore */ }
    readTokens(); tabs.forEach(t => dirty.add(t.id)); renderTab(active);
  };

  D.start = () => {
    buildTabs();
    cfg.tabs.forEach(t => cards.filter(c => c.tab === t.id).forEach(c => doc.getElementById('grid-' + t.id).appendChild(buildCard(c))));
    buildFilters();
    ctx = cfg.compute(D.state);
    tabs.forEach(t => dirty.add(t.id));
    const tb = doc.getElementById('theme-toggle');
    D._themeIcon = () => { if (tb) { tb.innerHTML = D.isDark() ? D.icon.sun : D.icon.moon; tb.title = D.isDark() ? 'Switch to light mode' : 'Switch to dark mode'; } };
    D._themeIcon();
    if (tb) tb.addEventListener('click', () => { D.setTheme(D.isDark() ? 'light' : 'dark'); D._themeIcon(); });
    mq.addEventListener && mq.addEventListener('change', () => { if (!doc.documentElement.dataset.theme) { readTokens(); tabs.forEach(t => dirty.add(t.id)); renderTab(active); } });
    // keyboard: arrow keys move between tabs
    doc.getElementById('tabs').addEventListener('keydown', e => {
      if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return;
      const i = tabs.findIndex(t => t.id === active); const n = tabs[(i + (e.key === 'ArrowRight' ? 1 : tabs.length - 1)) % tabs.length];
      D.show(n.id); n.btn.focus();
    });
    window.addEventListener('hashchange', () => D.show(location.hash.slice(1), true));
    D.show((location.hash || '').slice(1), true);
    if (!window.echarts) {
      const n = el('p', 'noscript', 'Charts need the ECharts library from cdn.jsdelivr.net. Check your connection and reload.');
      doc.getElementById('panels').prepend(n);
    }
    window.__dashReady = true;
  };

  /* ---------------- data helpers ---------------- */
  D.sum = (a, f) => { let s = 0; for (const x of a) s += f ? f(x) : x; return s; };
  D.groupSum = (rows, keyFn, fields, init) => {
    const m = new Map();
    for (const r of rows) {
      const k = keyFn(r); let acc = m.get(k);
      if (!acc) { acc = init ? init(k) : {}; fields.forEach(f => (acc[f[0]] = 0)); m.set(k, acc); }
      fields.forEach(f => (acc[f[0]] += r[f[1]]));
    }
    return m;
  };
  D.median = arr => { if (!arr.length) return null; const a = Float64Array.from(arr).sort(); const m = a.length >> 1; return a.length % 2 ? a[m] : (a[m - 1] + a[m]) / 2; };
  D.monthLabel = ym => { const [y, m] = ym.split('-'); return ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][+m - 1] + ' ' + y; };
  D.monthShort = ym => { const [y, m] = ym.split('-'); return ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][+m - 1] + ' ’' + y.slice(2); };
})();
