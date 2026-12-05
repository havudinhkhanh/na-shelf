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
        g.setFillColor(theme.bg.cgColor); g.fill(CGRect(origin: .zero, size: bounds.size))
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
        UIGraphicsPushContext(g)
        lamp.0.draw(in: lamp.1)
        for (i, S) in L.surf.enumerated() where i < shelves.count { shelves[i].draw(in: surfaceRect(S)) }
        UIGraphicsPopContext()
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
            CatPaths(sh, blink: 0).draw(in: g, theme: theme, px: s)
            g.restoreGState()
        }
        g.restoreGState()
    }
}
