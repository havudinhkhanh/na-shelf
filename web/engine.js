// na – bộ máy hình mèo (tách từ my-bit/site/mascot.js): giải mã bảng khung video, nắn hình giữa 2 dáng, vẽ canvas
// Đơn vị: điểm ảnh bản gốc của video; gốc toạ độ = giữa thân, mặt đất y = 0, mặt hướng phải.
(function () {
  "use strict";
  const mk = (t, p) => { let cx = 0, cy = 0, ar = 0; const n = p.length / 2; for (let i = 0; i < n; i++) { cx += p[2 * i]; cy += p[2 * i + 1]; const j = (i + 1) % n; ar += p[2 * i] * p[2 * j + 1] - p[2 * j] * p[2 * i + 1]; } return { t, p, n, cx: cx / n, cy: cy / n, ar: Math.abs(ar / 2) }; };
  // lỗ nhỏ / mảnh như sợi chỉ chỉ loé 1–2 khung → bỏ
  const keepPoly = (q) => { if (q.t !== 1) return true; let L = 0; const P = q.p, n = P.length / 2; for (let i = 0; i < n; i++) { const j = (i + 1) % n; L += Math.hypot(P[2 * j] - P[2 * i], P[2 * j + 1] - P[2 * i + 1]); } return q.ar >= 80 && (2 * q.ar) / (L || 1) >= 3; };
  const resamp = (a, n) => { if (a.n === n) return a.p; const o = new Float32Array(n * 2); for (let i = 0; i < n; i++) { const f = (i * a.n) / n, j = Math.floor(f), u = f - j, k = (j + 1) % a.n; o[2 * i] = a.p[2 * j] + (a.p[2 * k] - a.p[2 * j]) * u; o[2 * i + 1] = a.p[2 * j + 1] + (a.p[2 * k + 1] - a.p[2 * j + 1]) * u; } return o; };
  function align(a, b) {
    const n = a.n, A = a.p, step = n > 60 ? 2 : 1; let best = 0, bd = Infinity, bx = 0, by = 0;
    for (let i = 0; i < n; i++) { bx += b[2 * i]; by += b[2 * i + 1]; } bx = bx / n - a.cx; by = by / n - a.cy;
    for (let s = 0; s < n; s += step) { let d = 0; for (let i = 0; i < n; i += 2) { const j = ((i + s) % n) * 2, dx = A[2 * i] - b[j] + bx, dy = A[2 * i + 1] - b[j + 1] + by; d += dx * dx + dy * dy; if (d > bd) break; } if (d < bd) { bd = d; best = s; } }
    const o = new Float32Array(n * 2); for (let i = 0; i < n; i++) { const j = ((i + best) % n) * 2; o[2 * i] = b[j]; o[2 * i + 1] = b[j + 1]; } return o;
  }
  // ghép điểm theo DTW trong dải quanh đường chéo → đuôi khớp đuôi, chân khớp chân
  let DTB = null;
  function dtw(a, b) {
    const n = a.n, A = a.p; let bx = 0, by = 0; for (let i = 0; i < n; i++) { bx += b[2 * i]; by += b[2 * i + 1]; } bx = bx / n - a.cx; by = by / n - a.cy;
    let bestT = Infinity, bestP = null;
    for (const off of [0, -6, 6]) {
      const B = new Float32Array(n * 2); for (let i = 0; i < n; i++) { const j = (((i + off) % n) + n) % n; B[2 * i] = b[2 * j] - bx; B[2 * i + 1] = b[2 * j + 1] - by; }
      if (!DTB || DTB.length < n * n) DTB = new Float32Array(n * n); const D = DTB, BW = Math.max(12, Math.ceil(n * 0.3)), d = (i, j) => { const dx = A[2 * i] - B[2 * j], dy = A[2 * i + 1] - B[2 * j + 1]; return dx * dx + dy * dy; };
      for (let i = 0; i < n; i++) { const j0 = Math.max(0, i - BW), j1 = Math.min(n - 1, i + BW), r = i * n; if (j0 > 0) D[r + j0 - 1] = Infinity; if (j1 < n - 1) D[r + j1 + 1] = Infinity;
        for (let j = j0; j <= j1; j++) { const c = d(i, j); D[r + j] = i === 0 && j === 0 ? c : c + Math.min(i && j ? D[r - n + j - 1] : Infinity, i ? D[r - n + j] + c : Infinity, j ? D[r + j - 1] + c : Infinity); } }
      const T = D[n * n - 1]; if (T >= bestT) continue; bestT = T;
      const P = []; let i = n - 1, j = n - 1; P.push(i, j);
      while (i || j) { if (!i) j--; else if (!j) i--; else { const x = D[(i - 1) * n + j - 1], y = D[(i - 1) * n + j], z = D[i * n + j - 1]; if (x <= y && x <= z) { i--; j--; } else if (y <= z) i--; else j--; } P.push(i, j); }
      bestP = { P, B };
    }
    const { P, B } = bestP, K = P.length / 2, oa = new Float32Array(K * 2), ob = new Float32Array(K * 2);
    for (let k = 0; k < K; k++) { const i = P[2 * (K - 1 - k)], j = P[2 * (K - 1 - k) + 1]; oa[2 * k] = A[2 * i]; oa[2 * k + 1] = A[2 * i + 1]; ob[2 * k] = B[2 * j] + bx; ob[2 * k + 1] = B[2 * j + 1] + by; }
    return [oa, ob];
  }
  const MC = new Map();
  function mapOf(A, B, fast) {
    const key = A.id && B.id ? A.id + ">" + B.id + (fast ? "f" : "") : null; if (key && MC.has(key)) return MC.get(key);
    const pairs = [], usedA = new Set(), usedB = new Set(), cand = [];
    A.polys.forEach((a, i) => B.polys.forEach((b, j) => { if (a.t !== b.t) return; const d = Math.hypot(a.cx - b.cx, a.cy - b.cy) / (a.t === 0 ? 400 : 60) + Math.abs(Math.log((a.ar + 1) / (b.ar + 1))) * (a.t === 0 ? 0.3 : 0.25); if (a.t !== 0 && d > 1.6) return; cand.push([d, i, j]); }));
    cand.sort((x, y) => x[0] - y[0]);
    for (const [, i, j] of cand) { if (usedA.has(i) || usedB.has(j)) continue; usedA.add(i); usedB.add(j); let a = A.polys[i]; const b = B.polys[j];
      if (a.t === 0 && a.n > 220 && !fast) a = mk(0, resamp(a, 220));
      const bb = align(a, resamp(b, a.n));
      if (a.t === 0 && a.n >= 100 && !fast) { const [pa, pb] = dtw(a, bb); pairs.push({ a: pa, b: pb, t: 0 }); } else pairs.push({ a: a.p, b: bb, t: a.t }); }
    A.polys.forEach((a, i) => { if (!usedA.has(i)) pairs.push({ a: a.p, cx: a.cx, cy: a.cy, t: a.t, out: 1 }); });
    B.polys.forEach((b, j) => { if (!usedB.has(j)) pairs.push({ b: b.p, cx: b.cx, cy: b.cy, t: b.t, in: 1 }); });
    const m = { pairs, eA: A.eye, eB: B.eye, pA: A.pe, pB: B.pe }; if (key) { if (MC.size > 400) MC.clear(); MC.set(key, m); } return m;
  }
  const eyeMix = (a, b, u) => { if (!(a && b)) return u < 0.5 ? a : b; const o = [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u];
    if (a.length > 2 && b.length > 2) o.push(a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, (a[4] ?? 1) + ((b[4] ?? 1) - (a[4] ?? 1)) * u);
    else if (a.length > 2 || b.length > 2) { const s = a.length > 2 ? a : b; o.push(s[2] + o[0] - s[0], s[3] + o[1] - s[1], (s[4] ?? 1) * (a.length > 2 ? 1 - u : u)); }
    return o; };
  function morphMap(m, u, keep) {
    const polys = [], hk = keep ? 1 : 1 - Math.sin(Math.PI * u);
    for (const q of m.pairs) {
      if (q.out || q.in) { const src = q.out ? q.a : q.b, k = q.out ? 1 - u : u; if (k < 0.04) continue; const n = src.length / 2, o = new Float32Array(src.length); for (let i = 0; i < n; i++) { o[2 * i] = q.cx + (src[2 * i] - q.cx) * k; o[2 * i + 1] = q.cy + (src[2 * i + 1] - q.cy) * k; } polys.push(mk(q.t, o)); continue; }
      const o = new Float32Array(q.a.length); for (let i = 0; i < o.length; i++) o[i] = q.a[i] + (q.b[i] - q.a[i]) * u;
      if (q.t === 1 && hk < 0.999) { const pq = mk(1, o); if (hk < 0.06) continue; for (let i = 0; i < o.length; i += 2) { o[i] = pq.cx + (o[i] - pq.cx) * hk; o[i + 1] = pq.cy + (o[i + 1] - pq.cy) * hk; } }
      polys.push(mk(q.t, o));
    }
    return { id: null, polys, eye: eyeMix(m.eA, m.eB, u), eyeK: m.eA && m.eB ? 1 : Math.abs(u - 0.5) * 2, pe: u < 0.5 ? m.pA : m.pB };
  }
  const easeIO = (u) => (u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2);
  // khung giữa dựng sẵn (ms khung mỗi khoảng) → chọn khung gần thời điểm nhất
  const midAt = (F, i, j, u) => { const S = F.ms, q = Math.round(u * (S + 1)); return q <= 0 ? F[i] : q > S ? F[j] : F.mid[i * S + q - 1] || (u < 0.5 ? F[i] : F[j]); };

  // ---------------------------------------------------------------- giải mã bảng khung
  function decode(key, v, es) {
    const [w, h, eye, ps] = v;
    const polys = ps.map((a) => { const t = a[0], n = (a.length - 1) / 2, p = new Float32Array(n * 2); let x = 0, y = 0; for (let i = 0; i < n; i++) { if (i === 0) { x = a[1]; y = a[2]; } else { x += a[1 + 2 * i]; y += a[2 + 2 * i]; } p[2 * i] = x; p[2 * i + 1] = y; } return mk(t, p); });
    return { id: key, w, h, eye, pe: es, polys: polys.filter(keepPoly) };
  }
  const SHEET = {}, SHL = {}, BASE = (window.NA_BASE || "seq/");
  const idle = (fn) => (window.requestIdleCallback ? requestIdleCallback(fn, { timeout: 200 }) : setTimeout(fn, 0));
  function loadSheet(nm) {
    if (SHL[nm]) return SHL[nm];
    return (SHL[nm] = fetch(BASE + nm + ".json").then((r) => (r.ok ? r.json() : Promise.reject(r.status))).then((d) => new Promise((done) => {
      const F = [], MID = d.m ? [] : null, L = d.f.length, Lm = d.m ? d.m.length : 0, es = d.pe ? d.es || [10, 12] : null; let i = 0;
      const step = () => { const t0 = performance.now();
        while (i < L + Lm && performance.now() - t0 < 8) { if (i < L) F.push(decode(nm + i, d.f[i], es)); else MID.push(decode(nm + "m" + (i - L), d.m[i - L], es)); i++; }
        if (i < L + Lm) return idle(step);
        F.mid = MID; F.ms = d.ms || 1; F.tx = d.tx || null; F.nm = nm; F.loop = !!d.loop;
        let top = 0; for (let q = 0; q < F.length; q += 3) for (const pl of F[q].polys) { const p = pl.p; for (let k = 1; k < p.length; k += 2) if (-p[k] > top) top = -p[k]; } F.top = top;
        SHEET[nm] = F; done(F); };
      step();
    })).catch((e) => { delete SHL[nm]; throw e; }));
  }
  // ---------------------------------------------------------------- vẽ
  const pathCache = new WeakMap();
  function cvPath(sh, types) {
    const key = types.join("");
    let c = pathCache.get(sh); if (c && c[key]) return c[key];
    const P = new Path2D(); for (const q of sh.polys) { if (!types.includes(q.t)) continue; const p = q.p, n = p.length / 2; P.moveTo(p[0], p[1]); for (let i = 1; i < n; i++) P.lineTo(p[2 * i], p[2 * i + 1]); P.closePath(); }
    if (sh.id) { if (!c) pathCache.set(sh, (c = {})); c[key] = P; } return P;
  }
  function eyes(g, sz, e, a, a0, dark, blink) {
    const rx = Math.max(3.6, sz[0] * 0.5), ry = Math.max(3.4, sz[1] * 0.46);
    const one = (x, y, sx, al) => { if (al <= 0.02) return; g.save(); g.globalAlpha = al; g.translate(x, y); g.scale(sx, 1);
      g.beginPath(); g.ellipse(0, 0, rx, ry, 0, 0, 6.2832); g.fillStyle = dark ? "#F2C14E" : "#E2AC3F"; g.fill(); g.clip();
      g.fillStyle = "#0b0b0c"; g.beginPath(); g.ellipse(rx * 0.12, 0, rx * 0.3, ry * 0.86, 0, 0, 6.2832); g.fill();
      g.fillStyle = "rgba(255,255,255,.85)"; g.beginPath(); g.arc(-rx * 0.28, -ry * 0.38, Math.max(0.9, rx * 0.2), 0, 6.2832); g.fill();
      if (blink > 0.02) { g.fillStyle = dark ? "#060708" : "#0a0a0b"; g.fillRect(-rx - 1, -ry - 1, 2 * rx + 2, (2 * ry + 2) * blink); }
      g.restore(); };
    one(e[0], e[1], 1, a); if (e.length > 2) one(e[2], e[3], 0.78, a * (e[4] ?? 1));
    g.globalAlpha = a0;
  }
  // px: điểm ảnh CSS mỗi đơn vị hình (để viền sáng luôn mảnh đúng 1 nét)
  function drawCat(g, sh, opt) {
    if (!sh) return; const { dark, blink = 0, px = 0.25, alpha = 1, mask = false } = opt;
    g.globalAlpha = alpha;
    const body = cvPath(sh, [0, 1]), e = sh.eye, k = sh.eyeK ?? 1;
    if (mask) { g.fillStyle = "#fff"; g.fill(body, "nonzero"); g.globalAlpha = 1; return; }
    if (dark) { g.lineJoin = "round"; g.lineWidth = 1.6 / px; g.strokeStyle = "rgba(255,255,255,.5)"; g.stroke(sh.pe ? cvPath(sh, [0]) : body); }
    g.fillStyle = dark ? "#060708" : "#0a0a0b"; g.fill(body, "nonzero");
    if (e && sh.pe && k > 0.01) eyes(g, sh.pe, e, alpha * k, alpha, dark, blink);
    if (sh.polys.some((q) => q.t === 2)) { g.fillStyle = "#C8A064"; g.fill(cvPath(sh, [2])); }
    if (sh.polys.some((q) => q.t === 3)) { g.fillStyle = "#E8687F"; g.fill(cvPath(sh, [3])); }
    g.globalAlpha = 1;
  }
  const bbox = (sh) => sh._bb || (sh._bb = (() => { let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9; for (const q of sh.polys) if (q.t === 0) { const p = q.p; for (let i = 0; i < p.length; i += 2) { if (p[i] < x0) x0 = p[i]; if (p[i] > x1) x1 = p[i]; if (p[i + 1] < y0) y0 = p[i + 1]; if (p[i + 1] > y1) y1 = p[i + 1]; } } return [x0, y0, x1, y1]; })());
  // lật / dời hình hiện tại (giữ chiều viền khi lật)
  function shift(sh, dx, flip) {
    const X = (x) => (flip ? dx - x : x - dx);
    return { id: null, pe: sh.pe, eyeK: sh.eyeK, eye: sh.eye ? (sh.eye.length > 2 ? [X(sh.eye[0]), sh.eye[1], X(sh.eye[2]), sh.eye[3], sh.eye[4] ?? 1] : [X(sh.eye[0]), sh.eye[1]]) : null,
      polys: sh.polys.map((q) => { const n = q.p.length / 2, o = new Float32Array(q.p.length); for (let i = 0; i < n; i++) { const j = flip ? n - 1 - i : i; o[2 * j] = X(q.p[2 * i]); o[2 * j + 1] = q.p[2 * i + 1]; } return mk(q.t, o); }) };
  }
  // nắn liên tục giữa 2 mẫu kề nhau (khung chính / khung giữa) → mịn theo nhịp màn hình
  function sampleAt(F, pos) {
    const st = F.ms + 1, sp = pos * st, s0 = Math.floor(sp), u = sp - s0;
    const S = (s) => { const i = Math.min(F.length - 1, Math.floor(s / st)), q = s % st; return q === 0 ? F[i] : (F.mid && F.mid[i * F.ms + q - 1]) || F[i]; };
    const A = S(s0), B = s0 + 1 >= F.length * st ? F[0] : S(s0 + 1);
    if (A === B || u < 0.03) return A; if (u > 0.97) return B;
    return morphMap(mapOf(A, B, true), u, true);
  }
  window.NaEngine = { sampleAt, SHEET, loadSheet, mapOf, morphMap, midAt, easeIO, drawCat, bbox, shift };
})();
