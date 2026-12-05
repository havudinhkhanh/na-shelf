import UIKit

/// Màu nền + màu nét (1 màu, kiểu vẽ bút)
struct Theme: Equatable {
    let dark: Bool
    var bg: UIColor { dark ? UIColor(red: 0.051, green: 0.051, blue: 0.055, alpha: 1) : UIColor(red: 0.984, green: 0.980, blue: 0.969, alpha: 1) }
    func ink(_ a: CGFloat) -> CGColor {
        dark ? UIColor(red: 0.925, green: 0.906, blue: 0.863, alpha: a).cgColor : UIColor(red: 0.11, green: 0.11, blue: 0.118, alpha: a).cgColor
    }
    var catFill: CGColor { dark ? UIColor(red: 0.024, green: 0.027, blue: 0.031, alpha: 1).cgColor : UIColor(red: 0.039, green: 0.039, blue: 0.043, alpha: 1).cgColor }
    var iris: CGColor { dark ? UIColor(red: 0.949, green: 0.757, blue: 0.306, alpha: 1).cgColor : UIColor(red: 0.886, green: 0.675, blue: 0.247, alpha: 1).cgColor }
    static let gold = UIColor(red: 0.784, green: 0.627, blue: 0.392, alpha: 1).cgColor
    static let pink = UIColor(red: 0.91, green: 0.408, blue: 0.498, alpha: 1).cgColor
}

/// số ngẫu nhiên có hạt giống → kệ sách lần nào mở cũng y hệt
struct Seeded { var s: UInt32; mutating func next() -> CGFloat { s = s &* 1664525 &+ 1013904223; return CGFloat(s) / 4294967296 } }

/// Vẽ kệ, sách, đồ vật bằng CoreGraphics (đơn vị thế giới; lw = hệ số nét để nét luôn ~1,2 pt)
struct Art {
    let theme: Theme
    let lw: CGFloat

    private func rect(_ g: CGContext, _ r: CGRect, fill: CGFloat?, stroke: CGFloat = 0.9, width: CGFloat = 2.4) {
        if let fill { g.setFillColor(theme.ink(fill)); g.fill(r) }
        g.setStrokeColor(theme.ink(stroke)); g.setLineWidth(width * lw); g.stroke(r)
    }

    func book(_ g: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, r: inout Seeded, lean: CGFloat) {
        g.saveGState()
        g.translateBy(x: x + (lean > 0 ? 0 : w), y: y); g.rotate(by: lean); if lean < 0 { g.translateBy(x: -w, y: 0) }
        let tone = r.next(), darkBook = tone < 0.22
        rect(g, CGRect(x: 0, y: -h, width: w, height: h), fill: darkBook ? 0.82 : tone < 0.55 ? 0.16 : 0.06)
        g.setStrokeColor(darkBook ? theme.bg.cgColor : theme.ink(0.75)); g.setLineWidth(2 * lw)
        let b1 = h * (0.1 + r.next() * 0.06), b2 = h * (0.82 + r.next() * 0.06)
        g.move(to: CGPoint(x: 3, y: -b1)); g.addLine(to: CGPoint(x: w - 3, y: -b1))
        g.move(to: CGPoint(x: 3, y: -b2)); g.addLine(to: CGPoint(x: w - 3, y: -b2))
        if r.next() < 0.5 { g.move(to: CGPoint(x: 3, y: -b1 - 7)); g.addLine(to: CGPoint(x: w - 3, y: -b1 - 7)) }
        g.strokePath()
        if r.next() < 0.6 {
            g.setLineWidth(1.6 * lw)
            let ty = -h * (0.42 + r.next() * 0.12)
            g.move(to: CGPoint(x: w * 0.3, y: ty)); g.addLine(to: CGPoint(x: w * 0.7, y: ty))
            g.move(to: CGPoint(x: w * 0.35, y: ty + 10)); g.addLine(to: CGPoint(x: w * 0.65, y: ty + 10))
            g.strokePath()
        }
        g.restoreGState()
    }

    @discardableResult
    func stack(_ g: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, n: Int, r: inout Seeded) -> CGFloat {
        var yy = y
        for _ in 0..<n {
            let bw = w * (0.82 + r.next() * 0.18), h = 26 + r.next() * 14, bx = x + (w - bw) * r.next()
            rect(g, CGRect(x: bx, y: yy - h, width: bw, height: h), fill: r.next() < 0.3 ? 0.8 : 0.1)
            g.setLineWidth(1.6 * lw); g.move(to: CGPoint(x: bx + 8, y: yy - h / 2)); g.addLine(to: CGPoint(x: bx + bw * 0.28, y: yy - h / 2)); g.strokePath()
            yy -= h
        }
        return yy
    }

