import Foundation
import CoreGraphics

// Bộ máy hình mèo (chuyển từ my-bit/site/mascot.js sang Swift).
// Đơn vị: điểm ảnh bản gốc của video · gốc toạ độ = giữa thân, mặt đất y = 0 · mặt hướng phải.

/// 1 đa giác: t = 0 khối đen · 1 lỗ (mắt, nét cắt) · 2 vòng cổ vàng · 3 lưỡi hồng
struct Poly: @unchecked Sendable {
    let t: Int
    let p: [Float]
    let n: Int
    let cx: Float, cy: Float, ar: Float

    init(t: Int, p: [Float]) {
        self.t = t; self.p = p
        let n = p.count / 2; self.n = n
        var cx: Float = 0, cy: Float = 0, ar: Float = 0
        p.withUnsafeBufferPointer { b in
            for i in 0..<n {
                cx += b[2 * i]; cy += b[2 * i + 1]
                let j = (i + 1) % n
                ar += b[2 * i] * b[2 * j + 1] - b[2 * j] * b[2 * i + 1]
            }
        }
        self.cx = n > 0 ? cx / Float(n) : 0
        self.cy = n > 0 ? cy / Float(n) : 0
        self.ar = abs(ar / 2)
    }

    /// lỗ nhỏ / mảnh như sợi chỉ chỉ loé 1–2 khung → bỏ
    var keep: Bool {
        if t != 1 { return true }
        var len: Float = 0
        for i in 0..<n { let j = (i + 1) % n; len += hypotf(p[2 * j] - p[2 * i], p[2 * j + 1] - p[2 * i + 1]) }
        return ar >= 80 && (2 * ar) / max(len, 1) >= 3
    }
}

/// 1 dáng của na (khung video, khung giữa, hoặc dáng nắn giữa 2 khung)
final class Shape: @unchecked Sendable {
    let id: String?
    private(set) var polys: [Poly]
    let eye: [Float]?      // [x, y] hoặc [x, y, x2, y2, độ hiện mắt xa]
    let pe: [Float]?       // cỡ mắt đo từ video
    let eyeK: Float

    init(id: String?, polys: [Poly], eye: [Float]?, pe: [Float]?, eyeK: Float = 1) {
        self.id = id; self.polys = polys; self.eye = eye; self.pe = pe; self.eyeK = eyeK
    }

    private(set) lazy var bbox: CGRect = {
        var x0: Float = .greatestFiniteMagnitude, x1: Float = -.greatestFiniteMagnitude, y0: Float = .greatestFiniteMagnitude, y1: Float = -.greatestFiniteMagnitude
        for q in self.polys where q.t == 0 {
            var i = 0
            while i < q.p.count { x0 = min(x0, q.p[i]); x1 = max(x1, q.p[i]); y0 = min(y0, q.p[i + 1]); y1 = max(y1, q.p[i + 1]); i += 2 }
        }
        if x1 < x0 { return .zero }
        return CGRect(x: CGFloat(x0), y: CGFloat(y0), width: CGFloat(x1 - x0), height: CGFloat(y1 - y0))
    }()

    /// đường viền theo loại (dựng 1 lần cho khung có tên)
    private var cache: [Int: CGPath] = [:]
    func path(_ types: Set<Int>) -> CGPath {
        let key = types.reduce(0) { $0 | (1 << $1) }
        if let c = cache[key] { return c }
        let m = CGMutablePath()
        for q in polys where types.contains(q.t) && q.n > 2 {
            m.move(to: CGPoint(x: CGFloat(q.p[0]), y: CGFloat(q.p[1])))
            var i = 1
            while i < q.n { m.addLine(to: CGPoint(x: CGFloat(q.p[2 * i]), y: CGFloat(q.p[2 * i + 1]))); i += 1 }
            m.closeSubpath()
        }
        if id != nil { cache[key] = m }
        return m
    }

    func has(_ t: Int) -> Bool { polys.contains { $0.t == t } }
    func dropCollar() { polys.removeAll { $0.t == 2 }; cache.removeAll() }

    /// dời / lật dáng (giữ chiều viền khi lật)
    func shifted(_ dx: Float, flip: Bool) -> Shape {
        let X: (Float) -> Float = flip ? { dx - $0 } : { $0 - dx }
        var e: [Float]? = nil
        if let s = eye { e = s.count > 2 ? [X(s[0]), s[1], X(s[2]), s[3], s.count > 4 ? s[4] : 1] : [X(s[0]), s[1]] }
        let ps = polys.map { q -> Poly in
            var o = [Float](repeating: 0, count: q.p.count)
            for i in 0..<q.n { let j = flip ? q.n - 1 - i : i; o[2 * j] = X(q.p[2 * i]); o[2 * j + 1] = q.p[2 * i + 1] }
            return Poly(t: q.t, p: o)
        }
        return Shape(id: nil, polys: ps, eye: e, pe: pe, eyeK: eyeK)
    }
}

// MARK: - Nắn hình giữa 2 dáng

