import CoreGraphics
import Foundation

// Tranh nền vẽ bằng CoreGraphics thuần (không cần UIKit → chạy được cả công cụ xem thử trên Mac).
// Phong cách: nét bút 1 màu trên nền trơn đen / trắng, điểm nhũ vàng giống vòng cổ của na.

private func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }

/// Màu nền + màu nét
struct Theme: Equatable {
    let dark: Bool
    var bgCG: CGColor { dark ? rgb(0.051, 0.051, 0.055) : rgb(0.984, 0.980, 0.969) }
    func ink(_ a: CGFloat) -> CGColor { dark ? rgb(0.925, 0.906, 0.863, a) : rgb(0.11, 0.11, 0.118, a) }
    /// tô "giấy": sáng hơn nền một chút (nền đen) / tối hơn một chút (nền trắng)
    func paper(_ a: CGFloat) -> CGColor { dark ? rgb(0.925, 0.906, 0.863, a) : rgb(0.11, 0.11, 0.118, a) }
    var catFill: CGColor { dark ? rgb(0.024, 0.027, 0.031) : rgb(0.039, 0.039, 0.043) }
    var iris: CGColor { dark ? rgb(0.949, 0.757, 0.306) : rgb(0.886, 0.675, 0.247) }
    var warm: CGColor { rgb(1, 0.80, 0.52, dark ? 0.95 : 0.85) }
    static let gold = rgb(0.784, 0.627, 0.392)
    static let goldSoft = rgb(0.784, 0.627, 0.392, 0.75)
    static let pink = rgb(0.91, 0.408, 0.498)
    static let pupil = rgb(0.043, 0.043, 0.047)
    static let white85 = rgb(1, 1, 1, 0.85)
    static let rim = rgb(1, 1, 1, 0.5)
}

/// số ngẫu nhiên có hạt giống → lần nào mở cũng y hệt
struct Seeded { var s: UInt32; mutating func next() -> CGFloat { s = s &* 1664525 &+ 1013904223; return CGFloat(s) / 4294967296 } }

/// Vẽ kệ, sách, đồ vật (đơn vị thế giới; lw = hệ số nét để nét luôn ~1,2 pt)
struct Art {
    let theme: Theme
    let lw: CGFloat

    // MARK: nét cơ bản

