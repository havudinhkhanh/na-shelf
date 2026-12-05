import UIKit

/// Xuất Live Photo từ chính cảnh đang chạy: na làm 1 động tác trong 3 giây, vẽ ở độ phân giải gốc của màn hình
extension NaSceneView {
    static let liveActions: [String: (clip: String, ph: Double)] = [
        "tail": ("sit", 30), "groom": ("gpaw", 26), "look": ("look", 18), "yawn": ("wake", 30), "loaf": ("loafH", 0), "sleep": ("sleep", 0),
    ]

    func exportLive(_ action: String, progress: @escaping (Double) -> Void) async throws {
        guard let A = Self.liveActions[action], let clip = Cat.clips[A.clip] else { return }
        brain.freeze(); hideBubble(); setActive(false)
        func resume() { setActive(true); brain.unfreeze() }
        do {
            await SheetStore.shared.load(clip.sh)
            cat.force(A.clip, ph: A.ph)
            let k = window?.screen.scale ?? 3
            let W = Int(bounds.width * k) & ~1, H = Int(bounds.height * k) & ~1
            let shelves = surfaceImages(), lamp = lampImageAndRect()
            let maker = try LivePhotoMaker(width: W, height: H, fps: 30)
            try await maker.make(frames: 90, progress: { progress($0 * 0.9) }) { g, i in
                if i > 0 { self.cat.update(1.0 / 30) }
                self.drawFrame(g, scale: k, shelves: shelves, lamp: lamp)
            }
            progress(0.95)
            try await maker.saveToPhotos()
            progress(1)
            resume()
            brain.afterLive()
        } catch {
            resume()
            throw error
        }
    }