struct MorphPair { let a: [Float]?; let b: [Float]?; let t: Int; let cx: Float; let cy: Float; let out: Bool; let inn: Bool }
struct MorphMap { let pairs: [MorphPair]; let eA: [Float]?; let eB: [Float]?; let pA: [Float]?; let pB: [Float]? }

enum Morph {
    static func resamp(_ a: Poly, _ n: Int) -> [Float] {
        if a.n == n { return a.p }
        var o = [Float](repeating: 0, count: n * 2)
        for i in 0..<n {
            let f = Float(i * a.n) / Float(n), j = Int(f), u = f - Float(j), k = (j + 1) % a.n
            o[2 * i] = a.p[2 * j] + (a.p[2 * k] - a.p[2 * j]) * u
            o[2 * i + 1] = a.p[2 * j + 1] + (a.p[2 * k + 1] - a.p[2 * j + 1]) * u
        }
        return o
    }

    /// xoay vòng điểm đầu của b cho khớp a nhất (so sau khi đưa 2 hình về cùng tâm)
    static func align(_ a: Poly, _ b: [Float]) -> [Float] {
        let n = a.n, A = a.p, step = n > 60 ? 2 : 1
        var bx: Float = 0, by: Float = 0
        for i in 0..<n { bx += b[2 * i]; by += b[2 * i + 1] }
        bx = bx / Float(n) - a.cx; by = by / Float(n) - a.cy
        var best = 0, bd = Float.greatestFiniteMagnitude
        var s = 0
        while s < n {
            var d: Float = 0, i = 0
            while i < n {
                let j = ((i + s) % n) * 2, dx = A[2 * i] - b[j] + bx, dy = A[2 * i + 1] - b[j + 1] + by
                d += dx * dx + dy * dy
                if d > bd { break }
                i += 2
            }
            if d < bd { bd = d; best = s }
            s += step
        }
        var o = [Float](repeating: 0, count: n * 2)
        for i in 0..<n { let j = ((i + best) % n) * 2; o[2 * i] = b[j]; o[2 * i + 1] = b[j + 1] }
        return o
    }

    private static var D = [Float]()

    /// ghép điểm theo DTW trong dải quanh đường chéo → đuôi khớp đuôi, chân khớp chân
    static func dtw(_ a: Poly, _ b: [Float]) -> ([Float], [Float]) {
        let n = a.n, A = a.p
        var bx: Float = 0, by: Float = 0
        for i in 0..<n { bx += b[2 * i]; by += b[2 * i + 1] }
        bx = bx / Float(n) - a.cx; by = by / Float(n) - a.cy
        if D.count < n * n { D = [Float](repeating: 0, count: n * n) }
        var bestT = Float.greatestFiniteMagnitude
        var bestP: [Int] = [], bestB: [Float] = []
        let BW = max(12, Int((Float(n) * 0.3).rounded(.up)))
        for off in [0, -6, 6] {
            var B = [Float](repeating: 0, count: n * 2)
            for i in 0..<n { let j = (((i + off) % n) + n) % n; B[2 * i] = b[2 * j] - bx; B[2 * i + 1] = b[2 * j + 1] - by }
            D.withUnsafeMutableBufferPointer { D in
                for i in 0..<n {
                    let j0 = max(0, i - BW), j1 = min(n - 1, i + BW), r = i * n
                    if j0 > 0 { D[r + j0 - 1] = .infinity }
                    if j1 < n - 1 { D[r + j1 + 1] = .infinity }
                    for j in j0...j1 {
                        let dx = A[2 * i] - B[2 * j], dy = A[2 * i + 1] - B[2 * j + 1], c = dx * dx + dy * dy
                        if i == 0 && j == 0 { D[r + j] = c; continue }
                        let x = (i > 0 && j > 0) ? D[r - n + j - 1] : .infinity
                        let y = i > 0 ? D[r - n + j] + c : .infinity
                        let z = j > 0 ? D[r + j - 1] + c : .infinity
                        D[r + j] = c + min(x, min(y, z))
                    }
                }
            }
            let T = D[n * n - 1]
            if T >= bestT { continue }
            bestT = T
            var P: [Int] = [n - 1, n - 1]
            var i = n - 1, j = n - 1
            while i > 0 || j > 0 {
                if i == 0 { j -= 1 } else if j == 0 { i -= 1 } else {
                    let x = D[(i - 1) * n + j - 1], y = D[(i - 1) * n + j], z = D[i * n + j - 1]
                    if x <= y && x <= z { i -= 1; j -= 1 } else if y <= z { i -= 1 } else { j -= 1 }
                }
                P.append(i); P.append(j)
            }
            bestP = P; bestB = B
        }
        let K = bestP.count / 2
        var oa = [Float](repeating: 0, count: K * 2), ob = [Float](repeating: 0, count: K * 2)
        for k in 0..<K {
            let i = bestP[2 * (K - 1 - k)], j = bestP[2 * (K - 1 - k) + 1]
            oa[2 * k] = A[2 * i]; oa[2 * k + 1] = A[2 * i + 1]
            ob[2 * k] = bestB[2 * j] + bx; ob[2 * k + 1] = bestB[2 * j + 1] + by
        }
        return (oa, ob)
    }