    private func stroke(_ g: CGContext, _ p: CGPath, _ a: CGFloat = 0.9, _ w: CGFloat = 2.4) { g.addPath(p); g.setStrokeColor(theme.ink(a)); g.setLineWidth(w * lw); g.strokePath() }
    private func fill(_ g: CGContext, _ p: CGPath, _ a: CGFloat) { g.addPath(p); g.setFillColor(theme.ink(a)); g.fillPath() }
    private func line(_ g: CGContext, _ pts: [CGPoint], _ a: CGFloat = 0.9, _ w: CGFloat = 2.4) { let p = CGMutablePath(); p.addLines(between: pts); stroke(g, p, a, w) }
    private func rectPath(_ r: CGRect, _ rad: CGFloat = 0) -> CGPath { rad > 0 ? CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) : CGPath(rect: r, transform: nil) }

    /// bóng mềm hắt lên tường (dải chuyển màu, không dùng blur để vẽ giống hệt mọi cỡ màn hình)
    private func wallShadow(_ g: CGContext, _ r: CGRect, _ a: CGFloat) {
        guard let gr = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [rgb(0, 0, 0, a), rgb(0, 0, 0, 0)] as CFArray, locations: [0, 1]) else { return }
        g.saveGState(); g.clip(to: r)
        g.drawLinearGradient(gr, start: CGPoint(x: r.midX, y: r.minY), end: CGPoint(x: r.midX, y: r.maxY), options: [])
        g.restoreGState()
    }

    // MARK: sách

    func book(_ g: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, r: inout Seeded, lean: CGFloat) {
        g.saveGState()
        g.translateBy(x: x + (lean > 0 ? 0 : w), y: y); g.rotate(by: lean); if lean < 0 { g.translateBy(x: -w, y: 0) }
        let tone = r.next(), dark = tone < 0.24, a: CGFloat = dark ? 0.84 : tone < 0.5 ? 0.34 : tone < 0.78 ? 0.14 : 0.05
        let body = rectPath(CGRect(x: 0, y: -h, width: w, height: h), 2)
        fill(g, body, a); stroke(g, body, 0.9, 2.2)
        let deco = dark ? theme.bgCG : theme.ink(0.7)
        g.setStrokeColor(deco); g.setFillColor(deco); g.setLineWidth(1.8 * lw)
        // gờ sáng dọc gáy
        g.setAlpha(0.35); g.move(to: CGPoint(x: w * 0.2, y: -h + 6)); g.addLine(to: CGPoint(x: w * 0.2, y: -6)); g.strokePath(); g.setAlpha(1)
        let k = r.next()
        if k < 0.3 {      // 2 băng trên / dưới
            for f in [0.1 + r.next() * 0.05, 0.84 + r.next() * 0.05] { g.move(to: CGPoint(x: 3, y: -h * f)); g.addLine(to: CGPoint(x: w - 3, y: -h * f)); g.move(to: CGPoint(x: 3, y: -h * f - 6)); g.addLine(to: CGPoint(x: w - 3, y: -h * f - 6)) }
            g.strokePath()
        } else if k < 0.52 {      // ô nhãn tên
            g.stroke(CGRect(x: w * 0.22, y: -h * 0.62, width: w * 0.56, height: h * 0.2))
            g.move(to: CGPoint(x: w * 0.34, y: -h * 0.55)); g.addLine(to: CGPoint(x: w * 0.66, y: -h * 0.55)); g.strokePath()
        } else if k < 0.68 {      // chấm
            for i in 0..<3 { g.fillEllipse(in: CGRect(x: w / 2 - 3.5, y: -h * (0.3 + CGFloat(i) * 0.12) - 3.5, width: 7, height: 7)) }
        } else if k < 0.82 {      // sọc chéo phần dưới
            g.saveGState(); g.clip(to: CGRect(x: 2, y: -h * 0.3, width: w - 4, height: h * 0.22))
            var t: CGFloat = -h * 0.3 - w; while t < -h * 0.08 { g.move(to: CGPoint(x: 0, y: t + w)); g.addLine(to: CGPoint(x: w, y: t)); t += 10 }
            g.strokePath(); g.restoreGState()
        } else {      // trơn + nhũ vàng
            g.setFillColor(Theme.gold); g.fill(CGRect(x: 2, y: -h * 0.14, width: w - 4, height: 7))
        }
        if r.next() < 0.18 { g.setFillColor(Theme.goldSoft); g.fill(CGRect(x: w * 0.3, y: -h * (0.4 + r.next() * 0.2), width: w * 0.4, height: 4)) }
        g.restoreGState()
    }

    @discardableResult
    func stack(_ g: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, n: Int, r: inout Seeded) -> CGFloat {
        var yy = y
        for _ in 0..<n {
            let bw = w * (0.8 + r.next() * 0.2), h = 24 + r.next() * 14, bx = x + (w - bw) * r.next(), dark = r.next() < 0.3
            let p = rectPath(CGRect(x: bx, y: yy - h, width: bw, height: h), 2)
            fill(g, p, dark ? 0.82 : 0.1); stroke(g, p, 0.9, 2.2)
            g.setStrokeColor(dark ? theme.bgCG : theme.ink(0.6)); g.setLineWidth(1.6 * lw)
            g.move(to: CGPoint(x: bx + 8, y: yy - h / 2)); g.addLine(to: CGPoint(x: bx + bw * 0.3, y: yy - h / 2)); g.strokePath()
            if !dark { g.setStrokeColor(theme.ink(0.3)); g.move(to: CGPoint(x: bx + bw - 6, y: yy - h + 5)); g.addLine(to: CGPoint(x: bx + bw - 6, y: yy - 5)); g.strokePath() }      // mép giấy
            yy -= h
        }
        return yy
    }

    /// chặn sách hình mèo ngồi (na bản gốm)
    func catBookend(_ g: CGContext, x: CGFloat, y: CGFloat, flip: Bool) {
        g.saveGState(); g.translateBy(x: x, y: y); if flip { g.scaleBy(x: -1, y: 1) }
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -34, y: 0)); p.addLine(to: CGPoint(x: 34, y: 0))
        p.addCurve(to: CGPoint(x: 16, y: -92), control1: CGPoint(x: 40, y: -40), control2: CGPoint(x: 30, y: -78))
        p.addLine(to: CGPoint(x: 22, y: -122)); p.addLine(to: CGPoint(x: 8, y: -108))
        p.addLine(to: CGPoint(x: -6, y: -110)); p.addLine(to: CGPoint(x: -16, y: -124)); p.addLine(to: CGPoint(x: -16, y: -94))
        p.addCurve(to: CGPoint(x: -34, y: 0), control1: CGPoint(x: -36, y: -72), control2: CGPoint(x: -40, y: -30))
        p.closeSubpath()
        fill(g, p, 0.85); stroke(g, p, 0.95, 2.2)
        g.setFillColor(Theme.gold); g.fillEllipse(in: CGRect(x: -2, y: -104, width: 7, height: 5))
        g.setFillColor(Theme.gold); g.fill(CGRect(x: -14, y: -84, width: 30, height: 4))      // vòng cổ
        g.restoreGState()
    }

    // MARK: cây, đồ vật

    func plant(_ g: CGContext, x: CGFloat, y: CGFloat, sc: CGFloat, r: inout Seeded) {
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: sc, y: sc)
        let olw = lw; let l2 = Art(theme: theme, lw: olw / sc)
        let pot = CGMutablePath(); pot.addLines(between: [CGPoint(x: -34, y: -70), CGPoint(x: 34, y: -70), CGPoint(x: 26, y: 0), CGPoint(x: -26, y: 0)]); pot.closeSubpath()
        l2.fill(g, pot, 0.08); l2.stroke(g, pot)
        l2.stroke(g, l2.rectPath(CGRect(x: -38, y: -82, width: 76, height: 12), 3))
        for k in 0..<7 {
            let a = -CGFloat.pi / 2 + CGFloat(k - 3) * 0.32 + (r.next() - 0.5) * 0.15, len = 90 + r.next() * 70
            let ex = cos(a) * len, ey = -82 + sin(a) * len
            let stem = CGMutablePath(); stem.move(to: CGPoint(x: 0, y: -82))
            stem.addQuadCurve(to: CGPoint(x: ex, y: ey), control: CGPoint(x: cos(a) * len * 0.5 + (a < -.pi / 2 ? -14 : 14), y: -82 + sin(a) * len * 0.5))
            l2.stroke(g, stem)
            g.saveGState(); g.translateBy(x: ex, y: ey); g.rotate(by: a)
            let leaf = CGMutablePath(); leaf.move(to: CGPoint(x: -18, y: 0)); leaf.addQuadCurve(to: CGPoint(x: 18, y: 0), control: CGPoint(x: 0, y: -15)); leaf.addQuadCurve(to: CGPoint(x: -18, y: 0), control: CGPoint(x: 0, y: 15))
            l2.fill(g, leaf, 0.2); l2.stroke(g, leaf)
            l2.line(g, [CGPoint(x: -14, y: 0), CGPoint(x: 14, y: 0)], 0.5, 1.4)
            g.restoreGState()
        }
        g.restoreGState()
    }

    func cup(_ g: CGContext, x: CGFloat, y: CGFloat) {
        let body = CGMutablePath(); body.addLines(between: [CGPoint(x: x - 22, y: y - 50), CGPoint(x: x - 18, y: y), CGPoint(x: x + 18, y: y), CGPoint(x: x + 22, y: y - 50)])
        fill(g, body, 0.08); stroke(g, body)
        let h = CGMutablePath(); h.addArc(center: CGPoint(x: x + 26, y: y - 28), radius: 11, startAngle: -1.4, endAngle: 1.4, clockwise: false); stroke(g, h)
        let st = CGMutablePath()
        st.move(to: CGPoint(x: x - 6, y: y - 62)); st.addCurve(to: CGPoint(x: x - 6, y: y - 98), control1: CGPoint(x: x - 14, y: y - 76), control2: CGPoint(x: x + 2, y: y - 84))
        st.move(to: CGPoint(x: x + 8, y: y - 60)); st.addCurve(to: CGPoint(x: x + 8, y: y - 96), control1: CGPoint(x: x, y: y - 74), control2: CGPoint(x: x + 16, y: y - 82))
        stroke(g, st, 0.4, 1.6)
    }

    /// cuộn len (đồ chơi của na)
    func yarn(_ g: CGContext, x: CGFloat, y: CGFloat, rad: CGFloat) {
        let c = CGPoint(x: x, y: y - rad), ball = CGPath(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: 2 * rad, height: 2 * rad), transform: nil)
        g.addPath(ball); g.setFillColor(Theme.goldSoft); g.fillPath(); stroke(g, ball, 0.9, 2.2)
        g.saveGState(); g.addPath(ball); g.clip()
        let w = CGMutablePath()
        for i in -2...2 { let o = CGFloat(i) * rad * 0.42; w.move(to: CGPoint(x: c.x - rad, y: c.y + o - rad * 0.3)); w.addQuadCurve(to: CGPoint(x: c.x + rad, y: c.y + o + rad * 0.2), control: CGPoint(x: c.x, y: c.y + o - rad * 0.7)) }
        stroke(g, w, 0.55, 1.4); g.restoreGState()
        let tail = CGMutablePath(); tail.move(to: CGPoint(x: c.x + rad * 0.8, y: c.y + rad * 0.5)); tail.addCurve(to: CGPoint(x: c.x + rad * 2.6, y: y), control1: CGPoint(x: c.x + rad * 1.6, y: c.y + rad * 0.3), control2: CGPoint(x: c.x + rad * 1.4, y: y - 4))
        stroke(g, tail, 0.7, 1.6)
    }

    func candle(_ g: CGContext, x: CGFloat, y: CGFloat, h: CGFloat) {
        let b = rectPath(CGRect(x: x - 13, y: y - h, width: 26, height: h), 4); fill(g, b, 0.08); stroke(g, b)
        line(g, [CGPoint(x: x, y: y - h), CGPoint(x: x, y: y - h - 10)], 0.9, 1.6)
        let f = CGMutablePath(); f.move(to: CGPoint(x: x, y: y - h - 40)); f.addQuadCurve(to: CGPoint(x: x, y: y - h - 10), control: CGPoint(x: x + 14, y: y - h - 18)); f.addQuadCurve(to: CGPoint(x: x, y: y - h - 40), control: CGPoint(x: x - 14, y: y - h - 18))
        g.addPath(f); g.setFillColor(theme.warm); g.fillPath()
    }

    func frame(_ g: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) {
        g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: -0.06)
        let o = rectPath(CGRect(x: 0, y: -h, width: w, height: h), 3); fill(g, o, 0.06); stroke(g, o)
        stroke(g, rectPath(CGRect(x: 10, y: -h + 10, width: w - 20, height: h - 20)), 0.6, 1.6)
        // tranh mèo ngồi nhỏ xíu
        let c = CGMutablePath(); let cx = w / 2, by = -16.0
        c.move(to: CGPoint(x: cx - 14, y: by)); c.addQuadCurve(to: CGPoint(x: cx - 6, y: by - 34), control: CGPoint(x: cx - 18, y: by - 22)); c.addLine(to: CGPoint(x: cx - 8, y: by - 46)); c.addLine(to: CGPoint(x: cx - 1, y: by - 40)); c.addLine(to: CGPoint(x: cx + 6, y: by - 46)); c.addLine(to: CGPoint(x: cx + 5, y: by - 33)); c.addQuadCurve(to: CGPoint(x: cx + 14, y: by), control: CGPoint(x: cx + 18, y: by - 20)); c.closeSubpath()
        fill(g, c, 0.85)
        g.restoreGState()
    }

    func hourglass(_ g: CGContext, x: CGFloat, y: CGFloat) {
        stroke(g, rectPath(CGRect(x: x - 26, y: y - 8, width: 52, height: 8), 2)); stroke(g, rectPath(CGRect(x: x - 26, y: y - 98, width: 52, height: 8), 2))
        let gl = CGMutablePath(); gl.move(to: CGPoint(x: x - 20, y: y - 90)); gl.addQuadCurve(to: CGPoint(x: x, y: y - 50), control: CGPoint(x: x - 20, y: y - 62)); gl.addQuadCurve(to: CGPoint(x: x - 20, y: y - 8), control: CGPoint(x: x - 20, y: y - 38))
        gl.move(to: CGPoint(x: x + 20, y: y - 90)); gl.addQuadCurve(to: CGPoint(x: x, y: y - 50), control: CGPoint(x: x + 20, y: y - 62)); gl.addQuadCurve(to: CGPoint(x: x + 20, y: y - 8), control: CGPoint(x: x + 20, y: y - 38))
        stroke(g, gl, 0.9, 2)
        let sand = CGMutablePath(); sand.move(to: CGPoint(x: x - 16, y: y - 8)); sand.addQuadCurve(to: CGPoint(x: x + 16, y: y - 8), control: CGPoint(x: x, y: y - 34)); sand.closeSubpath()
        g.addPath(sand); g.setFillColor(Theme.goldSoft); g.fillPath()
    }

    // MARK: kệ – 4 kiểu xoay vòng

    /// kiểu kệ theo tầng: 1 ván + dây thường xuân · 2 hộp ô · 3 vòm · 4 cành gỗ
    static func style(_ i: Int) -> Int { (i - 1) % 4 }

    func shelf(_ g: CGContext, _ S: Surface, r: inout Seeded) {
        switch Art.style(S.i) {
        case 1: cubbyShelf(g, S, r: &r)
        case 2: archShelf(g, S, r: &r)
        case 3: branchShelf(g, S, r: &r)
        default: plankShelf(g, S, r: &r)
        }
    }

    private func board(_ g: CGContext, _ S: Surface, brackets: Bool) {
        let x0 = CGFloat(S.x0), x1 = CGFloat(S.x1), y = CGFloat(S.y), th: CGFloat = 18, right = S.side == .right
        wallShadow(g, CGRect(x: x0 + 10, y: y + th, width: x1 - x0 - 20, height: 70), theme.dark ? 0.35 : 0.07)
        let b = rectPath(CGRect(x: x0, y: y, width: x1 - x0, height: th), 3)
        fill(g, b, 0.12); stroke(g, b, 0.95, 2.6)
        line(g, [CGPoint(x: x0 + 8, y: y + 6), CGPoint(x: x1 - 8, y: y + 6)], 0.25, 1.4)      // vân gỗ
        guard brackets else { return }
        for f in [0.22, 0.74] as [CGFloat] {
            let bx = x0 + (x1 - x0) * f, p = CGMutablePath()
            p.move(to: CGPoint(x: bx, y: y + th)); p.addLine(to: CGPoint(x: bx, y: y + th + 70))
            p.move(to: CGPoint(x: bx, y: y + th + 70)); p.addQuadCurve(to: CGPoint(x: bx + (right ? -44 : 44), y: y + th), control: CGPoint(x: bx + 2, y: y + th + 4))
            stroke(g, p, 0.9, 2.2)
        }
    }

    private func booksRow(_ g: CGContext, _ S: Surface, r: inout Seeded, from b0: CGFloat, to b1: CGFloat, hMin: CGFloat = 150, hRange: CGFloat = 95) {
        let y = CGFloat(S.y); var x = b0
        while x < b1 - 20 {
            let w = 22 + r.next() * 26, ww = min(w, b1 - x)
            if r.next() < 0.08 && b1 - x > 80 {      // thỉnh thoảng 1 chồng sách nằm giữa hàng
                stack(g, x: x, y: y, w: 70, n: 2 + Int(r.next() * 2), r: &r); x += 74; continue
            }
            book(g, x: x, y: y, w: ww, h: hMin + r.next() * hRange, r: &r, lean: 0)
            x += w + (r.next() < 0.12 ? 4 : 0.5)
        }
    }

    /// ván gỗ + giá đỡ, sách, chặn sách hình mèo, dây thường xuân rủ xuống
    private func plankShelf(_ g: CGContext, _ S: Surface, r: inout Seeded) {
        guard let bk = S.books else { return }
        let y = CGFloat(S.y), right = S.side == .right, b0 = CGFloat(bk.lowerBound), b1 = CGFloat(bk.upperBound)
        ivy(g, x: right ? b1 - 30 : b0 + 40, y: y + 18, r: &r, len: 260)
        board(g, S, brackets: true)
        booksRow(g, S, r: &r, from: b0, to: b1 - 40)
        catBookend(g, x: right ? b0 - 2 : b1 - 4, y: y, flip: right)
    }

    /// hộp ô treo dưới ván: chồng sách + cuộn len trong ô
    private func cubbyShelf(_ g: CGContext, _ S: Surface, r: inout Seeded) {
        guard let bk = S.books else { return }
        let y = CGFloat(S.y), right = S.side == .right, b0 = CGFloat(bk.lowerBound), b1 = CGFloat(bk.upperBound)
        let bx0 = right ? b0 - 70 : b0 - 20, bx1 = right ? b1 + 20 : b1 + 70, bh: CGFloat = 200, top = y + 18
        wallShadow(g, CGRect(x: bx0 + 8, y: top + bh, width: bx1 - bx0 - 16, height: 60), theme.dark ? 0.3 : 0.06)
        let box = rectPath(CGRect(x: bx0, y: top, width: bx1 - bx0, height: bh), 6)
        fill(g, box, 0.05); stroke(g, box, 0.95, 2.6)
        let mid = (bx0 + bx1) / 2
        line(g, [CGPoint(x: mid, y: top), CGPoint(x: mid, y: top + bh)], 0.9, 2.4)
        let leftCell = right ? (mid, bx1) : (bx0, mid), otherCell = right ? (bx0, mid) : (mid, bx1)
        stack(g, x: leftCell.0 + 16, y: top + bh - 4, w: leftCell.1 - leftCell.0 - 32, n: 4, r: &r)
        yarn(g, x: (otherCell.0 + otherCell.1) / 2 - 20, y: top + bh - 4, rad: 34)
        board(g, S, brackets: false)
        booksRow(g, S, r: &r, from: b0 + (right ? 60 : 0), to: b1 - (right ? 0 : 60), hMin: 130, hRange: 80)
        let k = right ? b0 + 6 : b1 - 50
        plant(g, x: k + 22, y: y, sc: 0.5, r: &r)
    }

    /// vòm cong ôm hàng sách + đồng hồ cát
    private func archShelf(_ g: CGContext, _ S: Surface, r: inout Seeded) {
        guard let bk = S.books else { return }
        let y = CGFloat(S.y), right = S.side == .right, b0 = CGFloat(bk.lowerBound), b1 = CGFloat(bk.upperBound)
        let ax0 = b0 - 12, ax1 = b1 + 12, rad = (ax1 - ax0) / 2, shoulder = y - 300
        let arch = CGMutablePath()
        arch.move(to: CGPoint(x: ax0, y: y)); arch.addLine(to: CGPoint(x: ax0, y: shoulder))
        arch.addArc(center: CGPoint(x: (ax0 + ax1) / 2, y: shoulder), radius: rad, startAngle: .pi, endAngle: 0, clockwise: false)
        arch.addLine(to: CGPoint(x: ax1, y: y))
        fill(g, arch, theme.dark ? 0.05 : 0.035); stroke(g, arch, 0.85, 2.4)
        let inner = CGMutablePath()
        inner.move(to: CGPoint(x: ax0 + 14, y: y)); inner.addLine(to: CGPoint(x: ax0 + 14, y: shoulder))
        inner.addArc(center: CGPoint(x: (ax0 + ax1) / 2, y: shoulder), radius: rad - 14, startAngle: .pi, endAngle: 0, clockwise: false)
        inner.addLine(to: CGPoint(x: ax1 - 14, y: y))
        stroke(g, inner, 0.35, 1.4)
        board(g, S, brackets: true)
        booksRow(g, S, r: &r, from: b0 + 6, to: b1 - 6, hMin: 160, hRange: 110)
        hourglass(g, x: right ? ax0 - 50 : ax1 + 50, y: y)
    }

    /// tấm gỗ cành tự nhiên: nến, khung ảnh na, xương rồng, chậu treo bên dưới
    private func branchShelf(_ g: CGContext, _ S: Surface, r: inout Seeded) {
        guard let bk = S.books else { return }
        let x0 = CGFloat(S.x0), x1 = CGFloat(S.x1), y = CGFloat(S.y), right = S.side == .right
        let b0 = CGFloat(bk.lowerBound), b1 = CGFloat(bk.upperBound)
        hangingPlant(g, x: right ? b1 - 60 : b0 + 60, top: y + 22, drop: 170, r: &r)
        wallShadow(g, CGRect(x: x0 + 10, y: y + 26, width: x1 - x0 - 20, height: 70), theme.dark ? 0.35 : 0.07)
        let slab = CGMutablePath()
        slab.move(to: CGPoint(x: x0, y: y)); slab.addLine(to: CGPoint(x: x1, y: y))
        var px = x1
        slab.addQuadCurve(to: CGPoint(x: x1 - 16, y: y + 24), control: CGPoint(x: x1 + 6, y: y + 18))
        px = x1 - 16
        while px > x0 + 30 { let nx = max(x0 + 16, px - 60 - r.next() * 50); slab.addQuadCurve(to: CGPoint(x: nx, y: y + 22 + r.next() * 8), control: CGPoint(x: (px + nx) / 2, y: y + 30 + r.next() * 10)); px = nx }
        slab.addQuadCurve(to: CGPoint(x: x0, y: y), control: CGPoint(x: x0 - 6, y: y + 18))
        slab.closeSubpath()
        fill(g, slab, 0.16); stroke(g, slab, 0.95, 2.6)
        var bx = x0 + 30
        let bark = CGMutablePath()
        while bx < x1 - 30 { let l = 30 + r.next() * 60; bark.move(to: CGPoint(x: bx, y: y + 9 + r.next() * 8)); bark.addLine(to: CGPoint(x: bx + l, y: y + 9 + r.next() * 8)); bx += l + 20 + r.next() * 40 }
        stroke(g, bark, 0.35, 1.4)
        // đồ trên tấm gỗ: 2 nến · khung ảnh · xương rồng
        let a = right ? b1 - 40 : b0 + 40, dir: CGFloat = right ? -1 : 1
        candle(g, x: a, y: y, h: 90); candle(g, x: a + dir * 34, y: y, h: 60)
        frame(g, x: a + dir * 70 - (right ? 96 : 0), y: y, w: 96, h: 120)
        cactus(g, x: a + dir * 210, y: y)
    }

    private func cactus(_ g: CGContext, x: CGFloat, y: CGFloat) {
        let pot = CGMutablePath(); pot.addLines(between: [CGPoint(x: x - 26, y: y - 46), CGPoint(x: x + 26, y: y - 46), CGPoint(x: x + 20, y: y), CGPoint(x: x - 20, y: y)]); pot.closeSubpath()
        fill(g, pot, 0.1); stroke(g, pot)
        let c = rectPath(CGRect(x: x - 14, y: y - 130, width: 28, height: 86), 14); fill(g, c, 0.22); stroke(g, c)
        let arm = CGMutablePath(); arm.move(to: CGPoint(x: x + 14, y: y - 80)); arm.addLine(to: CGPoint(x: x + 30, y: y - 80)); arm.addQuadCurve(to: CGPoint(x: x + 30, y: y - 112), control: CGPoint(x: x + 40, y: y - 96))
        stroke(g, arm)
        g.setFillColor(Theme.pink); g.fillEllipse(in: CGRect(x: x - 6, y: y - 140, width: 12, height: 12))
    }

    func ivy(_ g: CGContext, x: CGFloat, y: CGFloat, r: inout Seeded, len: CGFloat) {
        for k in 0..<3 {
            let ox = x + CGFloat(k - 1) * 26, L = len * (0.6 + r.next() * 0.5), sway = (r.next() - 0.5) * 60
            let v = CGMutablePath(); v.move(to: CGPoint(x: ox, y: y))
            v.addCurve(to: CGPoint(x: ox + sway, y: y + L), control1: CGPoint(x: ox - 30, y: y + L * 0.35), control2: CGPoint(x: ox + sway + 30, y: y + L * 0.65))
            stroke(g, v, 0.7, 1.6)
            var t: CGFloat = 0.12
            while t < 1 {
                let px = ox + (sway) * t + sin(t * 6) * 18, py = y + L * t, side: CGFloat = Int(t * 20) % 2 == 0 ? 1 : -1
                g.saveGState(); g.translateBy(x: px, y: py); g.rotate(by: side * 0.7)
                let leaf = CGMutablePath(); leaf.move(to: .zero); leaf.addQuadCurve(to: CGPoint(x: side * 24, y: 0), control: CGPoint(x: side * 12, y: -12)); leaf.addQuadCurve(to: .zero, control: CGPoint(x: side * 12, y: 12))
                fill(g, leaf, 0.3); stroke(g, leaf, 0.8, 1.4)
                g.restoreGState()
                t += 0.11 + r.next() * 0.05
            }
        }
    }

    func hangingPlant(_ g: CGContext, x: CGFloat, top: CGFloat, drop: CGFloat, r: inout Seeded) {
        let by = top + drop
        line(g, [CGPoint(x: x, y: top), CGPoint(x: x - 34, y: by - 6)], 0.6, 1.4); line(g, [CGPoint(x: x, y: top), CGPoint(x: x + 34, y: by - 6)], 0.6, 1.4)
        let bowl = CGMutablePath(); bowl.move(to: CGPoint(x: x - 44, y: by - 6)); bowl.addLine(to: CGPoint(x: x + 44, y: by - 6)); bowl.addQuadCurve(to: CGPoint(x: x - 44, y: by - 6), control: CGPoint(x: x, y: by + 50)); bowl.closeSubpath()
        fill(g, bowl, 0.1); stroke(g, bowl)
        ivy(g, x: x, y: by + 10, r: &r, len: 150)
    }

    // MARK: sàn

    func floor(_ g: CGContext, _ S: Surface, worldWidth WW: CGFloat, r: inout Seeded) {
        let y = CGFloat(S.y)
        line(g, [CGPoint(x: -200, y: y + 6), CGPoint(x: WW + 200, y: y + 6)], 0.95, 2.6)
        line(g, [CGPoint(x: -200, y: y + 20), CGPoint(x: WW + 200, y: y + 20)], 0.35, 1.6)
        // thảm tròn sọc, có tua hai đầu (nằm đè lên đường sàn)
        let cx = WW * 0.4, rw: CGFloat = 460, rh: CGFloat = 46
        for k in 0..<4 {
            let e = CGPath(ellipseIn: CGRect(x: cx - rw + CGFloat(k) * 46, y: y - rh + CGFloat(k) * 8 + 6, width: 2 * (rw - CGFloat(k) * 46), height: 2 * (rh - CGFloat(k) * 8)), transform: nil)
            if k == 0 { g.addPath(e); g.setFillColor(theme.bgCG); g.fillPath(); fill(g, e, 0.07) }
            stroke(g, e, k == 0 ? 0.85 : 0.35, k == 0 ? 2.2 : 1.4)
        }
        for s in [-1.0, 1.0] as [CGFloat] {
            let fx = cx + s * rw, f = CGMutablePath()
            for i in 0..<5 { let oy = y - 26 + CGFloat(i) * 12; f.move(to: CGPoint(x: fx - s * 4, y: oy)); f.addLine(to: CGPoint(x: fx + s * 22, y: oy + 3)) }
            stroke(g, f, 0.6, 1.4)
        }
        plant(g, x: WW - 140, y: y + 6, sc: 1.15, r: &r)
        stack(g, x: WW - 430, y: y + 6, w: 170, n: 4, r: &r)
        basket(g, x: 120, y: y + 6)
    }

    /// giỏ mây đựng len
    func basket(_ g: CGContext, x: CGFloat, y: CGFloat) {
        yarn(g, x: x - 22, y: y - 64, rad: 28); yarn(g, x: x + 26, y: y - 60, rad: 24)
        let b = CGMutablePath(); b.addLines(between: [CGPoint(x: x - 80, y: y - 80), CGPoint(x: x + 80, y: y - 80), CGPoint(x: x + 66, y: y), CGPoint(x: x - 66, y: y)]); b.closeSubpath()
        fill(g, b, 0.12); stroke(g, b)
        let w = CGMutablePath(); for i in 1..<4 { let yy = y - 80 + CGFloat(i) * 20; w.move(to: CGPoint(x: x - 80 + CGFloat(i) * 3.5, y: yy)); w.addLine(to: CGPoint(x: x + 80 - CGFloat(i) * 3.5, y: yy)) }
        stroke(g, w, 0.5, 1.4)
        stroke(g, rectPath(CGRect(x: x - 86, y: y - 90, width: 172, height: 12), 6), 0.9, 2.2)
    }

    // MARK: tường

    /// đèn thả: dây + chao (bóng đèn vẽ riêng để bật / tắt)
    func lamp(_ g: CGContext, x: CGFloat, y: CGFloat) {
        g.setLineCap(.round); g.setLineJoin(.round)
        line(g, [CGPoint(x: x, y: -40), CGPoint(x: x, y: y - 70)], 0.6, 1.6)
        let shade = CGMutablePath()
        shade.move(to: CGPoint(x: x - 110, y: y))
        shade.addCurve(to: CGPoint(x: x, y: y - 74), control1: CGPoint(x: x - 104, y: y - 70), control2: CGPoint(x: x - 40, y: y - 74))
        shade.addCurve(to: CGPoint(x: x + 110, y: y), control1: CGPoint(x: x + 40, y: y - 74), control2: CGPoint(x: x + 104, y: y - 70))
        shade.closeSubpath()
        fill(g, shade, theme.dark ? 0.12 : 0.85); stroke(g, shade, 0.95, 2.4)
        g.setFillColor(Theme.gold); g.fill(CGRect(x: x - 14, y: y - 78, width: 28, height: 8))
    }

    /// mặt đồng hồ treo tường (kim vẽ riêng, chạy giờ thật)
    func clockFace(_ g: CGContext, c: CGPoint, rad: CGFloat) {
        let o = CGPath(ellipseIn: CGRect(x: c.x - rad, y: c.y - rad, width: 2 * rad, height: 2 * rad), transform: nil)
        fill(g, o, theme.dark ? 0.06 : 0.03); stroke(g, o, 0.95, 2.6)
        stroke(g, CGPath(ellipseIn: CGRect(x: c.x - rad + 10, y: c.y - rad + 10, width: 2 * rad - 20, height: 2 * rad - 20), transform: nil), 0.3, 1.4)
        for i in 0..<12 {
            let a = CGFloat(i) * .pi / 6, r0 = rad - (i % 3 == 0 ? 30 : 22), r1 = rad - 14
            line(g, [CGPoint(x: c.x + sin(a) * r0, y: c.y - cos(a) * r0), CGPoint(x: c.x + sin(a) * r1, y: c.y - cos(a) * r1)], 0.85, i % 3 == 0 ? 2.6 : 1.6)
        }
        g.setFillColor(Theme.gold); g.fillEllipse(in: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14))
    }

    /// dây đèn trang trí (dây võng) – bóng đèn vẽ riêng để nhấp nháy
    static func lightString(_ L: Layout) -> (path: CGPath, bulbs: [CGPoint]) {
        let top = L.surf.last?.y ?? L.WH * 0.5
        let a = CGPoint(x: -30, y: top - 470), b = CGPoint(x: L.WW + 30, y: top - 430), sag: CGFloat = 150
        let ctrl = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 + sag * 2)
        let p = CGMutablePath(); p.move(to: a); p.addQuadCurve(to: b, control: ctrl)
        var bulbs: [CGPoint] = []
        let n = 13
        for i in 1..<n {
            let t = CGFloat(i) / CGFloat(n), u = 1 - t
            bulbs.append(CGPoint(x: u * u * a.x + 2 * u * t * ctrl.x + t * t * b.x, y: u * u * a.y + 2 * u * t * ctrl.y + t * t * b.y))
        }
        return (p, bulbs)
    }

    func lightWire(_ g: CGContext, _ L: Layout) {
        let s = Art.lightString(L)
        stroke(g, s.path, 0.55, 1.6)
        for p in s.bulbs { stroke(g, rectPath(CGRect(x: p.x - 5, y: p.y - 2, width: 10, height: 10), 2), 0.8, 1.6) }      // đui đèn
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
        if theme.dark { g.addPath(rim); g.setStrokeColor(Theme.rim); g.setLineWidth(1.6 / px); g.setLineJoin(.round); g.strokePath() }
        g.addPath(body); g.setFillColor(theme.catFill); g.fillPath()
        if let iris, let pupil, let glint {
            g.setAlpha(CGFloat(eyeAlpha))
            g.addPath(iris); g.setFillColor(theme.iris); g.fillPath()
            g.addPath(pupil); g.setFillColor(Theme.pupil); g.fillPath()
            g.addPath(glint); g.setFillColor(Theme.white85); g.fillPath()
            g.setAlpha(1)
        }
        if let collar { g.addPath(collar); g.setFillColor(Theme.gold); g.fillPath() }
        if let tongue { g.addPath(tongue); g.setFillColor(Theme.pink); g.fillPath() }
    }
}
