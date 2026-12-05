// na trên kệ sách – cảnh nền đen / trắng, kệ vẽ nét, na leo trèo tự do. Chạm na: na phản ứng · chạm kệ: na tới đó.
(function () {
  "use strict";
  const E = window.NaEngine, SHEET = E.SHEET;
  const Q = new URLSearchParams(location.search);
  const rnd = (a, b) => a + Math.random() * (b - a), pick = (L) => L[Math.floor(Math.random() * L.length)], clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const ABORT = { abort: 1 };

  // ================================================================ đoạn phim (bảng khung video của na)
  //  a / b: khung đầu / cuối · loop: vòng lặp · yo: phát tới–lui êm (giữ dáng bao lâu cũng được) · fps: khung / giây
  const CL = {
    sit: { sh: "vsit", loop: 1 }, s2st: { sh: "vs2st", b: 84 }, st2s: { sh: "vst2s", b: 62 }, turn: { sh: "vturn", b: 100 },
    walk: { sh: "vwalk", loop: 1, upf: 5.053 },
    gpaw: { sh: "vgpaw" }, gbody: { sh: "vgbody" }, look: { sh: "vlook" }, lick: { sh: "vlick" },
    loafIn: { sh: "vloaf", b: 84 }, loafH: { sh: "vloaf", a: 84, yo: 1, fps: 12 },
    s2l: { sh: "vs2l", b: 76 }, vlie: { sh: "vs2l", a: 76, yo: 1, fps: 12 },
    l2c: { sh: "vl2c", b: 104 }, vcurl: { sh: "vl2c", a: 104, yo: 1, fps: 8 },
    sleep: { sh: "vsleep", loop: 1 }, wake: { sh: "vwake" }, l2st: { sh: "vwake", a: 80 },
    stretch: { sh: "vstr" }, meow: { sh: "vmeow" }, startle: { sh: "vstartle" }, swat: { sh: "vswat" }, roll: { sh: "vroll" }, annoy: { sh: "vannoy" },
    jump: { sh: "vjump", a: 12 },
  };
  const SITS = new Set(["sit", "gpaw", "gbody", "look", "lick", "startle", "jump", "roll"]),
    STANDS = new Set(["walk", "s2st", "turn", "stretch", "l2st", "wake", "meow", "annoy", "swat"]),
    LIES = new Set(["s2l", "vlie", "loafIn", "loafH"]), NAPS = new Set(["l2c", "vcurl", "sleep"]);
  const CORE = ["vsit", "vs2st", "vst2s", "vturn", "vwalk", "vjump"], REST = ["vgpaw", "vlook", "vloaf", "vs2l", "vl2c", "vsleep", "vwake", "vstr", "vmeow", "vstartle", "vgbody", "vlick", "vswat", "vroll", "vannoy"];
  const has = (...n) => n.every((k) => CL[k] && SHEET[CL[k].sh]);

  // ================================================================ trạng thái
  const C = { x: 800, lv: 0, face: 1, sh: null, clip: null, name: "sit", ph: 0, fi: null, snap: null, map: null, t0: 0, dur: 1, anch: 0, onEnd: null,
    walk: null, jmp: null, jx: 0, jy: 0, tk: 0, pending: new Set(), timers: [], goal: null, blT: 0, wakeAt: 0, ready: false };
  let T = 0;      // đồng hồ của cảnh (ms) – chạy thật, hoặc chạy theo khung khi xuất Live Photo
  const now = () => T;

  // ---------------------------------------------------------------- hàng chờ có thể huỷ (chạm vào na giữa chừng)
  function pend(start) { return new Promise((res, rej) => { C.pending.add(rej); start((v) => { if (C.pending.delete(rej)) res(v); }); }); }
  function interrupt() { C.tk++; const P = [...C.pending]; C.pending.clear(); C.timers = []; C.walk = null; P.forEach((r) => r(ABORT)); }
  const wait = (ms) => pend((ok) => C.timers.push({ at: now() + ms, fn: ok }));

  // ---------------------------------------------------------------- chơi đoạn phim
  function rebase(dx, flip) {
    C.x += C.face * dx;
    if (C.sh) C.sh = E.shift(C.sh, dx, flip);
    C.snap = null;
    if (flip) C.face = -C.face;
  }
  function leave(flip) {
    if (!C.anch) { if (flip) rebase(0, true); return; } C.anch = 0;
    const F = C.clip && SHEET[C.clip.sh]; if (!F || !F.tx || !C.fi) { if (flip) rebase(0, true); return; }
    const [i, j, u] = C.fi, t = (F.tx[i] || 0) * (1 - u) + (F.tx[j] || 0) * u; if (t || flip) rebase(t, flip);
  }
  function play(name, md, onEnd) {
    const c = CL[name], F = c && SHEET[c.sh]; if (!F) { onEnd?.(); return; }
    leave(false);
    C.name = name; C.clip = c; C.ph = 0; C.onEnd = onEnd || null; C.fi = null;
    const tg = F[c.a || 0];
    if (F.tx && !c.loop && !c.yo) { const t0 = F.tx[c.a || 0] || 0; if (t0) rebase(-t0); C.anch = 1; }
    if (C.sh) { C.map = E.mapOf(C.sh, tg); C.snap = C.sh; C.t0 = now(); C.dur = md || 400; } else { C.sh = tg; C.snap = null; }
  }
  const seq = (names, md) => names.reduce((p, nm) => p.then(() => pend((ok) => play(nm, md || 360, () => { if (nm === "turn") leave(true); ok(); }))), Promise.resolve());
  const hold = (name, md) => { if (C.name !== name) play(name, md || 420); };
  const upSeq = () => { const p = C.name; if (SITS.has(p)) return ["s2st"]; if (LIES.has(p)) return ["l2st"]; if (NAPS.has(p)) return ["wake"]; return []; };
  const toSit = () => (SITS.has(C.name) ? [] : [...upSeq(), "st2s"]);
  const standUp = () => { const p = upSeq(); if (!p.length && !STANDS.has(C.name)) p.push("s2st"); return p; };

  // ---------------------------------------------------------------- mỗi khung
  function clipShape(dt) {
    const c = C.clip, F = SHEET[c.sh], a = c.a || 0, b = Math.min(c.b ?? F.length - 1, F.length - 1), span = b - a + (c.loop ? 1 : 0);
    let rate = c.fps || 24;
    if (C.jmp) { const fp = a + C.ph; if (fp >= C.jmp.f0 - 2 && fp < C.jmp.f1) rate = (C.jmp.f1 - C.jmp.f0) / C.jmp.air; }
    if (C.walk) rate = 24 * (C.walk.v || 1);
    C.ph = c.loop ? (C.ph + dt * rate) % span : c.yo ? (C.ph + dt * rate) % (2 * span) : Math.min(span, C.ph + dt * rate);
    const q = c.yo ? span * (0.5 - 0.5 * Math.cos((Math.PI * C.ph) / span)) : C.ph, k = Math.floor(q);
    const i = a + Math.min(k, b - a), j = i < b ? i + 1 : c.loop ? a : i, u = Math.min(1, q - k);
    C.fi = [i, j, u];
    const ok = F.mid && (j === i + 1 || (c.loop && j < i && i === F.length - 1 && !c.a));
    const sh = ok ? (j === i + 1 ? E.sampleAt(F, i + u) : E.midAt(F, i, j, u)) : u < 0.5 ? F[i] : F[j];
    if (!c.loop && !c.yo && C.ph >= span && C.onEnd) { const f = C.onEnd; C.onEnd = null; Promise.resolve().then(f); }
    return sh;
  }
  function update(dt) {
    for (const t of C.timers.splice(0)) { if (t.at <= now()) t.fn(); else C.timers.push(t); }
    if (!C.clip) return;
    if (C.snap) { const u = (now() - C.t0) / C.dur; if (u >= 1) C.snap = null; else { C.sh = E.morphMap(C.map, E.easeIO(u)); return; } }
    C.sh = clipShape(dt);
    if (C.walk && C.name === "walk") {
      const W = C.walk, left = Math.abs(W.to - C.x); W.t = (W.t || 0) + dt;
      W.v = Math.max(0.35, Math.min(1, 0.35 + W.t * 1.6, 0.3 + left / 140));      // tăng tốc êm lúc bước đi, chậm lại trước khi dừng
      const v = CL.walk.upf * 24 * W.v, nx = C.x + C.face * v * dt;
      if ((C.walk.to - nx) * C.face <= 0) { C.x = C.walk.to; const w = C.walk; C.walk = null; w.done(); } else C.x = nx;
    }
    if (C.jmp && C.fi) {
      const J = C.jmp, fp = C.fi[0] + C.fi[2], k = clamp((fp - J.f0) / (J.f1 - J.f0), 0, 1), e = k * k * (3 - 2 * k);
      C.jx = J.dx * (k < 1 ? 0.5 - 0.5 * Math.cos(Math.PI * k) : 1); C.jy = J.dy * e - J.arc * Math.sin(Math.PI * k);
      if (k >= 1 && !J.landed) { J.landed = true; puff(C.x + C.jx, L.surf[J.to].y); haptic("land"); }
    }
  }

  // ================================================================ cảnh: kệ sách
  const L = { W: 390, H: 844, s: 0.23, WW: 1700, WH: 3600, surf: [] };
  function insets() { const p = document.getElementById("probe"); if (!p) return [0, 0]; const cs = getComputedStyle(p); return [parseFloat(cs.paddingTop) || 0, parseFloat(cs.paddingBottom) || 0]; }
  function layout(W, H) {
    const [it, ib] = insets(), s = Math.min(W / 1700, H / 2900), WW = W / s, WH = H / s;
    const floorY = WH - Math.max(ib, 18) / s - 120, yTop = Math.max(WH * 0.36, it / s + 700), gap = 440;
    const n = Math.max(1, Math.min(6, Math.floor((floorY - yTop) / gap) + 1));
    const surf = [{ i: 0, y: floorY, side: "F", x0: -40, x1: WW + 40, lo: 210, hi: WW - 520 }];
    const half = WW / 2, gp = 58, bw = Math.max(170, WW * 0.12);
    for (let i = 1; i < n; i++) {
      const y = floorY - i * gap, side = i % 2 ? "L" : "R";
      if (side === "L") surf.push({ i, y, side, x0: -30, x1: half - gp, bk: [34, 34 + bw], lo: 34 + bw + 230, hi: half - gp - 120 });
      else surf.push({ i, y, side, x0: half + gp, x1: WW + 30, bk: [WW - 34 - bw, WW - 34], lo: half + gp + 120, hi: WW - 34 - bw - 230 });
    }
    for (const S of surf) if (S.hi < S.lo) S.hi = S.lo = (S.lo + S.hi) / 2;
    Object.assign(L, { W, H, s, WW, WH, surf, floorY });
    static_ = null;
  }
  // điểm nhảy giữa 2 tầng kề nhau: [chỗ bật nhảy trên tầng A, chỗ đáp trên tầng B]
  function hopPoints(A, B) {
    const SA = L.surf[A], SB = L.surf[B];
    if (SB.side === "L") return [SA.side === "R" ? SA.lo + 10 : clamp(SB.hi + 300, SA.lo, SA.hi), SB.hi - 10];
    if (SB.side === "R") return [SA.side === "L" ? SA.hi - 10 : clamp(SB.lo - 300, SA.lo, SA.hi), SB.lo + 10];
    return SA.side === "L" ? [SA.hi - 10, clamp(SA.hi + 300, SB.lo, SB.hi)] : [SA.lo + 10, clamp(SA.lo - 300, SB.lo, SB.hi)];
  }

  // ---------------------------------------------------------------- vẽ kệ, sách, đồ vật (nét bút, 1 màu)
  const THEMES = { dark: { bg: "#0d0d0e", ink: [236, 231, 220] }, light: { bg: "#fbfaf7", ink: [28, 28, 30] } };
  let theme = "dark", LWF = 1;      // LWF: hệ số nét → nét luôn ~1,2 điểm ảnh dù cảnh to hay nhỏ
  const ink = (a) => { const c = THEMES[theme].ink; return `rgba(${c[0]},${c[1]},${c[2]},${a})`; };
  function seeded(seed) { let s = seed >>> 0 || 1; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }
  function drawBook(g, x, y, w, h, r, lean) {
    g.save(); g.translate(x + (lean > 0 ? 0 : w), y); g.rotate(lean); if (lean < 0) g.translate(-w, 0);
    const tone = r();
    g.fillStyle = ink(tone < 0.22 ? 0.82 : tone < 0.55 ? 0.16 : 0.06); g.fillRect(0, -h, w, h);
    g.strokeStyle = ink(0.9); g.lineWidth = 2.4 * LWF; g.strokeRect(0, -h, w, h);
    const dark = tone < 0.22, band = dark ? THEMES[theme].bg : ink(0.75);
    g.strokeStyle = band; g.lineWidth = 2 * LWF;
    const b1 = h * (0.1 + r() * 0.06), b2 = h * (0.82 + r() * 0.06);
    g.beginPath(); g.moveTo(3, -b1); g.lineTo(w - 3, -b1); g.moveTo(3, -b2); g.lineTo(w - 3, -b2); if (r() < 0.5) { g.moveTo(3, -b1 - 7); g.lineTo(w - 3, -b1 - 7); } g.stroke();
    if (r() < 0.6) { g.lineWidth = 1.6 * LWF; g.beginPath(); const ty = -h * (0.42 + r() * 0.12); g.moveTo(w * 0.3, ty); g.lineTo(w * 0.7, ty); g.moveTo(w * 0.35, ty + 10); g.lineTo(w * 0.65, ty + 10); g.stroke(); }
    g.restore();
  }
  function drawStack(g, x, y, w, n, r) {
    let yy = y; for (let k = 0; k < n; k++) { const bw = w * (0.82 + r() * 0.18), h = 26 + r() * 14, bx = x + (w - bw) * r(); g.fillStyle = ink(r() < 0.3 ? 0.8 : 0.1); g.fillRect(bx, yy - h, bw, h); g.strokeStyle = ink(0.9); g.lineWidth = 2.4 * LWF; g.strokeRect(bx, yy - h, bw, h); g.lineWidth = 1.6 * LWF; g.beginPath(); g.moveTo(bx + 8, yy - h / 2); g.lineTo(bx + bw * 0.28, yy - h / 2); g.stroke(); yy -= h; }
    return yy;
  }
  function drawPlant(g, x, y, sc, r) {
    g.save(); g.translate(x, y); g.scale(sc, sc); g.strokeStyle = ink(0.9); g.lineWidth = 2.4 * LWF / sc; g.lineCap = "round"; g.lineJoin = "round";
    g.beginPath(); g.moveTo(-34, -70); g.lineTo(34, -70); g.lineTo(26, 0); g.lineTo(-26, 0); g.closePath(); g.fillStyle = ink(0.08); g.fill(); g.stroke();
    g.beginPath(); g.moveTo(-38, -70); g.lineTo(38, -70); g.lineTo(38, -82); g.lineTo(-38, -82); g.closePath(); g.stroke();
    for (let k = 0; k < 7; k++) { const a = -Math.PI / 2 + (k - 3) * 0.32 + (r() - 0.5) * 0.15, len = 90 + r() * 70; g.beginPath(); g.moveTo(0, -82); const cx = Math.cos(a) * len * 0.5, cy = -82 + Math.sin(a) * len * 0.5, ex = Math.cos(a) * len, ey = -82 + Math.sin(a) * len;
      g.quadraticCurveTo(cx + (a < -Math.PI / 2 ? -14 : 14), cy, ex, ey); g.stroke();
      g.beginPath(); g.ellipse(ex, ey, 16, 7, a, 0, 6.2832); g.fillStyle = ink(0.18); g.fill(); g.stroke(); }
    g.restore();
  }
  function drawCup(g, x, y) { g.strokeStyle = ink(0.9); g.lineWidth = 2.4 * LWF; g.beginPath(); g.moveTo(x - 22, y - 50); g.lineTo(x - 18, y); g.lineTo(x + 18, y); g.lineTo(x + 22, y - 50); g.stroke(); g.beginPath(); g.ellipse(x + 26, y - 28, 9, 12, 0, -1.4, 1.4); g.stroke();
    g.lineWidth = 1.6 * LWF; g.beginPath(); g.moveTo(x - 6, y - 62); g.bezierCurveTo(x - 14, y - 76, x + 2, y - 84, x - 6, y - 98); g.moveTo(x + 8, y - 60); g.bezierCurveTo(x, y - 74, x + 16, y - 82, x + 8, y - 96); g.strokeStyle = ink(0.45); g.stroke(); }
  function drawShelf(g, S, r) {
    const th = 18;
    g.fillStyle = ink(0.1); g.fillRect(S.x0, S.y, S.x1 - S.x0, th);
    g.strokeStyle = ink(0.95); g.lineWidth = 2.6 * LWF; g.strokeRect(S.x0, S.y, S.x1 - S.x0, th);
    // giá đỡ chữ L dưới kệ
    for (const f of [0.22, 0.74]) { const bx = S.x0 + (S.x1 - S.x0) * f; g.beginPath(); g.moveTo(bx, S.y + th); g.lineTo(bx, S.y + th + 70); g.moveTo(bx, S.y + th + 70); g.quadraticCurveTo(bx + 2, S.y + th + 4, bx + (S.side === "L" ? 44 : -44), S.y + th); g.lineWidth = 2.2 * LWF; g.stroke(); }
    // sách
    const [b0, b1] = S.bk; let x = b0; const right = S.side === "R";
    const items = []; while (x < b1 - 20) { const w = 24 + r() * 24; items.push([x, Math.min(w, b1 - x)]); x += w + (r() < 0.12 ? 4 : 0.5); }
    for (const [bx, w] of items) drawBook(g, bx, S.y, w, 150 + r() * 95, r, 0);
    // đồ nhỏ phía trong: sách nằm nghiêng tựa vào hàng sách / chồng sách nằm + cốc / chậu cây
    const k = r(), inner = right ? b0 - 4 : b1 + 4;
    if (k < 0.4) drawBook(g, right ? inner - 64 : inner + 30, S.y, 30, 190, r, right ? 0.18 : -0.18);
    else if (k < 0.75) { const top = drawStack(g, right ? inner - 110 : inner + 6, S.y, 104, 3, r); if (r() < 0.5) drawCup(g, right ? inner - 58 : inner + 58, top); }
    else drawPlant(g, right ? inner - 50 : inner + 50, S.y, 0.62, r);
  }
  // đèn thả trần (góc trái, chừa giữa màn hình cho đồng hồ màn hình khoá)
  function drawLamp(g, x, y, lit = 1) {
    const dark = theme === "dark";
    g.strokeStyle = ink(0.6); g.lineWidth = 1.6 * LWF; g.beginPath(); g.moveTo(x, -20); g.lineTo(x, y - 70); g.stroke();
    g.beginPath(); g.moveTo(x - 110, y); g.bezierCurveTo(x - 104, y - 70, x - 40, y - 74, x, y - 74); g.bezierCurveTo(x + 40, y - 74, x + 104, y - 70, x + 110, y); g.closePath();
    g.fillStyle = ink(dark ? 0.12 : 0.85); g.fill(); g.strokeStyle = ink(0.95); g.lineWidth = 2.4 * LWF; g.stroke();
    g.beginPath(); g.ellipse(x, y + 6, 22, 14, 0, 0, Math.PI); g.fillStyle = lit > 0.02 ? `rgba(255,214,150,${(dark ? 0.25 : 0.35) + 0.65 * lit})` : ink(dark ? 0.15 : 0.2); g.fill(); g.stroke();
  }
  // ánh đèn: quầng ấm + chùm sáng hắt xuống (chỉ đậm ở nền đen)
  function drawGlow(g, x, y, lit) {
    if (lit <= 0.01) return; const dark = theme === "dark", a = (dark ? 0.12 : 0.05) * lit;
    let gr = g.createRadialGradient(x, y + 20, 10, x, y + 20, 950); gr.addColorStop(0, `rgba(255,196,120,${a})`); gr.addColorStop(1, "rgba(255,196,120,0)"); g.fillStyle = gr; g.fillRect(x - 950, y - 930, 1900, 1900);
    if (!dark) return;
    g.save(); g.beginPath(); g.moveTo(x - 90, y + 6); g.lineTo(x + 90, y + 6); g.lineTo(x + 620, y + 1500); g.lineTo(x - 620, y + 1500); g.closePath(); g.clip();
    gr = g.createLinearGradient(0, y, 0, y + 1500); gr.addColorStop(0, `rgba(255,205,140,${0.07 * lit})`); gr.addColorStop(1, "rgba(255,205,140,0)"); g.fillStyle = gr; g.fillRect(x - 640, y, 1280, 1500); g.restore();
  }

  // ================================================================ hiệu ứng sống: nghiêng máy (parallax), đèn đung đưa, bụi trong ánh đèn, bụi khi đáp
  const RM = matchMedia("(prefers-reduced-motion: reduce)");
  const FX = { tx: 0, ty: 0, bx: null, by: null, ox: 0, oy: 0, lamp: 1, lampOn: true, flick: null, motes: [], puffs: [], frozen: false };
  function tilt(gx, gy) {
    if (FX.bx == null) { FX.bx = gx; FX.by = gy; }
    FX.bx += (gx - FX.bx) * 0.025; FX.by += (gy - FX.by) * 0.025;      // tư thế cầm máy hiện tại = gốc (trôi chậm theo)
    FX.tx = clamp((gx - FX.bx) * 3.2, -1, 1); FX.ty = clamp((gy - FX.by) * 3.2, -1, 1);
  }
  const lampPos = () => [L.WW * 0.2, L.WH * 0.2];
  function seedMotes() { const [lx, ly] = lampPos(); FX.motes = Array.from({ length: 26 }, () => ({ x: lx + rnd(-560, 560), y: ly + rnd(60, 1450), vx: rnd(-7, 7), vy: rnd(-5, 5), ph: rnd(0, 6.28), r: rnd(2.2, 4.6) })); }
  function fxUpdate(dt) {
    const still = RM.matches || FX.frozen, e = 1 - Math.exp(-dt * 5);
    FX.ox += ((still ? 0 : FX.tx * 9) - FX.ox) * e; FX.oy += ((still ? 0 : -FX.ty * 9) - FX.oy) * e;
    if (FX.flick) { const u = (now() - FX.flick.t0) / FX.flick.d, P = FX.flick.p; if (u >= 1) { FX.lamp = FX.lampOn ? 1 : 0; FX.flick = null; } else { const f = u * (P.length - 1), i = Math.floor(f); FX.lamp = P[i] + (P[i + 1] - P[i]) * (f - i); } }
    if (!FX.motes.length) seedMotes();
    const [lx, ly] = lampPos();
    if (!RM.matches) for (const m of FX.motes) { m.ph += dt * 0.6; m.x += (m.vx + Math.sin(m.ph) * 4) * dt; m.y += (m.vy + Math.cos(m.ph * 0.7) * 3) * dt;
      if (Math.abs(m.x - lx) > 620 || m.y < ly + 40 || m.y > ly + 1500) { m.x = lx + rnd(-300, 300); m.y = ly + rnd(200, 1300); } }
    for (const p of FX.puffs) { p.t += dt; p.x += p.vx * dt; p.y += p.vy * dt; p.vx *= Math.exp(-dt * 4); p.vy *= Math.exp(-dt * 4); }
    FX.puffs = FX.puffs.filter((p) => p.t < p.life);
  }
  function puff(x, y) { for (let i = 0; i < 12; i++) { const d = i % 2 ? 1 : -1; FX.puffs.push({ x: x + d * rnd(20, 90), y: y - rnd(0, 6), vx: d * rnd(70, 190), vy: -rnd(8, 40), r: rnd(7, 13), t: 0, life: rnd(0.45, 0.75) }); } }
  function toggleLamp() {
    FX.lampOn = !FX.lampOn; haptic("lamp");
    FX.flick = FX.lampOn ? { t0: now(), d: 520, p: [0, 0.7, 0.15, 0.9, 0.35, 1, 1] } : { t0: now(), d: 260, p: [1, 0.4, 0] };
    if (!FX.lampOn && !NAPS.has(C.name)) { say("lampOff"); if (Math.random() < 0.5) command(() => B.nap()); }
    else if (FX.lampOn && NAPS.has(C.name)) { say("lampOn"); command(async () => { await seq(["wake", "st2s"]); hold("sit"); }); }
  }
  function drawFloor(g, S, r) {
    g.strokeStyle = ink(0.95); g.lineWidth = 2.6 * LWF; g.beginPath(); g.moveTo(-10, S.y); g.lineTo(L.WW + 10, S.y); g.stroke();
    g.strokeStyle = ink(0.35); g.lineWidth = 1.6 * LWF; g.beginPath(); g.moveTo(-10, S.y + 14); g.lineTo(L.WW + 10, S.y + 14); g.stroke();
    drawPlant(g, L.WW - 140, S.y, 1, r);
    drawStack(g, L.WW - 420, S.y, 170, 4, r);
  }
  let static_ = null;
  function staticLayer(dpr, W, H) {
    const key = theme + "|" + dpr + "|" + W + "x" + H; if (static_ && static_.key === key) return static_.cv;
    const cv = document.createElement("canvas"); cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr);
    const g = cv.getContext("2d");
    g.setTransform(dpr * L.s, 0, 0, dpr * L.s, 0, 0); g.lineCap = "round"; g.lineJoin = "round";
    const r = seeded(20261205); LWF = 0.5 / L.s;
    for (const S of L.surf) S.side === "F" ? drawFloor(g, S, r) : drawShelf(g, S, r);
    static_ = { key, cv }; return cv;
  }

  // ---------------------------------------------------------------- vẽ 1 khung
  function blinkAt(t) {
    if (!C.blT) C.blT = t + rnd(6000, 14000);
    if (t >= C.blT) { const u = (t - C.blT) / 260; if (u >= 1) { C.blT = t + rnd(6000, 14000); return 0; } return u < 0.4 ? u / 0.4 : 1 - (u - 0.4) / 0.6; }
    return 0;
  }
  function shadow(g, k, ox, oy, x, y, rx, a) {
    if (a <= 0.01 || rx < 4) return; g.setTransform(k, 0, 0, k * 0.12, ox + x * k, oy + y * k);
    const gr = g.createRadialGradient(0, 0, 0, 0, 0, rx); gr.addColorStop(0, `rgba(0,0,0,${a})`); gr.addColorStop(1, "rgba(0,0,0,0)"); g.fillStyle = gr; g.beginPath(); g.arc(0, 0, rx, 0, 6.2832); g.fill();
  }
  function render(g, dpr, W, H) {
    const dark = theme === "dark", k = dpr * L.s, ox = FX.ox * dpr, oy = FX.oy * dpr, bx = ox * 0.3, by = oy * 0.3, lit = FX.lamp;
    g.setTransform(1, 0, 0, 1, 0, 0); g.fillStyle = THEMES[theme].bg; g.fillRect(0, 0, g.canvas.width, g.canvas.height);
    // lớp sau: đèn thả (đung đưa rất nhẹ quanh móc trần) + quầng sáng + bụi lơ lửng
    const [lx, ly] = lampPos(), sw = RM.matches ? 0 : 0.011 * Math.sin(now() / 2300) + 0.004 * Math.sin(now() / 970);
    g.setTransform(k, 0, 0, k, bx, by); g.translate(lx, -20); g.rotate(sw); g.translate(-lx, 20); LWF = 0.5 / L.s;
    drawGlow(g, lx, ly, lit);
    if (dark && lit > 0.02) for (const m of FX.motes) { const cone = Math.max(0, 1 - Math.abs(m.x - lx) / (120 + (m.y - ly) * 0.42)); if (cone <= 0) continue;
      g.globalAlpha = lit * cone * (0.25 + 0.35 * (0.5 + 0.5 * Math.sin(m.ph * 2.3))); g.fillStyle = "#ffe6bf"; g.beginPath(); g.arc(m.x, m.y, m.r, 0, 6.2832); g.fill(); }
    g.globalAlpha = 1; drawLamp(g, lx, ly, lit);
    // lớp trước: kệ, sách (gần mắt hơn → trôi nhiều hơn khi nghiêng máy)
    g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(staticLayer(dpr, W, H), ox, oy);
    if (lit < 0.99) { g.fillStyle = dark ? `rgba(0,0,0,${0.38 * (1 - lit)})` : `rgba(20,18,30,${0.1 * (1 - lit)})`; g.fillRect(0, 0, g.canvas.width, g.canvas.height); }      // tắt đèn: phòng tối đi
    if (!C.sh) return;
    const S = L.surf[C.lv], X = C.x + C.jx, Y = S.y + C.jy, bb = E.bbox(C.sh), cx = (bb[0] + bb[2]) / 2 * C.face, rx = (bb[2] - bb[0]) * 0.45, sa = dark ? 0.6 : 0.22;
    // bóng: đứng yên dưới chân · lúc nhảy: bóng chỗ cũ mờ dần, bóng chỗ đáp đậm dần theo cú nhảy
    if (!C.jmp) shadow(g, k, ox, oy, X + cx, Y, rx, sa);
    else { const J = C.jmp, fp = C.fi ? C.fi[0] + C.fi[2] : 0, u = clamp((fp - J.f0) / (J.f1 - J.f0), 0, 1), T2 = L.surf[J.to];
      shadow(g, k, ox, oy, X + cx, S.y, rx * (1 - 0.6 * u), sa * (1 - u)); shadow(g, k, ox, oy, X + cx, T2.y, rx * (0.4 + 0.6 * u), sa * u * u); }
    for (const p of FX.puffs) { const u = p.t / p.life; g.setTransform(k, 0, 0, k, ox, oy); g.globalAlpha = (dark ? 0.32 : 0.22) * (1 - u) * (1 - u); g.fillStyle = ink(1); g.beginPath(); g.arc(p.x, p.y, p.r * (1 + u * 1.6), 0, 6.2832); g.fill(); }
    g.globalAlpha = 1;
    g.setTransform(k * C.face, 0, 0, k, X * k + ox, Y * k + oy);
    const e = C.sh.eye; let bl = blinkAt(now()); if (!e || C.walk || C.jmp) bl = 0;
    E.drawCat(g, C.sh, { dark, blink: bl, px: L.s });
  }
  const catRect = () => { if (!C.sh) return null; const bb = E.bbox(C.sh), S = L.surf[C.lv], X = C.x + C.jx, Y = S.y + C.jy, a = X + bb[0] * C.face, b = X + bb[2] * C.face; return [Math.min(a, b) * L.s + FX.ox, (Y + bb[1]) * L.s + FX.oy, Math.max(a, b) * L.s + FX.ox, (Y + bb[3]) * L.s + FX.oy]; };

  // ================================================================ hành vi (thong thả, "đủng đỉnh")
  function moveTo(x) { return pend((ok) => { C.walk = { to: x, done: ok }; }); }
  async function walkTo(x) {
    const S = L.surf[C.lv]; x = clamp(x, S.lo, S.hi); const dx = x - C.x; if (Math.abs(dx) < 30) return;
    const need = dx > 0 ? 1 : -1, pre = upSeq();
    if (need !== C.face) { if (!pre.length && !STANDS.has(C.name)) pre.push("s2st"); pre.push("turn"); }
    await seq(pre);
    play("walk", 320); await wait(330);
    await moveTo(x);
  }
  async function faceTo(d) { if (C.face === d) return; await seq([...standUp(), "turn"]); }
  async function hop(B) {
    const A = C.lv, [x0, x1] = hopPoints(A, B), dir = x1 > x0 ? 1 : -1;
    await walkTo(x0); await faceTo(dir);
    const F = SHEET.vjump, dy = L.surf[B].y - L.surf[A].y, txd = ((F.tx?.[F.length - 1] || 0) - (F.tx?.[12] || 0)) * dir;
    C.jmp = { f0: 74, f1: 92, air: 0.5 + Math.abs(dy) / 2200, dx: x1 - C.x - txd, dy, arc: dy < 0 ? 90 : 50, to: B, landed: false };
    try { await seq(["jump"], 320); } finally {
      if (C.jmp) { C.x += C.jx; C.lv = B; C.jx = C.jy = 0; C.jmp = null; }
    }
  }
  function pathTo(B) { const P = []; let a = C.lv; while (a !== B) { a += B > a ? 1 : -1; P.push(a); } return P; }
  async function goTo(lv, x) { for (const b of pathTo(lv)) await hop(b); if (x != null) await walkTo(x); await seq(toSit()); hold("sit"); }

  // ================================================================ tính cách: đanh đá, kiêu, độc lập (như na bên my-bit) – nói cộc, chọc lại, không phải lúc nào cũng nghe lời
  const LINES = {
    poke: ["Gì", "Bỏ tay ra", "Lại nữa hả", "na cào đấy", "Rảnh ghê ha", "Muốn cưng nựng thì đi nuôi chó", "Chọc nữa là tính phí", "Hừ", "Bận lắm. Bận nhìn anh", "na, nhớ tên chưa", "Tay để yên", "Ai cho sờ"],
    poke2: ["Đã bảo bỏ tay ra", "Lần hai rồi đó", "Hừ. Kiên nhẫn của mèo có hạn", "Thêm phát nữa là na giận"],
    enough: ["Đủ rồi đó", "na đi đây", "Không chơi với anh nữa", "Tìm mèo khác mà chọc"],
    ignore: ["Ừ", "Lát", "Không tiếp khách giờ này", "Để lại lời nhắn", "Bận, đang suy nghĩ chuyện lớn"],
    wake: ["Gì", "Ai cho đánh thức", "Năm phút nữa", "na không ngủ, na suy nghĩ", "Mơ đang đẹp", "Ngủ chút cũng không yên", "Gọi gì giờ này"],
    go: ["Đi thì đi. Vì na muốn thôi", "Tránh đường", "Ừ, na tới. Đừng quen", "Chỗ đó cũng được. Tạm"],
    refuse: ["Không. Chỗ này của na", "Tự mà leo", "Ra lệnh cho chó đi", "na không nhận lệnh", "Để sau. Sau là bao giờ thì chưa biết"],
    climb: ["Lên cao cho thoáng", "Tránh đường", "Nhìn gì, chưa thấy mèo nhảy à"],
    top: ["Chỗ cao này của na", "Từ đây nhìn ai cũng thấp", "Trên này gió mát, dưới kia ồn"],
    floor: ["Sàn mát. Đừng hỏi", "Xuống đây cho gần đồ ăn", "Kệ cao mỏi chân lắm"],
    groom: ["Đừng nhìn, na đang làm đẹp", "Lông mượt thế này là công sức đó", "Tắm mèo là việc riêng"],
    look: ["Có con gì trên kia", "Không phải việc của anh", "Nghe thấy gì đó. Anh thì không"],
    roll: ["Không ai thấy gì hết", "na đang thư giãn chiến lược"],
    stretch: ["Ngủ đủ rồi", "Vươn vai rồi đi tuần"],
    nap: ["Đi ngủ. Cấm gọi", "Mười phút thôi. Hoặc ba tiếng", "Ngủ cũng là một kỹ năng"],
    loaf: ["Ổ bánh mì này không ăn được", "Nằm thế này là sang"],
    meow: ["Meo. Dịch: đói", "Meo. Không phải chào anh đâu"],
    book: ["Sách để nằm lên, không phải để đọc", "Cuốn này na đọc rồi. Dở", "Đọc nhiều thế, có nhớ gì không", "Kệ này na quản"],
    gen: ["na không phán xét, na chỉ nhìn, lâu", "Ồn ào quá", "Ngẩng cằm lên, thế mới sang", "Bấm từ tốn thôi, đừng như mèo hoang", "na kén ăn, anh kén việc giùm cái"],
    aris: ["Cà phê thì Americano Starbucks, khỏi bàn", "Bình tĩnh là món phụ kiện đẹp nhất", "na không đuổi, na đợi nó tới", "na chỉ dùng thời gian cho việc đáng, như ngủ", "Sang là biết ngồi yên"],
    long: ["Nhìn mèo cả buổi, rảnh ghê ha", "Mắt nghỉ chút đi, nhìn xa xa ấy", "Uống nước đi, na không nhắc lần hai đâu", "Ngồi lâu quá, na tưởng anh là đồ nội thất"],
    night: ["Khuya rồi, mèo còn biết đi ngủ", "Giờ này na còn ngủ, anh thua na rồi", "Tắt màn hình đi"],
    back: ["Về rồi hả", "Đi đâu mà lâu thế", "À, nhớ ra na rồi à", "Về đúng lúc na vừa định ngủ"],
    dawn: ["Dậy sớm thế. Định làm gì", "Gà chưa gáy đã mở app"],
    morning: ["Dậy rồi hả", "Americano trước, nhìn mèo sau", "Rửa mặt chưa mà đòi xem na"],
    noon: ["Trưa rồi mới ghé. Ăn cơm chưa", "Nghỉ trưa thì nghỉ"],
    afternoon: ["Chiều rồi mới nhớ tới na à", "Chiều buồn ngủ, đừng làm phiền"],
    evening: ["Tối rồi. Làm xong việc chưa", "Ăn tối chưa"],
    nightHi: ["Giờ này còn chưa ngủ?", "Mất ngủ thì đếm cừu, đừng đếm mèo"],
    lampOff: ["Tắt đèn rồi. na ngủ đây", "Tối thế này ai thấy na đẹp", "Tiết kiệm điện à"],
    lampOn: ["Chói", "Ai bật đèn đấy", "Đang ngủ mà"],
    live: ["Chụp đẹp vào. Góc trái của na", "Làm hình nền thì được. Trả bằng pate", "Mỗi lần mở khoá là phải thấy na. Hợp lý"],
  };
  const recent = [];
  const line = (k) => { const A = LINES[k] || LINES.gen, fresh = A.filter((x) => !recent.includes(x)), x = pick(fresh.length ? fresh : A); recent.push(x); if (recent.length > 14) recent.shift(); return x; };
  const bub = document.getElementById("say"); let bubT = 0, bubOn = false, chatAt = 0;
  function say(k, ms = 3600) {
    if (!bub || C.frozen) return; const txt = LINES[k] ? line(k) : k;
    bub.querySelector("span").textContent = txt; bub.classList.add("on"); bubOn = true; placeBubble();
    clearTimeout(bubT); bubT = setTimeout(() => { bub.classList.remove("on"); bubOn = false; }, Math.max(ms, 1400 + txt.length * 55));
  }
  const hush = () => { if (!bub) return; clearTimeout(bubT); bub.classList.remove("on"); bubOn = false; };
  function placeBubble() {
    if (!bub || !C.sh) return; const S = L.surf[C.lv], e = C.sh.eye, bb = E.bbox(C.sh);
    const hx = (C.x + C.jx + (e ? e[0] : (bb[0] + bb[2]) / 2) * C.face) * L.s + FX.ox, top = (S.y + C.jy + bb[1]) * L.s + FX.oy;
    const w = bub.offsetWidth || 120, x = clamp(hx - w / 2, 10, L.W - w - 10);
    bub.style.transform = `translate3d(${x.toFixed(1)}px,${(top - bub.offsetHeight - 12).toFixed(1)}px,0)`;
    bub.style.setProperty("--tx", clamp(hx - x, 14, w - 14).toFixed(0) + "px");
  }
  // nói vu vơ: thưa thôi (mèo kiêu, không nói nhiều) – tối thiểu ~70 giây một câu
  function chat(k, p = 0.35) { if (now() < chatAt || Math.random() > p) return; chatAt = now() + rnd(70e3, 150e3); say(k); }
  const chatter = () => { const h = new Date().getHours(); if (h >= 0 && h < 5) return "night"; if (now() > 25 * 60e3 && Math.random() < 0.3) return "long"; const S = L.surf[C.lv]; if (S.side !== "F" && Math.random() < 0.35) return "book"; return Math.random() < 0.4 ? "aris" : "gen"; };

  const B = {
    rest: async () => { await seq(toSit()); hold("sit"); chat(chatter(), 0.3); await wait(rnd(6e3, 14e3)); },
    groom: async () => { await seq(toSit()); chat("groom", 0.25); await seq([Math.random() < 0.65 ? "gpaw" : "gbody"]); hold("sit"); },
    look: async () => { await seq(toSit()); chat("look", 0.25); await seq(["look"]); hold("sit"); },
    lick: async () => { await seq([...toSit(), "lick"]); hold("sit"); },
    loaf: async () => { if (!LIES.has(C.name)) await seq([...toSit(), "loafIn"]); hold("loafH"); chat("loaf", 0.2); await wait(rnd(18e3, 45e3)); },
    nap: async () => { const curl = Math.random() < 0.5; chat("nap", 0.3); await seq([...upSeq(), ...(STANDS.has(C.name) || upSeq().length ? [] : ["s2st"]), curl ? "l2c" : "s2l"]); hold(curl ? "vcurl" : "vlie"); await wait(rnd(8e3, 16e3));
      hold("sleep", 1400); await wait(rnd(40e3, 110e3)); await seq(["wake", "st2s"]); hold("sit"); chat("stretch", 0.2); },
    stretch: async () => { await seq([...standUp(), "stretch", "st2s"]); hold("sit"); chat("stretch", 0.2); },
    meow: async () => { await seq(standUp()); chat("meow", 0.6); await seq(["meow", "st2s"]); hold("sit"); },
    roll: async () => { await seq([...toSit(), "roll"]); hold("sit"); chat("roll", 0.4); },
    wander: async () => { const S = L.surf[C.lv]; if (S.hi - S.lo < 80) return B.rest(); await walkTo(rnd(S.lo, S.hi)); await seq(["st2s"]); hold("sit"); },
    climb: async () => { const up = C.lv < L.surf.length - 1, dn = C.lv > 0, go = up && (!dn || Math.random() < 0.55) ? C.lv + 1 : C.lv - 1; if (!up && !dn) return B.wander();
      chat("climb", 0.15); await hop(go); await seq(toSit()); hold("sit"); if (C.lv === L.surf.length - 1) chat("top", 0.5); else if (C.lv === 0) chat("floor", 0.4); },
  };
  function nextBehavior() {
    const h = new Date().getHours(), night = h >= 23 || h < 6, W = [["rest", 3], ["groom", 2], ["look", 1.6], ["lick", 0.8], ["loaf", 1.6], ["nap", night ? 4 : 1.1], ["stretch", 0.9], ["meow", 0.35], ["roll", 0.3], ["wander", 2], ["climb", C.lv === 0 ? 3.2 : 2.4]];
    const ok = W.filter(([k]) => ({ groom: has("gpaw", "gbody"), look: has("look"), lick: has("lick"), loaf: has("loafIn"), nap: has("l2c", "s2l", "sleep", "wake"), stretch: has("stretch"), meow: has("meow"), roll: has("roll") }[k] ?? true));
    let t = ok.reduce((s, w) => s + w[1], 0) * Math.random(); for (const [k, w] of ok) { if ((t -= w) <= 0) return k; } return "rest";
  }
  async function life() {
    for (;;) {
      if (C.frozen) { await new Promise((r) => setTimeout(r, 200)); continue; }
      try {
        if (C.goal) { const g = C.goal; C.goal = null; await g(); }
        else { await B[nextBehavior()](); await wait(rnd(3500, 9000)); }
      } catch (e) { if (e !== ABORT) { console.error(e); await new Promise((r) => setTimeout(r, 500)); } }
      await new Promise((r) => setTimeout(r, 0));
    }
  }
  function command(fn) { if (C.jmp || C.frozen) return false; C.goal = fn; interrupt(); return true; }
  // chọc liên tục: lần 1–2 cáu nhẹ · lần 3 quất đuôi · lần 4 bỏ sang kệ khác. Thỉnh thoảng lờ luôn (mèo độc lập)
  const P = { n: 0, at: 0 };
  function tapCat() {
    if (C.jmp || C.frozen) return;
    const t = now(); if (t < (P.sulk || 0)) return say("ignore");      // đang dỗi → lờ đi
    P.n = t - P.at < 20e3 ? P.n + 1 : 1; P.at = t;
    if (NAPS.has(C.name) || LIES.has(C.name)) { say("wake"); return command(async () => { await seq(["wake", "st2s"]); hold("sit"); }); }
    if (P.n >= 4) { P.n = 0; P.sulk = t + 15e3; say("enough"); const go = C.lv < L.surf.length - 1 ? C.lv + 1 : C.lv - 1; return command(async () => { if (has("annoy")) await seq([...standUp(), "annoy"]); await hop(go); await seq(toSit()); hold("sit"); }); }
    if (P.n === 3 && has("annoy")) { say("poke2"); return command(async () => { await seq([...standUp(), "annoy", "st2s"]); hold("sit"); }); }
    if (P.n === 1 && Math.random() < 0.2) return say("ignore");
    say(P.n === 2 ? "poke2" : "poke");
    const k = pick((STANDS.has(C.name) ? ["meow", "swat", "meow"] : ["startle", "look", "gpaw", "startle", "roll"]).filter((n) => has(n))) || "startle";
    command(async () => { if (k === "startle" || k === "roll" || k === "look" || k === "gpaw") await seq([...toSit(), k]); else await seq([...standUp(), k, "st2s"]); hold("sit"); });
  }
  function tapAt(px, py) {
    { const [lx, ly] = lampPos(), wx = (px - FX.ox * 0.3) / L.s, wy = (py - FX.oy * 0.3) / L.s; if (Math.hypot(wx - lx, wy - (ly - 30)) < 170 && !C.frozen) return toggleLamp(), true; }
    const r = catRect(); if (r && px > r[0] - 24 && px < r[2] + 24 && py > r[1] - 24 && py < r[3] + 24) { haptic(); return tapCat(), true; }
    const wx = (px - FX.ox) / L.s, wy = (py - FX.oy) / L.s;
    for (const S of L.surf) if (wy > S.y - 330 && wy < S.y + 60 && wx > S.x0 && wx < S.x1) {
      if (C.jmp || C.frozen) return true;
      if (Math.random() < 0.25) { say("refuse"); if (!NAPS.has(C.name)) command(async () => { await seq([...toSit(), "look"]); hold("sit"); }); return true; }      // không phải lúc nào cũng nghe lời
      const x = clamp(wx, S.lo, S.hi); if (S.i !== C.lv || Math.abs(x - C.x) > 60) say("go", 2600); command(() => goTo(S.i, x)); return true;
    }
    return false;
  }
  function greet() { const h = new Date().getHours(); say(h < 5 ? "nightHi" : h < 7 ? "dawn" : h < 11 ? "morning" : h < 14 ? "noon" : h < 18 ? "afternoon" : h < 22 ? "evening" : "nightHi", 4200); chatAt = now() + 60e3; }
  const haptic = (k = "tap") => { try { window.webkit?.messageHandlers?.haptic?.postMessage(k); } catch (e) {} };

  // ================================================================ chạy
  const cv = document.getElementById("cv"); let g = null;
  let dpr = 1, lastT = 0, running = true;
  function resize() { dpr = Math.min(3, window.devicePixelRatio || 1); const W = innerWidth, H = innerHeight; cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); cv.style.width = W + "px"; cv.style.height = H + "px";
    const keep = L.surf[C.lv] ? C.lv : 0; layout(W, H); C.lv = Math.min(keep, L.surf.length - 1); const S = L.surf[C.lv]; C.x = clamp(C.x, S.lo, S.hi); }
  function frame(t) {
    if (!running) return;
    const dt = lastT ? Math.min(0.1, (t - lastT) / 1000) : 0; lastT = t; T += dt * 1000;
    update(dt); fxUpdate(dt); render(g, dpr, L.W, L.H); if (bubOn) placeBubble();
    requestAnimationFrame(frame);
  }
  // đổi nền: ảnh cảnh cũ phủ lên, khoét vòng tròn lan ra từ nút bấm (giảm chuyển động → mờ dần)
  function reveal(x, y) {
    if (!cv || !g || !running) return; let fx = document.getElementById("fx");
    if (!fx) { fx = document.createElement("canvas"); fx.id = "fx"; document.body.appendChild(fx); }
    fx.width = cv.width; fx.height = cv.height; fx.style.cssText = `position:fixed;inset:0;width:${L.W}px;height:${L.H}px;pointer-events:none;opacity:1`;
    fx.getContext("2d").drawImage(cv, 0, 0);
    const t0 = performance.now(), D = RM.matches ? 320 : 720, Rmax = Math.hypot(Math.max(x, L.W - x), Math.max(y, L.H - y)) + 40;
    const step = (t) => { const u = Math.min(1, (t - t0) / D), e = u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2;
      if (RM.matches) fx.style.opacity = String(1 - e);
      else { const r = e * Rmax; fx.style.webkitMaskImage = fx.style.maskImage = `radial-gradient(circle at ${x}px ${y}px, transparent ${r.toFixed(1)}px, #000 ${(r + 1.5).toFixed(1)}px)`; }
      if (u < 1) requestAnimationFrame(step); else fx.remove(); };
    requestAnimationFrame(step);
  }
  function setTheme(th, save, at) { if (at && (th === "light" ? "light" : "dark") !== theme) reveal(at.x ?? L.W - 40, at.y ?? 40); theme = th === "light" ? "light" : "dark"; document.documentElement.dataset.theme = theme; static_ = null; if (save) try { localStorage.setItem("na.theme", theme); } catch (e) {}
    try { window.webkit?.messageHandlers?.theme?.postMessage(theme); } catch (e) {} }

  async function boot() {
    g = cv.getContext("2d", { alpha: false });
    let th = window.NA_THEME || null; try { th = localStorage.getItem("na.theme") || th; } catch (e) {}
    setTheme(th || (matchMedia("(prefers-color-scheme: light)").matches ? "light" : "dark"));
    resize(); addEventListener("resize", resize);
    await Promise.all(CORE.map((n) => E.loadSheet(n)));
    // vị trí đầu: tầng giữa, ngồi
    C.lv = Math.min(L.surf.length - 1, Math.max(0, Math.floor(L.surf.length / 2))); const S = L.surf[C.lv]; C.x = (S.lo + S.hi) / 2; C.face = S.side === "R" ? -1 : 1;
    play("sit"); C.ready = true; document.body.classList.add("ready");
    requestAnimationFrame(frame); life(); setTimeout(greet, 1400);
    REST.reduce((p, n) => p.then(() => E.loadSheet(n).catch(() => null)), Promise.resolve());
  }

  // ================================================================ xuất Live Photo: chạy cảnh theo khung (đồng hồ ảo), vẽ ra ảnh JPEG từng khung
  const LIVE = {
    tail: { label: "Ngồi vẫy đuôi", clip: "sit", ph: 30 },
    groom: { label: "Liếm chân", clip: "gpaw", ph: 26 },
    look: { label: "Ngước nhìn", clip: "look", ph: 18 },
    yawn: { label: "Ngáp, vươn vai", clip: "wake", ph: 30 },
    loaf: { label: "Nằm thở", clip: "loafH", ph: 0 },
    sleep: { label: "Ngủ say", clip: "sleep", ph: 0 },
  };
  async function exportLive(opt) {
    const A = LIVE[opt.action] || LIVE.tail, pw = opt.w & ~1, ph = opt.h & ~1, fps = opt.fps || 30, n = Math.round((opt.secs || 3) * fps);
    hush(); running = false; C.frozen = true; FX.frozen = true; FX.ox = FX.oy = 0; interrupt(); C.goal = null; C.jmp = null; C.jx = C.jy = 0;
    await E.loadSheet(CL[A.clip].sh);
    const c = CL[A.clip], F = SHEET[c.sh]; leave(false); C.anch = 0; C.name = A.clip; C.clip = c; C.ph = A.ph; C.snap = null; C.onEnd = null; C.sh = F[(c.a || 0) + Math.floor(A.ph)];
    C.blT = T + 1e9;      // không chớp mắt trong Live Photo (khung đầu = ảnh tĩnh)
    const off = document.createElement("canvas"); off.width = pw; off.height = ph; const og = off.getContext("2d", { alpha: false }), k = pw / L.W;
    const out = [];
    for (let f = 0; f < n; f++) {
      if (f) { T += 1000 / fps; update(1 / fps); fxUpdate(1 / fps); } else update(0);
      render(og, k, L.W, L.H);
      const url = off.toDataURL("image/jpeg", 0.9), b64 = url.slice(url.indexOf(",") + 1);
      if (opt.sink) await opt.sink(f, b64); else out.push(b64);
      opt.progress?.(f + 1, n);
      if (f % 6 === 5) await new Promise((r) => setTimeout(r, 0));
    }
    static_ = null; C.blT = 0; C.frozen = false; FX.frozen = false; running = true; lastT = 0; requestAnimationFrame(frame); setTimeout(() => say("live"), 600);
    return out;
  }

  // app native: web dựng khung → gửi từng khung sang Swift ghép Live Photo
  async function liveToNative(action) {
    const H = window.webkit?.messageHandlers?.live; if (!H) throw new Error("Không có cầu nối native");
    const d = Math.min(3, devicePixelRatio || 1), w = Math.round(L.W * d) & ~1, h = Math.round(L.H * d) & ~1, fps = 30, secs = 3;
    await H.postMessage({ type: "begin", w, h, fps, n: fps * secs });
    await exportLive({ action, w, h, fps, secs, sink: (i, b64) => H.postMessage({ type: "frame", i, b64 }) });
    return await H.postMessage({ type: "done" });
  }

  // ================================================================ ảnh tĩnh cho widget / biểu tượng (dựng sẵn lúc build)
  const POSES = { sit: ["vsit", 0], look: ["vlook", 60], groom: ["vgpaw", 70], loaf: ["vloaf", 150], lie: ["vs2l", 150], sleep: ["vsleep", 0], stretch: ["vstr", 62], meow: ["vmeow", 70], stand: ["vturn", 0] };
  async function still(o) {
    const [nm, fi] = POSES[o.pose] || POSES.sit, F = await E.loadSheet(nm), sh = F[Math.min(fi, F.length - 1)];
    document.body.classList.add("still", "ready"); document.documentElement.style.background = document.body.style.background = "transparent";
    setTheme(o.theme || "dark"); const w = o.w, h = o.h, c = document.getElementById("cv"); c.width = w; c.height = h; c.style.width = w + "px"; c.style.height = h + "px";
    const g2 = c.getContext("2d"), mask = o.kind === "mask" || o.kind === "maskc";
    g2.clearRect(0, 0, w, h); if (!mask) { g2.fillStyle = THEMES[theme].bg; g2.fillRect(0, 0, w, h); }
    // 1 kệ ngang: sách bên trái, na ngồi bên phải
    const u = h / (o.kind === "icon" ? 560 : mask ? 340 : 520), shelfY = h * (o.kind === "icon" ? 0.74 : o.kind === "maskc" ? 0.86 : mask ? 0.9 : 0.8), r = seeded(7 + (o.seed || 0));
    LWF = (o.kind === "icon" ? 3.2 : 1.5) / u;
    g2.save(); g2.scale(u, u); const Wu = w / u;
    if (o.kind === "mask") { g2.fillStyle = "#fff"; g2.fillRect(-10, shelfY / u, Wu + 20, 14); }
    else if (o.kind !== "maskc") {
      const S = { side: "L", x0: o.kind === "icon" ? Wu * 0.08 : -20, x1: o.kind === "icon" ? Wu * 0.92 : Wu + 20, y: shelfY / u, bk: [o.kind === "icon" ? Wu * 0.14 : 30, (o.kind === "icon" ? Wu * 0.14 : 30) + Math.min(260, Wu * 0.3)] };
      g2.lineCap = "round"; g2.lineJoin = "round"; drawShelfBare(g2, S, r);
    }
    const bb = E.bbox(sh), cxp = o.cx != null ? o.cx * Wu : Wu * 0.66, sc = (o.catH || 0.62) * (shelfY / u) / Math.max(230, -bb[1]);
    g2.translate(cxp - ((bb[0] + bb[2]) / 2) * sc, shelfY / u); g2.scale(sc, sc);
    if (!mask) { const rx = (bb[2] - bb[0]) * 0.45; g2.save(); g2.translate((bb[0] + bb[2]) / 2, 2); g2.scale(1, 0.12); const gr = g2.createRadialGradient(0, 0, 0, 0, 0, rx); gr.addColorStop(0, `rgba(0,0,0,${theme === "dark" ? 0.6 : 0.22})`); gr.addColorStop(1, "rgba(0,0,0,0)"); g2.fillStyle = gr; g2.beginPath(); g2.arc(0, 0, rx, 0, 6.2832); g2.fill(); g2.restore(); }
    E.drawCat(g2, sh, { dark: theme === "dark", px: u * sc, mask });
    g2.restore();
    document.title = "ok";
  }
  function drawShelfBare(g, S, r) {
    const th = 18; g.fillStyle = ink(0.1); g.fillRect(S.x0, S.y, S.x1 - S.x0, th); g.strokeStyle = ink(0.95); g.lineWidth = 2.6 * LWF; g.strokeRect(S.x0, S.y, S.x1 - S.x0, th);
    const [b0, b1] = S.bk; let x = b0; while (x < b1 - 20) { const w = 24 + r() * 24; drawBook(g, x, S.y, Math.min(w, b1 - x), 150 + r() * 95, r, 0); x += w + 0.5; }
    drawBook(g, b1 + 30, S.y, 30, 190, r, -0.18);
  }

  // ================================================================ giao diện
  window.NaScene = { say, LINES, tilt, liveToNative, toggleLamp, setTheme, theme: () => theme, exportLive, LIVE, tapAt, still, C, L, layout, render };
  if (Q.get("mode") === "still") { still({ pose: Q.get("pose"), theme: Q.get("theme"), w: +Q.get("w") || 512, h: +Q.get("h") || 512, kind: Q.get("kind") || "widget", cx: Q.has("cx") ? +Q.get("cx") : null, catH: Q.has("ch") ? +Q.get("ch") : null }); return; }
  if (cv) boot();
  let hidAt = 0;
  document.addEventListener("visibilitychange", () => { if (document.hidden) { hidAt = Date.now(); return; } lastT = 0; if (C.ready && hidAt && Date.now() - hidAt > 10 * 60e3) setTimeout(() => say(new Date().getHours() < 5 ? "nightHi" : "back"), 900); });
})();
