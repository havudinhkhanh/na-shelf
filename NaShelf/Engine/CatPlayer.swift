import Foundation

// MARK: - Bố cục kệ (đơn vị thế giới = đơn vị hình của na)

struct Surface {
    enum Side { case floor, left, right }
    let i: Int
    let y: Double
    let side: Side
    let x0: Double, x1: Double
    var lo: Double, hi: Double
    let books: ClosedRange<Double>?
}

struct Layout {
    var W: Double = 390, H: Double = 844     // điểm (pt) của màn hình
    var s: Double = 0.23                     // pt / đơn vị
    var WW: Double = 1700, WH: Double = 3600
    var floorY: Double = 3400
    var surf: [Surface] = []

    static func make(width W: Double, height H: Double, insetTop it: Double, insetBottom ib: Double) -> Layout {
        var L = Layout()
        let s = min(W / 1700, H / 2900), WW = W / s, WH = H / s
        let floorY = WH - max(ib, 18) / s - 120, yTop = max(WH * 0.36, it / s + 700), gap = 440.0
        let n = max(1, min(6, Int((floorY - yTop) / gap) + 1))
        var surf = [Surface(i: 0, y: floorY, side: .floor, x0: -40, x1: WW + 40, lo: 210, hi: WW - 520, books: nil)]
        let half = WW / 2, gp = 58.0, bw = max(170, WW * 0.12)
        for i in 1..<max(1, n) {
            let y = floorY - Double(i) * gap
            if i % 2 == 1 {
                surf.append(Surface(i: i, y: y, side: .left, x0: -30, x1: half - gp, lo: 34 + bw + 230, hi: half - gp - 120, books: 34...(34 + bw)))
            } else {
                surf.append(Surface(i: i, y: y, side: .right, x0: half + gp, x1: WW + 30, lo: half + gp + 120, hi: WW - 34 - bw - 230, books: (WW - 34 - bw)...(WW - 34)))
            }
        }
        for k in surf.indices where surf[k].hi < surf[k].lo { let m = (surf[k].lo + surf[k].hi) / 2; surf[k].lo = m; surf[k].hi = m }
        L.W = W; L.H = H; L.s = s; L.WW = WW; L.WH = WH; L.floorY = floorY; L.surf = surf
        return L
    }

    var lamp: (x: Double, y: Double) { (WW * 0.2, WH * 0.2) }

    /// chỗ bật nhảy trên tầng A → chỗ đáp trên tầng B (2 tầng kề nhau)
    func hopPoints(_ A: Int, _ B: Int) -> (Double, Double) {
        let SA = surf[A], SB = surf[B]
        func c(_ v: Double, _ S: Surface) -> Double { min(max(v, S.lo), S.hi) }
        switch SB.side {
        case .left: return (SA.side == .right ? SA.lo + 10 : c(SB.hi + 300, SA), SB.hi - 10)
        case .right: return (SA.side == .left ? SA.hi - 10 : c(SB.lo - 300, SA), SB.lo + 10)
        case .floor: return SA.side == .left ? (SA.hi - 10, c(SA.hi + 300, SB)) : (SA.lo + 10, c(SA.lo - 300, SB))
        }
    }
}

// MARK: - Đoạn phim

struct Clip {
    var sh: String
    var a = 0
    var b: Int? = nil
    var loop = false
    var yo = false          // phát tới–lui êm (giữ dáng bao lâu cũng được)
    var fps: Double = 24
}

// MARK: - na: phát clip, nắn hình, đi, nhảy

@MainActor
final class Cat {
    static let clips: [String: Clip] = [
        "sit": Clip(sh: "vsit", loop: true), "s2st": Clip(sh: "vs2st", b: 84), "st2s": Clip(sh: "vst2s", b: 62), "turn": Clip(sh: "vturn", b: 100),
        "walk": Clip(sh: "vwalk", loop: true),
        "gpaw": Clip(sh: "vgpaw"), "gbody": Clip(sh: "vgbody"), "look": Clip(sh: "vlook"), "lick": Clip(sh: "vlick"),
        "loafIn": Clip(sh: "vloaf", b: 84), "loafH": Clip(sh: "vloaf", a: 84, yo: true, fps: 12),
        "s2l": Clip(sh: "vs2l", b: 76), "vlie": Clip(sh: "vs2l", a: 76, yo: true, fps: 12),
        "l2c": Clip(sh: "vl2c", b: 104), "vcurl": Clip(sh: "vl2c", a: 104, yo: true, fps: 8),
        "sleep": Clip(sh: "vsleep", loop: true), "wake": Clip(sh: "vwake"), "l2st": Clip(sh: "vwake", a: 80),
        "stretch": Clip(sh: "vstr"), "meow": Clip(sh: "vmeow"), "startle": Clip(sh: "vstartle"), "swat": Clip(sh: "vswat"),
        "roll": Clip(sh: "vroll"), "annoy": Clip(sh: "vannoy"), "jump": Clip(sh: "vjump", a: 12),
    ]
    static let SITS: Set<String> = ["sit", "gpaw", "gbody", "look", "lick", "startle", "jump", "roll"]
    static let STANDS: Set<String> = ["walk", "s2st", "turn", "stretch", "l2st", "wake", "meow", "annoy", "swat"]
    static let LIES: Set<String> = ["s2l", "vlie", "loafIn", "loafH"]
    static let NAPS: Set<String> = ["l2c", "vcurl", "sleep"]
    static let core = ["vsit", "vs2st", "vst2s", "vturn", "vwalk", "vjump"]
    static let rest = ["vgpaw", "vlook", "vloaf", "vs2l", "vl2c", "vsleep", "vwake", "vstr", "vmeow", "vstartle", "vgbody", "vlick", "vswat", "vroll", "vannoy"]
    /// nắn hình liên tục giữa 2 mẫu kề nhau → chuyển động mịn theo đúng nhịp màn hình (120 Hz)
    static var smooth = true