    func plant(_ g: CGContext, x: CGFloat, y: CGFloat, sc: CGFloat, r: inout Seeded) {
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: sc, y: sc)
        g.setLineCap(.round); g.setLineJoin(.round)
        g.setStrokeColor(theme.ink(0.9)); g.setLineWidth(2.4 * lw / sc)
        let pot = CGMutablePath(); pot.addLines(between: [CGPoint(x: -34, y: -70), CGPoint(x: 34, y: -70), CGPoint(x: 26, y: 0), CGPoint(x: -26, y: 0)]); pot.closeSubpath()
        g.addPath(pot); g.setFillColor(theme.ink(0.08)); g.fillPath(); g.addPath(pot); g.strokePath()
        g.stroke(CGRect(x: -38, y: -82, width: 76, height: 12))
        for k in 0..<7 {
            let a = -CGFloat.pi / 2 + CGFloat(k - 3) * 0.32 + (r.next() - 0.5) * 0.15, len = 90 + r.next() * 70
            let cx = cos(a) * len * 0.5, cy = -82 + sin(a) * len * 0.5, ex = cos(a) * len, ey = -82 + sin(a) * len
            g.move(to: CGPoint(x: 0, y: -82)); g.addQuadCurve(to: CGPoint(x: ex, y: ey), control: CGPoint(x: cx + (a < -.pi / 2 ? -14 : 14), y: cy)); g.strokePath()
            g.saveGState(); g.translateBy(x: ex, y: ey); g.rotate(by: a)
            let leaf = CGPath(ellipseIn: CGRect(x: -16, y: -7, width: 32, height: 14), transform: nil)
            g.addPath(leaf); g.setFillColor(theme.ink(0.18)); g.fillPath(); g.addPath(leaf); g.strokePath()
            g.restoreGState()
        }
        g.restoreGState()
    }

    func cup(_ g: CGContext, x: CGFloat, y: CGFloat) {
        g.setStrokeColor(theme.ink(0.9)); g.setLineWidth(2.4 * lw)
        g.addLines(between: [CGPoint(x: x - 22, y: y - 50), CGPoint(x: x - 18, y: y), CGPoint(x: x + 18, y: y), CGPoint(x: x + 22, y: y - 50)]); g.strokePath()
        g.addArc(center: CGPoint(x: x + 26, y: y - 28), radius: 11, startAngle: -1.4, endAngle: 1.4, clockwise: false); g.strokePath()
        g.setStrokeColor(theme.ink(0.45)); g.setLineWidth(1.6 * lw)
        g.move(to: CGPoint(x: x - 6, y: y - 62)); g.addCurve(to: CGPoint(x: x - 6, y: y - 98), control1: CGPoint(x: x - 14, y: y - 76), control2: CGPoint(x: x + 2, y: y - 84))
        g.move(to: CGPoint(x: x + 8, y: y - 60)); g.addCurve(to: CGPoint(x: x + 8, y: y - 96), control1: CGPoint(x: x, y: y - 74), control2: CGPoint(x: x + 16, y: y - 82))
        g.strokePath()
    }

    func shelf(_ g: CGContext, _ S: Surface, r: inout Seeded) {
        let th: CGFloat = 18, x0 = CGFloat(S.x0), x1 = CGFloat(S.x1), y = CGFloat(S.y), right = S.side == .right
        rect(g, CGRect(x: x0, y: y, width: x1 - x0, height: th), fill: 0.1, stroke: 0.95, width: 2.6)
        g.setLineWidth(2.2 * lw)
        for f in [0.22, 0.74] as [CGFloat] {
            let bx = x0 + (x1 - x0) * f
            g.move(to: CGPoint(x: bx, y: y + th)); g.addLine(to: CGPoint(x: bx, y: y + th + 70))
            g.move(to: CGPoint(x: bx, y: y + th + 70)); g.addQuadCurve(to: CGPoint(x: bx + (right ? -44 : 44), y: y + th), control: CGPoint(x: bx + 2, y: y + th + 4))
            g.strokePath()
        }
        guard let bk = S.books else { return }
        let b0 = CGFloat(bk.lowerBound), b1 = CGFloat(bk.upperBound)
        var x = b0
        var items: [(CGFloat, CGFloat)] = []
        while x < b1 - 20 { let w = 24 + r.next() * 24; items.append((x, min(w, b1 - x))); x += w + (r.next() < 0.12 ? 4 : 0.5) }
        for (bx, w) in items { book(g, x: bx, y: y, w: w, h: 150 + r.next() * 95, r: &r, lean: 0) }
        let k = r.next(), inner = right ? b0 - 4 : b1 + 4
        if k < 0.4 { book(g, x: right ? inner - 64 : inner + 30, y: y, w: 30, h: 190, r: &r, lean: right ? 0.18 : -0.18) }
        else if k < 0.75 {
            let top = stack(g, x: right ? inner - 110 : inner + 6, y: y, w: 104, n: 3, r: &r)
            if r.next() < 0.5 { cup(g, x: right ? inner - 58 : inner + 58, y: top) }
        } else { plant(g, x: right ? inner - 50 : inner + 50, y: y, sc: 0.62, r: &r) }
    }

    func floor(_ g: CGContext, _ S: Surface, worldWidth WW: CGFloat, r: inout Seeded) {
        let y = CGFloat(S.y)
        g.setStrokeColor(theme.ink(0.95)); g.setLineWidth(2.6 * lw)
        g.move(to: CGPoint(x: -200, y: y)); g.addLine(to: CGPoint(x: WW + 200, y: y)); g.strokePath()
        g.setStrokeColor(theme.ink(0.35)); g.setLineWidth(1.6 * lw)
        g.move(to: CGPoint(x: -200, y: y + 14)); g.addLine(to: CGPoint(x: WW + 200, y: y + 14)); g.strokePath()
        plant(g, x: WW - 140, y: y, sc: 1, r: &r)
        stack(g, x: WW - 420, y: y, w: 170, n: 4, r: &r)
    }

    /// đèn thả: dây + chao (bóng đèn vẽ riêng để bật / tắt)
    func lamp(_ g: CGContext, x: CGFloat, y: CGFloat) {
        g.setLineCap(.round); g.setLineJoin(.round)
        g.setStrokeColor(theme.ink(0.6)); g.setLineWidth(1.6 * lw)
        g.move(to: CGPoint(x: x, y: -40)); g.addLine(to: CGPoint(x: x, y: y - 70)); g.strokePath()
        let shade = CGMutablePath()
        shade.move(to: CGPoint(x: x - 110, y: y))
        shade.addCurve(to: CGPoint(x: x, y: y - 74), control1: CGPoint(x: x - 104, y: y - 70), control2: CGPoint(x: x - 40, y: y - 74))
        shade.addCurve(to: CGPoint(x: x + 110, y: y), control1: CGPoint(x: x + 40, y: y - 74), control2: CGPoint(x: x + 104, y: y - 70))
        shade.closeSubpath()
        g.addPath(shade); g.setFillColor(theme.ink(theme.dark ? 0.12 : 0.85)); g.fillPath()
        g.addPath(shade); g.setStrokeColor(theme.ink(0.95)); g.setLineWidth(2.4 * lw); g.strokePath()
    }
}