    private static var cache: [String: MorphMap] = [:]

    /// cách khớp điểm giữa 2 dáng · fast: 2 khung kề nhau (gần như trùng) → chỉ xoay vòng, không DTW
    static func map(_ A: Shape, _ B: Shape, fast: Bool = false) -> MorphMap {
        let key = (A.id != nil && B.id != nil) ? "\(A.id!)>\(B.id!)" : nil
        if let key, let m = cache[key] { return m }
        var pairs: [MorphPair] = []
        var cand: [(Float, Int, Int)] = []
        for (i, a) in A.polys.enumerated() {
            for (j, b) in B.polys.enumerated() where a.t == b.t {
                let d = hypotf(a.cx - b.cx, a.cy - b.cy) / (a.t == 0 ? 400 : 60) + abs(logf((a.ar + 1) / (b.ar + 1))) * (a.t == 0 ? 0.3 : 0.25)
                if a.t != 0 && d > 1.6 { continue }
                cand.append((d, i, j))
            }
        }
        cand.sort { $0.0 < $1.0 }
        var usedA = Set<Int>(), usedB = Set<Int>()
        for (_, i, j) in cand {
            if usedA.contains(i) || usedB.contains(j) { continue }
            usedA.insert(i); usedB.insert(j)
            var a = A.polys[i]; let b = B.polys[j]
            if a.t == 0 && a.n > 220 && !fast { a = Poly(t: 0, p: resamp(a, 220)) }
            let bb = align(a, resamp(b, a.n))
            if a.t == 0 && a.n >= 100 && !fast {
                let (pa, pb) = dtw(a, bb)
                pairs.append(MorphPair(a: pa, b: pb, t: 0, cx: 0, cy: 0, out: false, inn: false))
            } else {
                pairs.append(MorphPair(a: a.p, b: bb, t: a.t, cx: 0, cy: 0, out: false, inn: false))
            }
        }
        for (i, a) in A.polys.enumerated() where !usedA.contains(i) { pairs.append(MorphPair(a: a.p, b: nil, t: a.t, cx: a.cx, cy: a.cy, out: true, inn: false)) }
        for (j, b) in B.polys.enumerated() where !usedB.contains(j) { pairs.append(MorphPair(a: nil, b: b.p, t: b.t, cx: b.cx, cy: b.cy, out: false, inn: true)) }
        let m = MorphMap(pairs: pairs, eA: A.eye, eB: B.eye, pA: A.pe, pB: B.pe)
        if let key { if cache.count > 3000 { cache.removeAll(keepingCapacity: true) }; cache[key] = m }
        return m
    }

    static func eyeMix(_ a: [Float]?, _ b: [Float]?, _ u: Float) -> [Float]? {
        guard let a, let b else { return u < 0.5 ? a : b }
        var o: [Float] = [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u]
        if a.count > 2 && b.count > 2 {
            let a4 = a.count > 4 ? a[4] : 1, b4 = b.count > 4 ? b[4] : 1
            o += [a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a4 + (b4 - a4) * u]
        } else if a.count > 2 || b.count > 2 {
            let s = a.count > 2 ? a : b, s4 = s.count > 4 ? s[4] : 1
            o += [s[2] + o[0] - s[0], s[3] + o[1] - s[1], s4 * (a.count > 2 ? 1 - u : u)]
        }
        return o
    }

    /// dáng ở mức u (0 = A, 1 = B) · keep: giữ nguyên lỗ (khung kề nhau)
    static func apply(_ m: MorphMap, _ u: Float, keep: Bool = false) -> Shape {
        var polys: [Poly] = []
        let hk = keep ? 1 : 1 - sinf(.pi * u)
        for q in m.pairs {
            if q.out || q.inn {
                let src = (q.out ? q.a : q.b)!, k = q.out ? 1 - u : u
                if k < 0.04 { continue }
                var o = [Float](repeating: 0, count: src.count)
                var i = 0
                while i < src.count { o[i] = q.cx + (src[i] - q.cx) * k; o[i + 1] = q.cy + (src[i + 1] - q.cy) * k; i += 2 }
                polys.append(Poly(t: q.t, p: o)); continue
            }
            let a = q.a!, b = q.b!
            var o = [Float](repeating: 0, count: a.count)
            for i in 0..<o.count { o[i] = a[i] + (b[i] - a[i]) * u }
            if q.t == 1 && hk < 0.999 {
                if hk < 0.06 { continue }
                let pq = Poly(t: 1, p: o)
                var i = 0
                while i < o.count { o[i] = pq.cx + (o[i] - pq.cx) * hk; o[i + 1] = pq.cy + (o[i + 1] - pq.cy) * hk; i += 2 }
            }
            polys.append(Poly(t: q.t, p: o))
        }
        let ek: Float = (m.eA != nil && m.eB != nil) ? 1 : abs(u - 0.5) * 2
        return Shape(id: nil, polys: polys, eye: eyeMix(m.eA, m.eB, u), pe: u < 0.5 ? m.pA : m.pB, eyeK: ek)
    }

    static func ease(_ u: Double) -> Double { u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2 }
}