    struct Walk { var to: Double; var t: Double = 0; var v: Double = 0.35 }
    struct Jump { let f0: Double, f1: Double, air: Double, dx: Double, dy: Double, arc: Double, to: Int; var landed = false }

    let store = SheetStore.shared
    var x: Double = 800, lv = 0, face: Double = 1
    var sh: Shape?
    private(set) var clip: Clip?
    private(set) var name = "sit"
    var ph: Double = 0
    private(set) var fi: (i: Int, j: Int, u: Double)?
    private var snap: (map: MorphMap, t0: Double, dur: Double)?
    private var anch = false
    private var onEnd: (() -> Void)?
    var walk: Walk?
    var jmp: Jump?
    var jx = 0.0, jy = 0.0
    var now: Double = 0
    var onLand: ((Int, Double) -> Void)?
    /// clip "đứng yên tại chỗ" (vòng lặp, giữ dáng, cú nhảy): khử độ lệch ngang của thân trong khung video
    /// (máy quay bám theo mèo nên thân xê dịch vài đơn vị mỗi khung → trước: na nằm / ngồi mà cứ trôi trái phải vài px, nhảy xong trượt lùi)
    private(set) var stab = false
    private(set) var bodyShift: Double = 0
    /// vị trí thân mèo đang vẽ (thế giới)
    var visX: Double { x + jx + face * bodyShift }
    /// đang chuyển dáng / đi / nhảy → cần vẽ mỗi nhịp màn hình
    var busy: Bool { snap != nil || walk != nil || jmp != nil }

    func has(_ names: String...) -> Bool { names.allSatisfy { n in Cat.clips[n].map { store[$0.sh] != nil } ?? false } }

    // MARK: phát

    func rebase(_ dx: Double, flip: Bool = false) {
        x += face * dx
        if let s = sh { sh = s.shifted(Float(dx), flip: flip) }
        snap = nil
        if flip { face = -face }
    }

    /// rời clip máy quay đứng yên: dời khung tới đúng chỗ thân mèo đang ở → clip sau nối tiếp không trượt
    func leave(flip: Bool) {
        if stab {
            // đổi độ khử đang dùng thành dời hình → gốc = thân mèo, clip sau nối tiếp không giật
            stab = false
            if bodyShift != 0, let s = sh { sh = s.shifted(Float(-bodyShift), flip: false) }
            bodyShift = 0
            if flip { rebase(0, flip: true) }
            return
        }
        guard anch else { if flip { rebase(0, flip: true) }; return }
        anch = false
        guard let c = clip, let F = store[c.sh], F.tx != nil, let f = fi else { if flip { rebase(0, flip: true) }; return }
        let t = Double(F.txAt(f.i)) * (1 - f.u) + Double(F.txAt(f.j)) * f.u
        if t != 0 || flip { rebase(t, flip: flip) }
    }

    func play(_ name: String, md: Double = 0.4, onEnd: (() -> Void)? = nil) {
        guard let c = Cat.clips[name], let F = store[c.sh], F.count > 0 else { onEnd?(); return }
        leave(flip: false)
        self.name = name; clip = c; ph = 0; self.onEnd = onEnd; fi = nil
        var tg = F.frames[min(c.a, F.count - 1)]
        bodyShift = 0
        if F.tx != nil && Cat.stable(name, c) {
            stab = true
            let t0 = F.txAt(c.a); if t0 != 0 { tg = tg.shifted(t0, flip: false) }      // đích nắn = khung đầu đã khử lệch
        } else if F.tx != nil {
            let t0 = Double(F.txAt(c.a)); if t0 != 0 { rebase(-t0) }; anch = true
        }
        if let cur = sh { snap = (Morph.map(cur, tg), now, max(0.05, md)) } else { sh = tg; snap = nil }
    }