/// đường vẽ của na cho 1 dáng (dùng chung cho lớp Core Animation và khi xuất Live Photo)
struct CatPaths {
    let body: CGPath, rim: CGPath, collar: CGPath?, tongue: CGPath?, iris: CGPath?, pupil: CGPath?, glint: CGPath?, eyeAlpha: Float

    init(_ sh: Shape, blink: CGFloat) {
        body = sh.path([0, 1])
        rim = sh.pe != nil ? sh.path([0]) : body
        collar = sh.has(2) ? sh.path([2]) : nil
        tongue = sh.has(3) ? sh.path([3]) : nil
        eyeAlpha = sh.eyeK
        guard let e = sh.eye, let pe = sh.pe, sh.eyeK > 0.01, pe.count >= 2 else { iris = nil; pupil = nil; glint = nil; return }
        let rx = CGFloat(max(3.6, pe[0] * 0.5)), ry = CGFloat(max(3.4, pe[1] * 0.46))
        var eyes: [(CGFloat, CGFloat, CGFloat)] = [(CGFloat(e[0]), CGFloat(e[1]), 1)]
        if e.count > 3, (e.count > 4 ? e[4] : 1) > 0.4 { eyes.append((CGFloat(e[2]), CGFloat(e[3]), 0.78)) }
        let i = CGMutablePath(), p = CGMutablePath(), gl = CGMutablePath()
        let open = max(0.02, 1 - blink)      // chớp mắt: mí khép từ trên xuống
        for (x, y, sx) in eyes {
            let h = 2 * ry * open, top = y + ry - h
            i.addEllipse(in: CGRect(x: x - rx * sx, y: top, width: 2 * rx * sx, height: h))
            let ph = min(h, 2 * ry * 0.86)
            p.addEllipse(in: CGRect(x: x + rx * 0.12 * sx - rx * 0.3 * sx, y: top + (h - ph) / 2, width: 2 * rx * 0.3 * sx, height: ph))
            if open > 0.6 { let gr = max(0.9, rx * 0.2); gl.addEllipse(in: CGRect(x: x - rx * 0.28 * sx - gr, y: y - ry * 0.38 - gr, width: 2 * gr, height: 2 * gr)) }
        }
        iris = i; pupil = p; glint = gl
    }

    func draw(in g: CGContext, theme: Theme, px: CGFloat) {
        if theme.dark { g.addPath(rim); g.setStrokeColor(UIColor(white: 1, alpha: 0.5).cgColor); g.setLineWidth(1.6 / px); g.setLineJoin(.round); g.strokePath() }
        g.addPath(body); g.setFillColor(theme.catFill); g.fillPath()
        if let iris, let pupil, let glint {
            g.setAlpha(CGFloat(eyeAlpha))
            g.addPath(iris); g.setFillColor(theme.iris); g.fillPath()
            g.addPath(pupil); g.setFillColor(UIColor(red: 0.043, green: 0.043, blue: 0.047, alpha: 1).cgColor); g.fillPath()
            g.addPath(glint); g.setFillColor(UIColor(white: 1, alpha: 0.85).cgColor); g.fillPath()
            g.setAlpha(1)
        }
        if let collar { g.addPath(collar); g.setFillColor(Theme.gold); g.fillPath() }
        if let tongue { g.addPath(tongue); g.setFillColor(Theme.pink); g.fillPath() }
    }
}
