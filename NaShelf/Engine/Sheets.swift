import Foundation

/// 1 bảng khung video (đi, ngồi, nhảy, liếm chân…) – khung chính 24/giây + khung giữa dựng sẵn
final class Sheet: @unchecked Sendable {
    let name: String
    let frames: [Shape]
    let mids: [Shape]?
    let ms: Int            // số khung giữa mỗi khoảng (2 → 72 mẫu / giây)
    let tx: [Float]?       // thân mèo lệch ngang trong từng khung (máy quay bám theo)
    let loop: Bool

    var count: Int { frames.count }
    var stride: Int { ms + 1 }

    init(name: String, frames: [Shape], mids: [Shape]?, ms: Int, tx: [Float]?, loop: Bool) {
        self.name = name; self.frames = frames; self.mids = mids; self.ms = ms; self.tx = tx; self.loop = loop
    }

    /// mẫu thứ s trên dòng thời gian mịn: s = i·(ms+1) + q · q = 0 là khung chính, q > 0 là khung giữa
    func sample(_ s: Int) -> Shape {
        let st = stride, i = min(count - 1, max(0, s / st)), q = s % st
        if q == 0 { return frames[i] }
        if let mids, i * ms + q - 1 < mids.count { return mids[i * ms + q - 1] }
        return frames[i]
    }

    /// vòng cổ chỉ loé ở 1 mẫu rồi mất (máy dò màu trong video bắt hụt) → bỏ, khỏi nhấp nháy dưới cằm
    fileprivate func steadyCollar() {
        let n = count * stride
        guard n > 2 else { return }
        let has = (0..<n).map { sample($0).has(2) }
        for s in 0..<n where has[s] {
            let prev = s > 0 ? has[s - 1] : (loop ? has[n - 1] : true), next = s < n - 1 ? has[s + 1] : (loop ? has[0] : true)
            if !prev && !next { sample(s).dropCollar() }
        }
    }

    func txAt(_ i: Int) -> Float { guard let tx, i >= 0, i < tx.count else { return 0 }; return tx[i] }

    enum Fail: Error { case format }

    static func decode(name: String, data: Data) throws -> Sheet {
        guard let d = try JSONSerialization.jsonObject(with: data) as? [String: Any], let f = d["f"] as? [Any] else { throw Fail.format }
        let pe = (d["pe"] as? NSNumber)?.boolValue ?? false
        let es: [Float]? = pe ? (floats(d["es"]) ?? [10, 12]) : nil
        let frames = f.enumerated().compactMap { frame("\(name)\($0.offset)", $0.element, es) }
        let mids = (d["m"] as? [Any]).map { m in m.enumerated().compactMap { frame("\(name)m\($0.offset)", $0.element, es) } }
        let ms = (d["ms"] as? NSNumber)?.intValue ?? 1
        let tx = floats(d["tx"])
        let loop = (d["loop"] as? NSNumber)?.boolValue ?? false
        let sheet = Sheet(name: name, frames: frames, mids: (mids?.isEmpty ?? true) ? nil : mids, ms: mids == nil ? 0 : ms, tx: tx, loop: loop)
        sheet.steadyCollar()
        return sheet
    }

    private static func floats(_ v: Any?) -> [Float]? {
        guard let a = v as? [NSNumber] else { return nil }
        return a.map { $0.floatValue }
    }

    private static func frame(_ id: String, _ v: Any, _ es: [Float]?) -> Shape? {
        guard let a = v as? [Any], a.count >= 4, let ps = a[3] as? [Any] else { return nil }
        let eye = floats(a[2])
        var polys: [Poly] = []
        polys.reserveCapacity(ps.count)
        for item in ps {
            guard let q = item as? [NSNumber], q.count >= 7 else { continue }
            let t = q[0].intValue, n = (q.count - 1) / 2
            var p = [Float](repeating: 0, count: n * 2)
            var x: Float = 0, y: Float = 0
            for i in 0..<n {
                if i == 0 { x = q[1].floatValue; y = q[2].floatValue } else { x += q[1 + 2 * i].floatValue; y += q[2 + 2 * i].floatValue }
                p[2 * i] = x; p[2 * i + 1] = y
            }
            let poly = Poly(t: t, p: p)
            if poly.keep { polys.append(poly) }
        }
        return Shape(id: id, polys: polys, eye: eye, pe: es)
    }
}

/// Tải bảng khung trong nền (giải mã JSON ngoài luồng chính) – mở app không khựng
@MainActor
final class SheetStore {
    static let shared = SheetStore()
    private(set) var sheets: [String: Sheet] = [:]
    private var loading: [String: Task<Sheet?, Never>] = [:]

    subscript(_ name: String) -> Sheet? { sheets[name] }

    @discardableResult
    func load(_ name: String) async -> Sheet? {
        if let s = sheets[name] { return s }
        if let t = loading[name] { return await t.value }
        let t = Task.detached(priority: .userInitiated) { () -> Sheet? in
            guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "seq"),
                  let data = try? Data(contentsOf: url) else { return nil }
            return try? Sheet.decode(name: name, data: data)
        }
        loading[name] = t
        let s = await t.value
        if let s { sheets[name] = s }
        loading[name] = nil
        return s
    }
}