    /// vẽ 1 khung của cả cảnh vào CGContext (y hướng xuống, đơn vị pt × scale)
    func drawFrame(_ g: CGContext, scale k: CGFloat, shelves: [UIImage], lamp: (UIImage, CGRect)) {
        let L = layout, s = CGFloat(L.s), (lx, ly) = L.lamp
        g.saveGState(); g.scaleBy(x: k, y: k)
        g.setFillColor(theme.bgCG); g.fill(CGRect(origin: .zero, size: bounds.size))
        let bx = CGFloat(lx) * s, by = (CGFloat(ly) + 6) * s
        let space = CGColorSpaceCreateDeviceRGB()
        if lampOn {
            let warm = UIColor(red: 1, green: 0.77, blue: 0.47, alpha: theme.dark ? 0.13 : 0.06)
            if let gr = CGGradient(colorsSpace: space, colors: [warm.cgColor, warm.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
                g.drawRadialGradient(gr, startCenter: CGPoint(x: bx, y: by), startRadius: 0, endCenter: CGPoint(x: bx, y: by), endRadius: 950 * s, options: [])
            }
            if theme.dark, let gr = CGGradient(colorsSpace: space, colors: [UIColor(red: 1, green: 0.8, blue: 0.55, alpha: 0.08).cgColor, UIColor(red: 1, green: 0.8, blue: 0.55, alpha: 0).cgColor] as CFArray, locations: [0, 1]) {
                g.saveGState()
                g.addLines(between: [CGPoint(x: bx - 90 * s, y: by), CGPoint(x: bx + 90 * s, y: by), CGPoint(x: bx + 620 * s, y: by + 1500 * s), CGPoint(x: bx - 620 * s, y: by + 1500 * s)])
                g.closePath(); g.clip()
                g.drawLinearGradient(gr, start: CGPoint(x: bx, y: by), end: CGPoint(x: bx, y: by + 1500 * s), options: [])
                g.restoreGState()
            }
        }
        // tường: đồng hồ (giờ thật) + dây đèn
        do {
            let art = Art(theme: theme, lw: 0.5 / s), (c, rad) = clockSpot
            g.saveGState(); g.scaleBy(x: s, y: s); g.setLineCap(.round)
            art.clockFace(g, c: c, rad: rad)
            let d = Calendar.current.dateComponents([.hour, .minute], from: Date()), mn = CGFloat(d.minute ?? 0), hr = CGFloat((d.hour ?? 0) % 12) + mn / 60
            for (a, len, w) in [(hr / 12 * 2 * .pi, CGFloat(50), CGFloat(3)), (mn / 60 * 2 * .pi, 74, 2)] {
                g.setStrokeColor(theme.ink(0.95)); g.setLineWidth(w / s); g.move(to: c); g.addLine(to: CGPoint(x: c.x + sin(a) * len, y: c.y - cos(a) * len)); g.strokePath()
            }
            art.lightWire(g, L)
            for (i, p) in Art.strands(L).flatMap(\.bulbs).enumerated() {
                let col = xmas ? UIColor(cgColor: Art.bulbColors[i % Art.bulbColors.count]) : UIColor(red: 1, green: 0.8, blue: 0.5, alpha: 1)
                if let gl = CGGradient(colorsSpace: space, colors: [col.withAlphaComponent(theme.dark ? 0.38 : 0.16).cgColor, col.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
                    g.drawRadialGradient(gl, startCenter: CGPoint(x: p.x, y: p.y + 18), startRadius: 0, endCenter: CGPoint(x: p.x, y: p.y + 18), endRadius: 60, options: [])
                }
                g.setFillColor(xmas ? col.cgColor : theme.warm); g.fillEllipse(in: CGRect(x: p.x - 9, y: p.y + 6, width: 18, height: 24))
            }
            g.restoreGState()
        }
        // cửa sổ (trời lúc chụp)
        if !windowBox.isHidden {
            g.saveGState(); g.translateBy(x: windowBox.frame.minX, y: windowBox.frame.minY); windowBox.render(in: g); g.restoreGState()
            g.saveGState(); g.translateBy(x: windowFrame.frame.minX, y: windowFrame.frame.minY); windowFrame.render(in: g); g.restoreGState()
        }
        UIGraphicsPushContext(g)
        lamp.0.draw(in: lamp.1)
        for (i, S) in L.surf.enumerated() where i < shelves.count { shelves[i].draw(in: surfaceRect(S)) }
        UIGraphicsPopContext()
        // đồ trên kệ (kể cả đồ đang nằm dưới sàn)
        do {
            let art = Art(theme: theme, lw: 0.5 / s)
            for p in props {
                let w = Double(p.size.width), h = Double(p.size.height), lift = h / 2 * abs(cos(p.rot)) + w / 2 * abs(sin(p.rot))
                g.saveGState(); g.scaleBy(x: s, y: s)
                g.translateBy(x: CGFloat(p.x), y: CGFloat(p.y - lift)); g.rotate(by: CGFloat(p.rot)); g.translateBy(x: 0, y: CGFloat(h / 2))
                g.setLineCap(.round); g.setLineJoin(.round)
                art.prop(g, p.kind)
                g.restoreGState()
            }
        }
        let bulb = UIBezierPath(arcCenter: CGPoint(x: bx, y: by - 1), radius: 22 * s, startAngle: 0, endAngle: .pi, clockwise: true).cgPath
        g.addPath(bulb); g.setFillColor(lampOn ? UIColor(red: 1, green: 0.84, blue: 0.59, alpha: 0.95).cgColor : theme.ink(0.2)); g.fillPath()
        if !lampOn { g.setFillColor(UIColor(white: 0, alpha: theme.dark ? 0.38 : 0.1).cgColor); g.fill(CGRect(origin: .zero, size: bounds.size)) }
        if let sh = cat.sh {
            let S = L.surf[cat.lv], bb = sh.bbox, rx = bb.width * 0.45 * s, cx = (CGFloat(cat.visX) + bb.midX * CGFloat(cat.face)) * s
            if let gr = CGGradient(colorsSpace: space, colors: [UIColor(white: 0, alpha: theme.dark ? 0.6 : 0.22).cgColor, UIColor(white: 0, alpha: 0).cgColor] as CFArray, locations: [0, 1]) {
                g.saveGState(); g.translateBy(x: cx, y: CGFloat(S.y) * s); g.scaleBy(x: 1, y: 0.12)
                g.drawRadialGradient(gr, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: rx, options: [])
                g.restoreGState()
            }
            let o = catOrigin
            g.saveGState()
            g.concatenate(CGAffineTransform(a: s * CGFloat(cat.face), b: 0, c: 0, d: s, tx: o.x, ty: o.y))
            CatPaths(sh, blink: 0, hat: xmas).draw(in: g, theme: theme, px: s)
            g.restoreGState()
        }
        g.restoreGState()
    }
}