    /// đặt ngay vào 1 khung (xuất Live Photo – không nắn vào)
    func force(_ name: String, ph: Double) {
        guard let c = Cat.clips[name], let F = store[c.sh] else { return }
        leave(flip: false)
        anch = false; self.name = name; clip = c; self.ph = ph; snap = nil; onEnd = nil; walk = nil; jmp = nil; jx = 0; jy = 0
        let i = min(F.count - 1, c.a + Int(ph))
        sh = F.frames[i]
        stab = F.tx != nil; bodyShift = stab ? -Double(F.txAt(i)) : 0
    }

    static func stable(_ name: String, _ c: Clip) -> Bool { c.loop || c.yo || name == "jump" }

    func hold(_ name: String, md: Double = 0.42) { if self.name != name { play(name, md: md) } }

    // MARK: mỗi khung

    func update(_ dt: Double) {
        now += dt
        guard clip != nil else { return }
        if let s = snap {
            let u = (now - s.t0) / s.dur
            if u >= 1 { snap = nil } else { sh = Morph.apply(s.map, Float(Morph.ease(u))); return }
        }
        sh = clipShape(dt)
        if stab, let c = clip, let F = store[c.sh], let f = fi {
            bodyShift = -(Double(F.txAt(f.i)) * (1 - f.u) + Double(F.txAt(f.j)) * f.u)
        }
        if var w = walk, name == "walk" {
            let left = abs(w.to - x); w.t += dt
            w.v = max(0.35, min(1, 0.35 + w.t * 1.6, 0.3 + left / 140))      // tăng tốc êm lúc bước, chậm lại trước khi dừng
            let v = 5.053 * 24 * w.v, nx = x + face * v * dt
            if (w.to - nx) * face <= 0 { x = w.to; walk = nil } else { x = nx; walk = w }
        }
        if var J = jmp, let f = fi {
            let fp = Double(f.i) + f.u, k = min(1, max(0, (fp - J.f0) / (J.f1 - J.f0))), e = k * k * (3 - 2 * k)
            jx = J.dx * (k < 1 ? 0.5 - 0.5 * cos(.pi * k) : 1)
            jy = J.dy * e - J.arc * sin(.pi * k)
            if k >= 1 && !J.landed { J.landed = true; jmp = J; onLand?(J.to, visX) }
        }
    }

    private func clipShape(_ dt: Double) -> Shape? {
        guard let c = clip, let F = store[c.sh] else { return sh }
        let a = min(c.a, F.count - 1), b = min(c.b ?? F.count - 1, F.count - 1)
        let span = Double(b - a + (c.loop ? 1 : 0))
        guard span > 0 else { return F.frames[a] }
        var rate = c.fps
        if let J = jmp { let fp = Double(a) + ph; if fp >= J.f0 - 2 && fp < J.f1 { rate = (J.f1 - J.f0) / J.air } }
        if let w = walk, name == "walk" { rate = 24 * w.v }      // chân bước theo đúng tốc độ → không trượt
        if c.loop { ph = (ph + dt * rate).truncatingRemainder(dividingBy: span) }
        else if c.yo { ph = (ph + dt * rate).truncatingRemainder(dividingBy: 2 * span) }
        else { ph = min(span, ph + dt * rate) }
        let q = c.yo ? span * (0.5 - 0.5 * cos(.pi * ph / span)) : ph
        let k = Int(q.rounded(.down)), i = a + min(k, b - a), j = i < b ? i + 1 : (c.loop ? a : i), u = min(1, q - Double(k))
        fi = (i, j, u)
        let shape = sample(F, a: a, b: b, loop: c.loop, pos: Double(a) + q)
        if !c.loop && !c.yo && ph >= span, let f = onEnd { onEnd = nil; f() }
        return shape
    }

    /// dáng tại vị trí pos (đơn vị khung chính) – nắn giữa 2 mẫu kề nhau (khung chính / khung giữa)
    private func sample(_ F: Sheet, a: Int, b: Int, loop: Bool, pos: Double) -> Shape {
        let st = F.stride
        if loop && pos > Double(b) {
            let u = pos - Double(b)
            if a == 0 && b == F.count - 1 && F.ms > 0 {
                let sp = pos * Double(st), s0 = Int(sp.rounded(.down)), v = sp - Double(s0)
                let B = s0 + 1 >= (b + 1) * st ? F.frames[a] : F.sample(s0 + 1)
                return lerp(F.sample(s0), B, v)
            }
            return lerp(F.frames[b], F.frames[a], u)
        }
        let sp = pos * Double(st), s0 = Int(sp.rounded(.down)), v = sp - Double(s0)
        if s0 >= b * st { return F.frames[b] }
        return lerp(F.sample(s0), F.sample(s0 + 1), v)
    }

    private func lerp(_ A: Shape, _ B: Shape, _ u: Double) -> Shape {
        if A === B { return A }
        if !Cat.smooth { return u < 0.5 ? A : B }
        if u < 0.03 { return A }
        if u > 0.97 { return B }
        return Morph.apply(Morph.map(A, B, fast: true), Float(u), keep: true)
    }
}
