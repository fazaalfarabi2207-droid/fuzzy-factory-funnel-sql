/* Maven Fuzzy Factory web & funnel dashboard - Faza Al-Farabi */
(function () {
  'use strict';
  const X = window.DASH_DATA, F = D.fmt;
  const M = X.months, mIdx = ym => M.indexOf(ym);
  const CH = X.channels, CH_LABEL = { paid_nonbrand: 'Paid search · non-brand', paid_brand: 'Paid search · brand', organic_search: 'Organic search', direct_type_in: 'Direct type-in', paid_social: 'Paid social' };
  const CH_SHORT = { paid_nonbrand: 'Non-brand search', paid_brand: 'Brand search', organic_search: 'Organic search', direct_type_in: 'Direct', paid_social: 'Paid social' };
  const DEV = ['Desktop', 'Mobile'];
  const LANDERS = X.landers, PRODUCTS = X.products;
  const PSHORT = ['Mr. Fuzzy', 'Love Bear', 'Sugar Panda', 'Mini Bear'];
  const STEPS = ['Landing page', 'Products page', 'Product page', 'Cart', 'Shipping', 'Billing', 'Order placed'];
  const WD = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  // session cube columns
  const C = { m: 0, ch: 1, dev: 2, rep: 3, ld: 4, ses: 5, bnc: 6, prd: 7, pp: 8, cart: 9, ship: 10, bill: 11, ty: 12, ord: 13, items: 14, rev: 15, mar: 16, ref: 17 };
  const FIELDS = ['ses', 'bnc', 'prd', 'pp', 'cart', 'ship', 'bill', 'ty', 'ord', 'items', 'rev', 'mar', 'ref'];

  function agg(rows) {
    const a = {}; FIELDS.forEach(f => (a[f] = 0));
    for (const r of rows) for (const f of FIELDS) a[f] += r[C[f]];
    a.conv = a.ses ? a.ord / a.ses : null; a.rps = a.ses ? a.rev / a.ses : null; a.aov = a.ord ? a.rev / a.ord : null;
    a.bounce = a.ses ? a.bnc / a.ses : null; a.margin = a.rev ? a.mar / a.rev : null; a.refRate = a.rev ? a.ref / a.rev : null;
    a.free = 0; return a;
  }
  const by = (rows, key, n) => { const g = Array.from({ length: n }, () => []); rows.forEach(r => g[r[key]].push(r)); return g.map(agg); };

  function compute(st) {
    const ch = st.channel === 'all' ? -1 : CH.indexOf(st.channel), dv = st.device === 'all' ? -1 : DEV.map(d => d.toLowerCase()).indexOf(st.device);
    const inR = m => m >= st.from && m <= st.to;
    const keep = (m, c, d) => inR(m) && (ch < 0 || c === ch) && (dv < 0 || d === dv);
    const rows = X.sess_cube.filter(r => keep(r[C.m], r[C.ch], r[C.dev]));
    const ctx = { st, ch, dv, rows, tot: agg(rows) };
    ctx.months = []; for (let m = st.from; m <= st.to; m++) ctx.months.push(m);
    const bm = new Map(ctx.months.map(m => [m, []])); rows.forEach(r => bm.get(r[C.m]).push(r));
    ctx.monthly = ctx.months.map(m => Object.assign({ m }, agg(bm.get(m))));
    ctx.monthlyCh = ctx.months.map(m => by(bm.get(m), C.ch, CH.length));
    ctx.monthlyDev = ctx.months.map(m => by(bm.get(m), C.dev, 2));
    ctx.monthlyLd = ctx.months.map(m => by(bm.get(m), C.ld, LANDERS.length));
    ctx.byCh = by(rows, C.ch, CH.length); ctx.byDev = by(rows, C.dev, 2); ctx.byLd = by(rows, C.ld, LANDERS.length);
    if (ctx.months.length <= 12 && st.from - 12 >= 0) {
      const p = agg(X.sess_cube.filter(r => r[C.m] >= st.from - 12 && r[C.m] <= st.to - 12 && (ch < 0 || r[C.ch] === ch) && (dv < 0 || r[C.dev] === dv)));
      if (p.ses > 1000) ctx.prev = p;
    }
    // items: [m, product, is_primary, ch, dev, items, revenue, margin, refunded_items, refund_usd]
    const it = X.item_cube.filter(r => keep(r[0], r[3], r[4]));
    const pz = () => PRODUCTS.map(() => ({ items: 0, rev: 0, mar: 0, refi: 0, ref: 0, add: 0 }));
    ctx.prod = pz(); ctx.prodM = ctx.months.map(pz);
    for (const r of it) {
      for (const tgt of [ctx.prod[r[1]], ctx.prodM[r[0] - st.from][r[1]]]) { tgt.items += r[5]; tgt.rev += r[6]; tgt.mar += r[7]; tgt.refi += r[8]; tgt.ref += r[9]; if (!r[2]) tgt.add += r[5]; }
    }
    // cross-sell: [m, primary, xsell(0 none), ch, dev, orders]
    ctx.xs = PRODUCTS.map(() => [0, 0, 0, 0, 0]);
    for (const r of X.xsell_cube) if (keep(r[0], r[3], r[4])) ctx.xs[r[1]][r[2]] += r[5];
    // time heatmap: [m, wd, hour, dev, sessions, orders]
    ctx.heat = WD.map(() => new Array(24).fill(0)); ctx.heatO = WD.map(() => new Array(24).fill(0));
    for (const r of X.time_cube) if (inR(r[0]) && (dv < 0 || r[3] === dv)) { ctx.heat[r[1]][r[2]] += r[4]; ctx.heatO[r[1]][r[2]] += r[5]; }
    return ctx;
  }

  function delta(cur, prev, upGood = true, kind = 'pct') {
    if (prev == null || cur == null) return null;
    const ch = kind === 'pct' ? cur / prev - 1 : cur - prev; if (!isFinite(ch)) return null;
    const dir = ch > 0.0005 ? 'up' : ch < -0.0005 ? 'down' : 'flat';
    return { dir, tone: dir === 'flat' ? 'flat' : (dir === 'up') === upGood ? 'good' : 'bad', text: kind === 'pct' ? F.signedPct(ch) : F.pp(ch) };
  }
  const spk = (mo, f) => mo.map(x => (x.ses >= 500 ? f(x) : null));
  const sliceText = st => [st.channel === 'all' ? 'all channels' : CH_SHORT[st.channel], st.device === 'all' ? 'all devices' : st.device].join(' · ');
  const quarterAvg = (mo, f, first) => { const xs = (first ? mo.slice(0, 3) : mo.slice(-3)).filter(x => x.ses); const s = xs.reduce((a, x) => a + f(x).n, 0), d = xs.reduce((a, x) => a + f(x).d, 0); return d ? s / d : null; };

  D.init({
    currency: '$',
    tabs: [{ id: 'traffic', label: 'Traffic & revenue' }, { id: 'funnel', label: 'Funnel & A/B tests' }, { id: 'products', label: 'Products' }],
    filters: [
      { type: 'period', label: 'Period', labels: M, fmt: D.monthLabel,
        presets: [{ label: 'All time', from: 0, to: M.length - 1 }, { label: '2012', from: 0, to: mIdx('2012-12') }, { label: '2013', from: mIdx('2013-01'), to: mIdx('2013-12') }, { label: '2014', from: mIdx('2014-01'), to: mIdx('2014-12') }] },
      { type: 'select', key: 'channel', label: 'Channel', all: 'All channels', options: CH.map(c => [c, CH_LABEL[c]]) },
      { type: 'select', key: 'device', label: 'Device', all: 'All devices', options: [['desktop', 'Desktop'], ['mobile', 'Mobile']] }
    ],
    scope: ctx => `<b>${F.int(ctx.tot.ses)}</b> sessions · ${D.esc(sliceText(ctx.st))}`,
    compute
  });

  /* ======================= TRAFFIC ======================= */
  D.kpis('traffic', ctx => {
    const t = ctx.tot, p = ctx.prev, mo = ctx.monthly, y = p ? 'YoY' : null;
    return [
      { hero: true, label: 'Revenue', value: F.money(t.rev), delta: p && delta(t.rev, p.rev), sub: p ? 'vs same months a year earlier' : 'gross, before refunds', spark: spk(mo, x => x.rev) },
      { label: 'Sessions', value: F.int(t.ses), delta: p && delta(t.ses, p.ses), sub: y || `${F.pct(1 - t.bnc / t.ses, 0)} went past the landing page`, spark: spk(mo, x => x.ses) },
      { label: 'Orders', value: F.int(t.ord), delta: p && delta(t.ord, p.ord), sub: y || `${F.money2(t.aov || 0)} average order`, spark: spk(mo, x => x.ord) },
      { label: 'Conversion rate', value: F.pct(t.conv, 2), delta: p && delta(t.conv, p.conv, true, 'pp'), sub: y || 'sessions → orders', spark: spk(mo, x => x.conv) },
      { label: 'Revenue per session', value: F.money2(t.rps || 0), delta: p && delta(t.rps, p.rps), sub: y || 'value of a visit', spark: spk(mo, x => x.rps) }
    ];
  });

  D.card({
    tab: 'traffic', id: 'sessions', span: 8, height: 330, title: 'Sessions by channel',
    controls: [{ key: 'mode', value: 'abs', options: [['abs', 'Sessions'], ['share', 'Share']] }],
    sub: ctx => {
      if (ctx.st.channel !== 'all') return `${F.int(ctx.tot.ses)} sessions from ${CH_SHORT[ctx.st.channel].toLowerCase()} in this selection`;
      const sh = ctx.monthlyCh.map((x, j) => ({ m: ctx.months[j], n: x[1].ses + x[2].ses + x[3].ses, d: x.reduce((s, b) => s + b.ses, 0) })).filter(x => x.d > 0 && x.m > 0 && x.m < M.length - 1);
      if (sh.length < 6) return `${F.int(ctx.tot.ses)} sessions in this selection`;
      const r = xs => xs.reduce((s, x) => s + x.n, 0) / xs.reduce((s, x) => s + x.d, 0);
      return `Brand, organic and direct traffic grew from <b>${F.pct(r(sh.slice(0, 3)), 0)}</b> to <b>${F.pct(r(sh.slice(-3)), 0)}</b> of sessions (first vs last 3 full months)`;
    },
    render(ctx, c) {
      const T = D.T, share = c.mode === 'share';
      const tot = ctx.monthlyCh.map(x => x.reduce((a, b) => a + b.ses, 0));
      const series = CH.map((k, i) => D.bar({ name: CH_SHORT[k], stack: 'ch', color: T.s[i], barMaxWidth: 22, data: ctx.monthlyCh.map((x, j) => (share ? (tot[j] ? x[i].ses / tot[j] : 0) : x[i].ses)) }))
        .filter((s, i) => ctx.byCh[i].ses > 0);
      return {
        option: {
          grid: D.grid(), legend: D.legend({ data: series.map(s => s.name) }),
          tooltip: D.tooltip({ axisPointer: { type: 'shadow' }, formatter: ps => D.tip(D.monthLabel(M[ctx.months[ps[0].dataIndex]]), ps.slice().reverse().map(p => ({ color: p.color, sq: true, value: share ? F.pct(p.value) : F.int(p.value), name: p.seriesName })), `${F.int(tot[ps[0].dataIndex])} sessions`) }),
          xAxis: D.catAxis(ctx.months.map(m => D.monthShort(M[m]))),
          yAxis: D.valAxis(share ? { max: 1, fmt: v => F.pct(v, 0) } : {}),
          series
        },
        table: { head: ['Month'].concat(CH.map(k => CH_SHORT[k])).concat(['Total']), rows: ctx.monthlyCh.map((x, j) => [D.monthLabel(M[ctx.months[j]])].concat(x.map(v => F.int(v.ses))).concat([F.int(tot[j])])) },
        note: ctx.st.from === 0 || ctx.st.to === M.length - 1 ? 'March 2012 and March 2015 are partial months (data runs 19 Mar 2012 – 19 Mar 2015).' : null
      };
    }
  });

  D.card({
    tab: 'traffic', id: 'chconv', span: 4, height: 330, title: 'Conversion by channel',
    sub: ctx => { const xs = CH.map((k, i) => [k, ctx.byCh[i]]).filter(x => x[1].ses >= 300).sort((a, b) => b[1].conv - a[1].conv);
      return xs.length > 1 ? `Best <b>${CH_SHORT[xs[0][0]]}</b> ${F.pct(xs[0][1].conv)} · worst <b>${CH_SHORT[xs[xs.length - 1][0]]}</b> ${F.pct(xs[xs.length - 1][1].conv)}` : ''; },
    render(ctx) {
      const T = D.T, idx = CH.map((k, i) => i).filter(i => ctx.byCh[i].ses > 0).reverse();
      return {
        option: {
          grid: D.grid({ top: 6, right: 56 }),
          tooltip: D.tooltip({ trigger: 'item', formatter: p => { const i = idx[p.dataIndex], a = ctx.byCh[i]; return D.tip(CH_LABEL[CH[i]], [{ color: T.s[i], sq: true, value: F.pct(a.conv, 2), name: 'conversion' }, { value: F.pct(a.bounce, 1), name: 'bounce rate' }, { value: F.money2(a.rps), name: 'revenue per session' }], `${F.int(a.ses)} sessions · ${F.int(a.ord)} orders`); } }),
          xAxis: D.valAxis({ fmt: v => F.pct(v, 0), splitNumber: 3 }),
          yAxis: D.catAxis(idx.map(i => CH_SHORT[CH[i]]), { axisLabel: { color: T.ink, fontSize: 12 } }),
          series: [D.bar({ horizontal: true, barMaxWidth: 20, data: idx.map(i => ({ value: ctx.byCh[i].conv, itemStyle: { color: T.s[i] } })), label: D.valueLabel(v => F.pct(v), 'right') })]
        },
        table: { head: ['Channel', 'Sessions', 'Bounce', 'Conversion', 'Rev / session'], rows: CH.map((k, i) => [CH_LABEL[k], F.int(ctx.byCh[i].ses), F.pct(ctx.byCh[i].bounce), F.pct(ctx.byCh[i].conv, 2), ctx.byCh[i].ses ? F.money2(ctx.byCh[i].rps) : '–']) }
      };
    }
  });

  D.card({
    tab: 'traffic', id: 'devconv', span: 6, height: 290, title: 'Conversion rate by device',
    sub: ctx => { const d = ctx.byDev; return d[0].ses && d[1].ses ? `Desktop converts at <b>${F.pct(d[0].conv)}</b>, mobile at <b>${F.pct(d[1].conv)}</b> (${(d[0].conv / d[1].conv).toFixed(1)}× gap)` : `${F.pct(ctx.tot.conv)} conversion in this selection`; },
    render(ctx) {
      const T = D.T, devs = [0, 1].filter(i => ctx.byDev[i].ses > 0);
      return {
        option: {
          grid: D.grid({ right: 22 }), legend: D.legend({ data: devs.map(i => DEV[i]), icon: 'rect', itemWidth: 14, itemHeight: 3 }),
          tooltip: D.tooltip({ formatter: ps => D.tip(D.monthLabel(M[ctx.months[ps[0].dataIndex]]), ps.map(p => ({ color: p.color, value: p.value == null ? '–' : F.pct(p.value, 2), name: p.seriesName }))) }),
          xAxis: D.catAxis(ctx.months.map(m => D.monthShort(M[m])), { boundaryGap: false }),
          yAxis: D.valAxis({ fmt: v => F.pct(v, 0), min: 0 }),
          series: devs.map(i => D.line({ name: DEV[i], color: T.s[i], data: ctx.monthlyDev.map(x => (x[i].ses >= 200 ? x[i].conv : null)) }))
        },
        table: { head: ['Month', 'Desktop sessions', 'Desktop conv.', 'Mobile sessions', 'Mobile conv.'], rows: ctx.monthlyDev.map((x, j) => [D.monthLabel(M[ctx.months[j]]), F.int(x[0].ses), F.pct(x[0].conv, 2), F.int(x[1].ses), F.pct(x[1].conv, 2)]) }
      };
    }
  });

  D.card({
    tab: 'traffic', id: 'rps', span: 6, height: 290, title: 'Revenue per session',
    sub: ctx => { const f = x => ({ n: x.rev, d: x.ses }); const mo = ctx.monthly.filter(x => x.ses >= 500 && x.m > 0 && x.m < M.length - 1); if (mo.length < 6) return '';
      return `Grew from <b>${F.money2(quarterAvg(mo, f, true))}</b> to <b>${F.money2(quarterAvg(mo, f, false))}</b> per session (first vs last 3 full months)`; },
    render(ctx) {
      const T = D.T, data = ctx.monthly.map(x => (x.ses >= 500 ? x.rps : null));
      return {
        option: {
          grid: D.grid({ top: 20, right: 22 }),
          tooltip: D.tooltip({ formatter: ps => { const x = ctx.monthly[ps[0].dataIndex]; return D.tip(D.monthLabel(M[x.m]), [{ color: T.s[0], value: x.ses ? F.money2(x.rps) : '–', name: 'per session' }, { value: F.pct(x.conv, 2), name: 'conversion' }, { value: F.money2(x.aov || 0), name: 'average order' }]); } }),
          xAxis: D.catAxis(ctx.months.map(m => D.monthShort(M[m])), { boundaryGap: false }),
          yAxis: D.valAxis({ fmt: v => '$' + v.toFixed(0), min: 0 }),
          series: [D.line({ color: T.s[0], area: true, data })]
        },
        table: { head: ['Month', 'Sessions', 'Revenue', 'Rev / session'], rows: ctx.monthly.map(x => [D.monthLabel(M[x.m]), F.int(x.ses), F.money2(x.rev), x.ses ? F.money2(x.rps) : '–']) }
      };
    }
  });

  D.card({
    tab: 'traffic', id: 'heat', span: 12, height: 250, title: 'When visitors arrive',
    sub: ctx => { const wk = ctx.heat.slice(0, 5).flat().reduce((a, b) => a + b, 0) / 5, we = ctx.heat.slice(5).flat().reduce((a, b) => a + b, 0) / 2;
      return wk ? `A weekday brings <b>${(wk / we).toFixed(1)}×</b> the sessions of a weekend day; the busiest block is late morning to early evening` : ''; },
    render(ctx) {
      const cells = []; let tot = 0;
      ctx.heat.forEach((row, d) => row.forEach((v, h) => { cells.push([h, d, v]); tot += v; }));
      return {
        option: D.heatmap(Array.from({ length: 24 }, (_, h) => (h % 3 === 0 ? String(h).padStart(2, '0') + ':00' : '')), WD, cells, {
          tip: d => D.tip(`${WD[d[1]]} ${String(d[0]).padStart(2, '0')}:00–${String(d[0]).padStart(2, '0')}:59`, [{ value: F.int(d[2]), name: 'sessions' }, { value: F.pct(tot ? d[2] / tot : 0, 2), name: 'of all sessions' }, { value: F.pct(d[2] ? ctx.heatO[d[1]][d[0]] / d[2] : null, 2), name: 'conversion' }]),
          xLabel: { interval: 0 }
        }),
        table: { head: ['Day'].concat(Array.from({ length: 24 }, (_, h) => String(h).padStart(2, '0'))), rows: ctx.heat.map((r, d) => [WD[d]].concat(r.map(v => F.int(v)))) },
        note: 'Session start time in the store’s local time. Darker = more sessions.'
      };
    }
  });

  /* ======================= FUNNEL & TESTS ======================= */
  const stepVals = a => [a.ses, a.prd, a.pp, a.cart, a.ship, a.bill, a.ord];
  D.kpis('funnel', ctx => {
    const t = ctx.tot, p = ctx.prev, mo = ctx.monthly;
    return [
      { hero: true, label: 'Conversion rate', value: F.pct(t.conv, 2), delta: p && delta(t.conv, p.conv, true, 'pp'), sub: p ? 'vs same months a year earlier' : `${F.int(t.ord)} orders from ${F.int(t.ses)} sessions`, spark: spk(mo, x => x.conv) },
      { label: 'Bounce rate', value: F.pct(t.bounce), delta: p && delta(t.bounce, p.bounce, false, 'pp'), sub: p ? 'YoY' : 'left after one page', spark: spk(mo, x => x.bounce) },
      { label: 'Reach a product page', value: F.pct(t.pp / t.ses), sub: 'of sessions', spark: spk(mo, x => x.pp / x.ses) },
      { label: 'Add to cart', value: F.pct(t.cart / t.pp), sub: 'of product-page views', spark: spk(mo, x => x.cart / x.pp) },
      { label: 'Billing → order', value: F.pct(t.ord / t.bill), sub: 'checkout completion', spark: spk(mo, x => x.ord / x.bill) }
    ];
  });

  D.card({
    tab: 'funnel', id: 'funnel', span: 7, height: 340, title: 'Conversion funnel by device',
    sub: ctx => { const d = ctx.byDev; return d[0].ses && d[1].ses ? `<b>${F.pct(d[1].prd / d[1].ses, 0)}</b> of mobile sessions reach the products page, against <b>${F.pct(d[0].prd / d[0].ses, 0)}</b> on desktop` : 'Share of sessions that reach each step'; },
    render(ctx) {
      const T = D.T, devs = [0, 1].filter(i => ctx.byDev[i].ses > 0);
      const rev = STEPS.slice().reverse();
      return {
        option: {
          grid: D.grid({ top: 34, right: 46 }), legend: D.legend({ data: devs.map(i => DEV[i]) }),
          tooltip: D.tooltip({ axisPointer: { type: 'shadow' }, formatter: ps => D.tip(rev[ps[0].dataIndex], ps.map(p => { const a = ctx.byDev[devs[p.seriesIndex]]; const v = stepVals(a)[6 - p.dataIndex]; return { color: p.color, sq: true, value: F.pct(p.value), name: `${p.seriesName} · ${F.int(v)} sessions` }; })) }),
          xAxis: D.valAxis({ max: 1, interval: 0.25, fmt: v => F.pct(v, 0) }),
          yAxis: D.catAxis(rev, { axisLabel: { color: T.ink, fontSize: 12 } }),
          series: devs.map(i => { const v = stepVals(ctx.byDev[i]); return D.bar({ name: DEV[i], horizontal: true, color: T.s[i], barMaxWidth: 12, barGap: '30%', data: v.map(x => x / v[0]).reverse(), label: D.valueLabel(x => F.pct(x, x < 0.1 ? 1 : 0), 'right', { fontWeight: 500, color: T.ink2 }) }); })
        },
        table: { head: ['Step', 'Desktop sessions', 'Desktop %', 'Mobile sessions', 'Mobile %'], rows: STEPS.map((s, k) => { const a = stepVals(ctx.byDev[0]), b = stepVals(ctx.byDev[1]); return [s, F.int(a[k]), F.pct(a[0] ? a[k] / a[0] : null), F.int(b[k]), F.pct(b[0] ? b[k] / b[0] : null)]; }) }
      };
    }
  });

  D.card({
    tab: 'funnel', id: 'steps', span: 5, height: 340, title: 'Step-to-step click-through',
    sub: ctx => { const v = stepVals(ctx.tot); const r = v.slice(1).map((x, i) => [STEPS[i] + ' → ' + STEPS[i + 1], v[i] ? x / v[i] : 0]); const w = r.reduce((a, b) => (b[1] < a[1] ? b : a));
      return `Weakest step: <b>${w[0].toLowerCase()}</b>, only ${F.pct(w[1], 0)} continue`; },
    render(ctx) {
      const T = D.T, v = stepVals(ctx.tot);
      const rows = v.slice(1).map((x, i) => ({ name: STEPS[i + 1], from: STEPS[i], val: v[i] ? x / v[i] : 0, n: x, base: v[i] })).reverse();
      return {
        option: {
          grid: D.grid({ top: 6, right: 46 }),
          tooltip: D.tooltip({ trigger: 'item', formatter: p => { const r = rows[p.dataIndex]; return D.tip(`${r.from} → ${r.name}`, [{ color: T.s[0], sq: true, value: F.pct(r.val), name: 'continue' }], `${F.int(r.n)} of ${F.int(r.base)} sessions`); } }),
          xAxis: D.valAxis({ max: 1, interval: 0.25, fmt: x => F.pct(x, 0) }),
          yAxis: D.catAxis(rows.map(r => 'to ' + r.name.toLowerCase()), { axisLabel: { color: T.ink, fontSize: 12 } }),
          series: [D.bar({ horizontal: true, barMaxWidth: 18, color: T.s[0], data: rows.map(r => r.val), label: D.valueLabel(x => F.pct(x, 0), 'right') })]
        },
        table: { head: ['From', 'To', 'Sessions in', 'Continued', 'Rate'], rows: rows.slice().reverse().map(r => [r.from, r.name, F.int(r.base), F.int(r.n), F.pct(r.val)]) }
      };
    }
  });

  D.card({
    tab: 'funnel', id: 'forest', span: 6, height: 330, title: 'A/B test results: effect with 95% CI',
    sub: () => `${X.tests.filter(t => t.p < 0.05).length} of ${X.tests.length} test metrics significant at p < 0.05 · fixed test windows, filters do not apply`,
    render() {
      const T = D.T, tests = X.tests.slice().reverse();
      const good = t => (t.lower_better ? t.diff < 0 : t.diff > 0);
      const color = t => (t.p >= 0.05 ? T.neutral : good(t) ? '#0aac23' : T.critical);
      const labels = tests.map(t => `${t.variant} vs ${t.control}\n${t.metric.toLowerCase()}`);
      return {
        option: {
          grid: D.grid({ top: 10, right: 24, bottom: 22 }),
          tooltip: D.tooltip({ trigger: 'item', formatter: p => { const t = tests[p.dataIndex]; return D.tip(`${t.name} · ${t.metric}`, [
            { color: color(t), value: F.pp(t.diff, 2), name: 'difference (variant − control)' }, { value: `${F.pp(t.lo, 2)} to ${F.pp(t.hi, 2)}`, name: '95% CI' },
            { value: `${F.pct(t.pc, 2)} → ${F.pct(t.pv, 2)}`, name: 'control → variant' }, { value: t.p < 0.0001 ? '< 0.0001' : t.p.toFixed(4), name: 'p-value' }], `${t.start} to ${t.end} · ${t.note}`); } }),
          xAxis: { type: 'value', name: 'Difference, percentage points', nameLocation: 'middle', nameGap: 24, nameTextStyle: { color: T.ink2, fontSize: 11 }, splitLine: { lineStyle: { color: T.grid } }, axisLabel: { color: T.ink2, fontSize: 11, formatter: v => (v > 0 ? '+' : '') + (v * 100).toFixed(0) } },
          yAxis: D.catAxis(labels, { axisLabel: { color: T.ink, fontSize: 11.5, lineHeight: 15 } }),
          series: [
            { type: 'custom', data: tests.map((t, i) => [i, t.lo, t.hi, t.diff]), z: 3, encode: { x: [1, 2, 3], y: 0 },
              renderItem: (params, api) => {
                const i = api.value(0), lo = api.coord([api.value(1), i]), hi = api.coord([api.value(2), i]), mid = api.coord([api.value(3), i]); const t = tests[params.dataIndex];
                const st = { stroke: color(t), lineWidth: 2, lineCap: 'round' };
                return { type: 'group', children: [
                  { type: 'line', shape: { x1: lo[0], y1: lo[1], x2: hi[0], y2: hi[1] }, style: st },
                  { type: 'line', shape: { x1: lo[0], y1: lo[1] - 5, x2: lo[0], y2: lo[1] + 5 }, style: st },
                  { type: 'line', shape: { x1: hi[0], y1: hi[1] - 5, x2: hi[0], y2: hi[1] + 5 }, style: st },
                  { type: 'circle', shape: { cx: mid[0], cy: mid[1], r: 6 }, style: { fill: color(t), stroke: T.surface, lineWidth: 2 } }
                ] };
              } },
            { type: 'line', data: [], markLine: { silent: true, symbol: 'none', lineStyle: { color: T.axis, type: 'solid', width: 1 }, label: { show: false }, data: [{ xAxis: 0 }] } }
          ]
        },
        table: { head: ['Test', 'Metric', 'Control', 'Variant', 'Diff (pp)', '95% CI (pp)', 'p-value'], rows: X.tests.map(t => [`${t.variant} vs ${t.control}`, t.metric, F.pct(t.pc, 2), F.pct(t.pv, 2), F.pp(t.diff, 2), `${(t.lo * 100).toFixed(2)} to ${(t.hi * 100).toFixed(2)}`, t.p < 0.0001 ? '< 0.0001' : t.p.toFixed(4)]) },
        note: 'Green = significant improvement, red = significant loss, gray = not significant. Bounce rate: lower is better. Two-proportion z-test.'
      };
    }
  });

  D.card({
    tab: 'funnel', id: 'abtable', span: 6, height: 330, title: 'What each test decided', noTable: true,
    sub: () => `The new billing page lifted revenue per billing session from <b>${F.money2(X.billing_rps['/billing'])}</b> to <b>${F.money2(X.billing_rps['/billing-2'])}</b>`,
    render() {
      const groups = [];
      X.tests.forEach(t => { let g = groups.find(x => x.name === t.name); if (!g) groups.push((g = { name: t.name, t: [] })); g.t.push(t); });
      const box = D.el('div', 'stat-list');
      groups.forEach(g => {
        const t0 = g.t[0], row = D.el('div', 'stat-row'); const left = D.el('div');
        const h = D.el('div', null, `${t0.control} → ${t0.variant}`); h.style.cssText = 'font-weight:620;font-size:13.5px'; left.appendChild(h);
        const meta = D.el('div', null, `${t0.start} to ${t0.end} · ${t0.note} · ${F.int(t0.n_control + t0.n_variant)} sessions`); meta.style.cssText = 'font-size:12px;color:var(--ink-2);margin:2px 0 6px'; left.appendChild(meta);
        g.t.forEach(t => {
          const line = D.el('div'); line.style.cssText = 'display:flex;gap:8px;align-items:center;font-size:12.5px;margin-top:3px;flex-wrap:wrap';
          const good = (t.lower_better ? t.diff < 0 : t.diff > 0), sig = t.p < 0.05;
          const b = D.el('span', 'badge ' + (sig ? (good ? 'good' : 'bad') : '')); b.innerHTML = sig ? (good ? D.icon.check : D.icon.x) : D.icon.info;
          b.appendChild(document.createTextNode(sig ? (good ? 'Better' : 'Worse') : 'No clear difference'));
          line.appendChild(b);
          const tx = D.el('span', null, `${t.metric}: ${F.pct(t.pc, 2)} → ${F.pct(t.pv, 2)}  (p ${t.p < 0.0001 ? '< 0.0001' : '= ' + t.p.toFixed(4)})`); tx.style.fontVariantNumeric = 'tabular-nums'; line.appendChild(tx);
          left.appendChild(line);
        });
        row.appendChild(left);
        const win = g.t.every(t => t.p >= 0.05) ? 'Inconclusive' : g.t.some(t => t.p < 0.05 && (t.lower_better ? t.diff < 0 : t.diff > 0)) && !g.t.some(t => t.p < 0.05 && (t.lower_better ? t.diff > 0 : t.diff < 0)) ? 'Ship ' + t0.variant : 'Keep ' + t0.control;
        const v = D.el('div', null, win); v.style.cssText = 'font-weight:650;font-size:13px;text-align:right;white-space:nowrap';
        row.appendChild(v); box.appendChild(row);
      });
      return { html: box };
    }
  });

  D.card({
    tab: 'funnel', id: 'landers', span: 12, height: 300, title: 'Landing pages: rollout and performance',
    controls: [{ key: 'mode', value: 'share', options: [['share', 'Share of sessions'], ['conv', 'Conversion']] }],
    sub: ctx => { const xs = LANDERS.map((l, i) => [l, ctx.byLd[i]]).filter(x => x[1].ses >= 1000).sort((a, b) => b[1].conv - a[1].conv);
      return xs.length ? `Best converting landing page: <b>${xs[0][0]}</b> at ${F.pct(xs[0][1].conv)} with ${F.pct(xs[0][1].bounce, 0)} bounce` : ''; },
    render(ctx, c) {
      const T = D.T, used = LANDERS.map((l, i) => i).filter(i => ctx.byLd[i].ses > 0);
      const tot = ctx.monthlyLd.map(x => x.reduce((a, b) => a + b.ses, 0));
      const series = c.mode === 'share'
        ? used.map(i => D.bar({ name: LANDERS[i], stack: 'ld', color: T.s[i], barMaxWidth: 22, data: ctx.monthlyLd.map((x, j) => (tot[j] ? x[i].ses / tot[j] : 0)) }))
        : used.map(i => D.line({ name: LANDERS[i], color: T.s[i], data: ctx.monthlyLd.map(x => (x[i].ses >= 150 ? x[i].conv : null)) }));
      return {
        option: {
          grid: D.grid({ right: 22 }), legend: D.legend({ data: used.map(i => LANDERS[i]), icon: c.mode === 'share' ? 'roundRect' : 'rect', itemWidth: c.mode === 'share' ? 10 : 14, itemHeight: c.mode === 'share' ? 10 : 3 }),
          tooltip: D.tooltip(c.mode === 'share' ? { axisPointer: { type: 'shadow' }, formatter: ps => D.tip(D.monthLabel(M[ctx.months[ps[0].dataIndex]]), ps.filter(p => p.value > 0).reverse().map(p => ({ color: p.color, sq: true, value: F.pct(p.value), name: p.seriesName }))) }
            : { formatter: ps => D.tip(D.monthLabel(M[ctx.months[ps[0].dataIndex]]), ps.filter(p => p.value != null).map(p => ({ color: p.color, value: F.pct(p.value, 2), name: p.seriesName }))) }),
          xAxis: D.catAxis(ctx.months.map(m => D.monthShort(M[m])), { boundaryGap: c.mode === 'share' }),
          yAxis: D.valAxis(c.mode === 'share' ? { max: 1, fmt: v => F.pct(v, 0) } : { fmt: v => F.pct(v, 0) }),
          series
        },
        table: { head: ['Landing page', 'Sessions', 'Bounce', 'Conversion', 'Rev / session'], rows: LANDERS.map((l, i) => [l, F.int(ctx.byLd[i].ses), F.pct(ctx.byLd[i].bounce), F.pct(ctx.byLd[i].conv, 2), ctx.byLd[i].ses ? F.money2(ctx.byLd[i].rps) : '–']) },
        note: 'Conversion lines skip months with fewer than 150 sessions on that page.'
      };
    }
  });

  /* ======================= PRODUCTS ======================= */
  const ptot = ctx => ctx.prod.reduce((a, p) => ({ items: a.items + p.items, rev: a.rev + p.rev, mar: a.mar + p.mar, refi: a.refi + p.refi, add: a.add + p.add }), { items: 0, rev: 0, mar: 0, refi: 0, add: 0 });
  D.kpis('products', ctx => {
    const t = ptot(ctx), xs = ctx.xs.reduce((a, r) => ({ all: a.all + r.reduce((x, y) => x + y, 0), with: a.with + r.slice(1).reduce((x, y) => x + y, 0) }), { all: 0, with: 0 });
    const mo = ctx.prodM.map(ps => ps.reduce((a, p) => ({ items: a.items + p.items, rev: a.rev + p.rev, refi: a.refi + p.refi }), { items: 0, rev: 0, refi: 0 }));
    return [
      { hero: true, label: 'Product revenue', value: F.money(t.rev), sub: `${F.int(t.items)} units sold`, spark: mo.map(x => (x.items >= 50 ? x.rev : null)) },
      { label: 'Gross margin', value: F.pct(t.rev ? t.mar / t.rev : null), sub: `${F.money(t.mar)} after product cost` },
      { label: 'Item refund rate', value: F.pct(t.items ? t.refi / t.items : null), sub: `${F.int(t.refi)} items refunded`, spark: mo.map(x => (x.items >= 50 ? x.refi / x.items : null)) },
      { label: 'Orders with 2+ products', value: F.pct(xs.all ? xs.with / xs.all : null), sub: `${F.int(xs.with)} cross-sell orders` },
      { label: 'Units per order', value: xs.all ? F.num(t.items / xs.all, 2) : '–', sub: `${F.int(xs.all)} orders` }
    ];
  });

  D.card({
    tab: 'products', id: 'prodrev', span: 8, height: 320, title: 'Revenue by product',
    sub: ctx => { const t = ptot(ctx); const top = ctx.prod.map((p, i) => [i, p.rev]).sort((a, b) => b[1] - a[1])[0];
      return t.rev ? `<b>${PRODUCTS[top[0]]}</b> earns ${F.pct(top[1] / t.rev)} of product revenue` : ''; },
    render(ctx) {
      const T = D.T, used = PRODUCTS.map((p, i) => i).filter(i => ctx.prod[i].items > 0);
      return {
        option: {
          grid: D.grid(), legend: D.legend({ data: used.map(i => PRODUCTS[i]) }),
          tooltip: D.tooltip({ axisPointer: { type: 'shadow' }, formatter: ps => D.tip(D.monthLabel(M[ctx.months[ps[0].dataIndex]]), ps.filter(p => p.value > 0).reverse().map(p => ({ color: p.color, sq: true, value: F.money2(p.value), name: p.seriesName }))) }),
          xAxis: D.catAxis(ctx.months.map(m => D.monthShort(M[m]))),
          yAxis: D.valAxis({ fmt: v => '$' + F.axis(v) }),
          series: used.map(i => D.bar({ name: PRODUCTS[i], stack: 'p', color: T.s[i], barMaxWidth: 22, data: ctx.prodM.map(x => x[i].rev) }))
        },
        table: { head: ['Month'].concat(PSHORT), rows: ctx.prodM.map((x, j) => [D.monthLabel(M[ctx.months[j]])].concat(x.map(p => F.money2(p.rev)))) },
        note: 'Launches: Love Bear Jan 2013, Sugar Panda Dec 2013, Mini Bear Feb 2014.'
      };
    }
  });

  D.card({
    tab: 'products', id: 'prodmix', span: 4, height: 320, title: 'Product scorecard', noTable: false,
    sub: ctx => { const p = ctx.prod[3]; return p.items ? `<b>${F.pct(p.add / p.items, 0)}</b> of Mini Bear units are sold as an add-on to another bear` : 'Units, margin and refunds per product'; },
    render(ctx) {
      const t = ptot(ctx), T = D.T;
      const box = D.el('div', 'stat-list');
      PRODUCTS.forEach((name, i) => {
        const p = ctx.prod[i]; if (!p.items) return;
        const row = D.el('div', 'stat-row'); const left = D.el('div');
        const h = D.el('div'); h.style.cssText = 'display:flex;align-items:center;gap:8px;font-weight:620;font-size:13.5px';
        const sw = D.el('i'); sw.style.cssText = `width:10px;height:10px;border-radius:3px;background:${T.s[i]};display:inline-block`; h.appendChild(sw); h.appendChild(document.createTextNode(name)); left.appendChild(h);
        const meta = D.el('div', null, `${F.int(p.items)} units · margin ${F.pct(p.mar / p.rev, 0)} · refunds ${F.pct(p.refi / p.items)}`); meta.style.cssText = 'font-size:12px;color:var(--ink-2);margin-top:3px'; left.appendChild(meta);
        const track = D.el('div'); track.style.cssText = `height:6px;border-radius:3px;background:${T.dark ? '#262626' : '#efefef'};margin-top:8px`;
        const fill = D.el('div'); fill.style.cssText = `height:6px;border-radius:3px;width:${(100 * p.rev / t.rev).toFixed(1)}%;background:${T.s[i]}`; track.appendChild(fill); left.appendChild(track);
        row.appendChild(left);
        const v = D.el('div'); v.style.textAlign = 'right';
        const big = D.el('div', null, F.money(p.rev)); big.style.cssText = 'font-weight:650;font-size:15px';
        const sm = D.el('div', null, F.pct(p.rev / t.rev) + ' of revenue'); sm.style.cssText = 'font-size:12px;color:var(--ink-2)';
        v.appendChild(big); v.appendChild(sm); row.appendChild(v); box.appendChild(row);
      });
      return { html: box, table: { head: ['Product', 'Units', 'Revenue', 'Share', 'Margin', 'Refund rate', 'Sold as add-on'], rows: PRODUCTS.map((n, i) => { const p = ctx.prod[i]; return [n, F.int(p.items), F.money2(p.rev), F.pct(t.rev ? p.rev / t.rev : 0), F.pct(p.rev ? p.mar / p.rev : null), F.pct(p.items ? p.refi / p.items : null), F.pct(p.items ? p.add / p.items : null)]; }) } };
    }
  });

  D.card({
    tab: 'products', id: 'refunds', span: 7, height: 300, title: 'Monthly refund rate by product',
    sub: ctx => { let best = null; ctx.prodM.forEach((ps, j) => ps.forEach((p, i) => { if (p.items >= 50) { const r = p.refi / p.items; if (!best || r > best.r) best = { r, i, m: ctx.months[j] }; } }));
      return best ? `Peak: <b>${PSHORT[best.i]}</b> at <b>${F.pct(best.r)}</b> in ${D.monthLabel(M[best.m])}` : ''; },
    render(ctx) {
      const T = D.T, used = PRODUCTS.map((p, i) => i).filter(i => ctx.prod[i].items > 0);
      return {
        option: {
          grid: D.grid({ right: 22 }), legend: D.legend({ data: used.map(i => PSHORT[i]), icon: 'rect', itemWidth: 14, itemHeight: 3 }),
          tooltip: D.tooltip({ formatter: ps => D.tip(D.monthLabel(M[ctx.months[ps[0].dataIndex]]), ps.filter(p => p.value != null).map(p => ({ color: p.color, value: F.pct(p.value), name: p.seriesName }))) }),
          xAxis: D.catAxis(ctx.months.map(m => D.monthShort(M[m])), { boundaryGap: false }),
          yAxis: D.valAxis({ fmt: v => F.pct(v, 0), min: 0 }),
          series: used.map(i => D.line({ name: PSHORT[i], color: T.s[i], data: ctx.prodM.map(x => (x[i].items >= 50 ? x[i].refi / x[i].items : null)) }))
        },
        table: { head: ['Month'].concat(PSHORT), rows: ctx.prodM.map((x, j) => [D.monthLabel(M[ctx.months[j]])].concat(x.map(p => (p.items ? F.pct(p.refi / p.items) : '–')))) },
        note: 'Share of units sold that month that were later refunded. Months with fewer than 50 units are skipped.'
      };
    }
  });

  D.card({
    tab: 'products', id: 'xsell', span: 5, height: 300, title: 'Cross-sell: what gets added',
    sub: ctx => { const add = [1, 2, 3, 4].map(k => ctx.xs.reduce((a, r) => a + r[k], 0)); const s = add.reduce((a, b) => a + b, 0); const top = add.indexOf(Math.max(...add));
      return s ? `<b>${PSHORT[top]}</b> is the add-on in ${F.pct(add[top] / s, 0)} of cross-sell orders` : 'No cross-sell orders in this selection'; },
    render(ctx) {
      const cells = [];
      ctx.xs.forEach((r, i) => { const tot = r.reduce((a, b) => a + b, 0); [1, 2, 3, 4].forEach(k => { if (k - 1 !== i) cells.push([k - 1, i, tot ? r[k] / tot : null, r[k], tot]); }); });
      return {
        option: D.heatmap(PSHORT, PSHORT.map(p => p + ' order'), cells, { label: v => F.pct(v, 0), grid: { top: 26 }, xTop: true, xLabel: { color: D.T.ink2 },
          tip: d => D.tip(`${PSHORT[d[1]]} + ${PSHORT[d[0]]}`, [{ value: d[2] == null ? '–' : F.pct(d[2]), name: `of ${PSHORT[d[1]]} orders` }], `${F.int(d[3])} of ${F.int(d[4])} orders`) }),
        table: { head: ['Primary product', 'Orders'].concat(PSHORT.map(p => '+ ' + p)), rows: ctx.xs.map((r, i) => { const tot = r.reduce((a, b) => a + b, 0); return [PSHORT[i], F.int(tot)].concat([1, 2, 3, 4].map(k => (k - 1 === i ? '–' : F.pct(tot ? r[k] / tot : null)))); }) },
        note: 'Rows: the first product in the order. Columns: the product added to it. Cell = share of those orders.'
      };
    }
  });

  D.start();
})();
