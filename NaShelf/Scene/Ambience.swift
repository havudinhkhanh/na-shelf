import UIKit

/// Không khí của phòng: cửa sổ nhìn ra trời thật (Open-Meteo), tuyết + nón Noel mùa Giáng sinh
extension NaSceneView {

    /// ô kính cửa sổ (đơn vị thế giới) – treo trên kệ trái cao nhất, tránh đèn thả
    var windowSpot: CGRect? {
        let L = layout
        guard let S = L.surf.filter({ $0.side == .left }).min(by: { $0.y < $1.y }) else { return nil }
        let w: CGFloat = 330, bottom = CGFloat(S.y) - 340, topLimit = CGFloat(L.lamp.y) + 150
        let h = min(400, bottom - topLimit)
        guard h >= 240 else { return nil }
        return CGRect(x: CGFloat(L.WW) * 0.31 - w / 2, y: bottom - h, width: w, height: h)
    }

    func buildAmbience() {
        let s = CGFloat(layout.s)
        // cửa sổ
        if let r = windowSpot {
            windowBox.isHidden = false; windowFrame.isHidden = false
            windowBox.frame = CGRect(x: r.minX * s, y: r.minY * s, width: r.width * s, height: r.height * s)
            let pad: CGFloat = 170, box = r.insetBy(dx: -pad, dy: -pad)
            let fmt = UIGraphicsImageRendererFormat(); fmt.scale = window?.screen.scale ?? 3; fmt.opaque = false
            let art = Art(theme: theme, lw: 0.5 / s)
            windowFrame.contents = UIGraphicsImageRenderer(size: CGSize(width: box.width * s, height: box.height * s), format: fmt).image { ctx in
                let g = ctx.cgContext; g.scaleBy(x: s, y: s); g.translateBy(x: -box.minX, y: -box.minY); g.setLineCap(.round); g.setLineJoin(.round)
                art.windowFrame(g, r)
            }.cgImage
            windowFrame.frame = CGRect(x: box.minX * s, y: box.minY * s, width: box.width * s, height: box.height * s)
            paintSky(animated: false)
        } else {
            windowBox.isHidden = true; windowFrame.isHidden = true
        }
        // tuyết trong phòng (mùa Giáng sinh)
        roomSnow.frame = bounds
        roomSnow.emitterShape = .line
        roomSnow.emitterPosition = CGPoint(x: bounds.midX, y: -10)
        roomSnow.emitterSize = CGSize(width: bounds.width * 1.2, height: 1)
        roomSnow.emitterCells = xmas ? [snowCell(rate: 5, speed: 26, scale: 0.16, alpha: theme.dark ? 0.75 : 0.9, dark: !theme.dark)] : nil
        roomSnow.birthRate = xmas && !UIAccessibility.isReduceMotionEnabled ? 1 : 0
        hatRed.isHidden = !xmas; hatWhite.isHidden = !xmas
    }

    /// cài đặt vừa đổi: dựng lại cảnh (cây thông, đèn màu, nón) + làm mới thời tiết
    func settingsChanged() {
        if NaSettings.shared.xmasOn != xmas { rebuildArt() }
        if NaSettings.shared.weather { WeatherService.shared.refresh(force: true) } else { applyWeather(.byClock) }
    }

    /// vào lại app / mỗi 30 phút
    func refreshWeather() {
        if NaSettings.shared.weather { WeatherService.shared.refresh() } else { applyWeather(.byClock) }
    }

    func applyWeather(_ w: Wx) {
        let changed = w != wx
        wx = w
        brain.mood = NaSettings.shared.weather ? w.mood : nil
        guard changed else { return }
        paintSky(animated: true)
        if NaSettings.shared.weather, let m = w.mood, m == "rain" || m == "storm" || m == "hot" || m == "cold" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.brain.say(m, 3.4) }
        }
    }

    // MARK: bầu trời

    private func paintSky(animated: Bool) {
        guard !windowBox.isHidden else { return }
        let b = windowBox.bounds, w = NaSettings.shared.weather ? wx : .byClock, day = w.isDay
        CATransaction.begin(); CATransaction.setDisableActions(!animated); CATransaction.setAnimationDuration(1.2)
        sky.frame = b
        let (top, bot): (UIColor, UIColor) = {
            func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
            switch (w.kind, day) {
            case (.clear, true): return (c(0.40, 0.64, 0.92), c(0.80, 0.89, 0.98))
            case (.partly, true): return (c(0.50, 0.68, 0.90), c(0.84, 0.89, 0.95))
            case (.cloudy, true), (.fog, true): return (c(0.60, 0.64, 0.70), c(0.80, 0.82, 0.85))
            case (.rain, true): return (c(0.40, 0.45, 0.53), c(0.62, 0.66, 0.72))
            case (.storm, _): return (c(0.16, 0.17, 0.25), c(0.34, 0.36, 0.45))
            case (.snow, true): return (c(0.74, 0.79, 0.86), c(0.93, 0.95, 0.97))
            case (.clear, false), (.partly, false): return (c(0.03, 0.05, 0.15), c(0.12, 0.17, 0.33))
            default: return (c(0.07, 0.08, 0.12), c(0.17, 0.19, 0.25))
            }
        }()
        sky.colors = [top.cgColor, bot.cgColor]
        sky.opacity = theme.dark ? 0.82 : 1
        // mặt trời / trăng
        let showOrb = w.kind == .clear || w.kind == .partly
        let rr = b.width * 0.13, oc = CGPoint(x: b.width * 0.72, y: b.height * 0.24)
        if day {
            sunMoon.path = CGPath(ellipseIn: CGRect(x: oc.x - rr, y: oc.y - rr, width: 2 * rr, height: 2 * rr), transform: nil)
            sunMoon.fillColor = UIColor(red: 1, green: 0.86, blue: 0.5, alpha: 1).cgColor
            sunMoon.fillRule = .nonZero
        } else {
            let p = CGMutablePath()
            p.addEllipse(in: CGRect(x: oc.x - rr, y: oc.y - rr, width: 2 * rr, height: 2 * rr))
            p.addEllipse(in: CGRect(x: oc.x - rr * 0.45, y: oc.y - rr * 1.25, width: 2 * rr, height: 2 * rr))
            sunMoon.path = p; sunMoon.fillRule = .evenOdd
            sunMoon.fillColor = UIColor(red: 0.98, green: 0.95, blue: 0.84, alpha: 1).cgColor
        }
        sunMoon.frame = b; sunMoon.opacity = showOrb ? 1 : 0
        // sao
        var rng = Seeded(s: 77)
        let sp = CGMutablePath()
        for _ in 0..<14 { let x = rng.next() * b.width, y = rng.next() * b.height * 0.7, d = 0.6 + rng.next() * 0.9; sp.addEllipse(in: CGRect(x: x, y: y, width: d, height: d)) }
        stars.path = sp; stars.fillColor = UIColor(white: 1, alpha: 0.85).cgColor; stars.frame = b
        stars.opacity = !day && (w.kind == .clear || w.kind == .partly) ? 1 : 0
        // mây trôi
        let nCloud: Int = { switch w.kind { case .clear: return 0; case .partly: return 2; case .snow, .fog: return 3; default: return 4 } }()
        let cloudCol: UIColor = {
            switch w.kind {
            case .rain: return UIColor(white: day ? 0.55 : 0.3, alpha: 0.95)
            case .storm: return UIColor(white: 0.22, alpha: 0.95)
            default: return UIColor(white: day ? 1 : 0.45, alpha: day ? 0.92 : 0.6)
            }
        }()
        clouds.frame = b
        if clouds.sublayers?.count != nCloud || animated {
            clouds.sublayers?.forEach { $0.removeFromSuperlayer() }
            for i in 0..<nCloud {
                let cw = b.width * (0.5 + 0.12 * CGFloat(i % 3)), ch = cw * 0.42
                let l = CAShapeLayer()
                let p = CGMutablePath()
                p.addEllipse(in: CGRect(x: 0, y: ch * 0.35, width: cw * 0.55, height: ch * 0.65))
                p.addEllipse(in: CGRect(x: cw * 0.22, y: 0, width: cw * 0.5, height: ch * 0.85))
                p.addEllipse(in: CGRect(x: cw * 0.45, y: ch * 0.3, width: cw * 0.55, height: ch * 0.7))
                l.path = p; l.fillColor = cloudCol.cgColor
                l.bounds = CGRect(x: 0, y: 0, width: cw, height: ch)
                let y = b.height * (0.12 + 0.17 * CGFloat(i))
                l.position = CGPoint(x: -cw, y: y)
                clouds.addSublayer(l)
                guard !UIAccessibility.isReduceMotionEnabled else { l.position.x = b.width * (0.2 + 0.3 * CGFloat(i)); continue }
                let a = CABasicAnimation(keyPath: "position.x")
                a.fromValue = -cw / 2; a.toValue = b.width + cw / 2
                a.duration = 46 + Double(i) * 13; a.repeatCount = .infinity
                a.timeOffset = a.duration * Double((i * 37) % 10) / 10
                l.add(a, forKey: "drift")
            }
        } else {
            clouds.sublayers?.forEach { ($0 as? CAShapeLayer)?.fillColor = cloudCol.cgColor }
        }
        // mưa / tuyết / sương / chớp
        let reduce = UIAccessibility.isReduceMotionEnabled
        rain.frame = b; rain.emitterShape = .line; rain.emitterPosition = CGPoint(x: b.midX, y: -4); rain.emitterSize = CGSize(width: b.width * 1.3, height: 1)
        let raining = w.kind == .rain || w.kind == .storm
        rain.emitterCells = raining ? [rainCell(heavy: w.kind == .storm)] : nil
        rain.birthRate = raining && !reduce ? 1 : 0
        winSnow.frame = b; winSnow.emitterShape = .line; winSnow.emitterPosition = CGPoint(x: b.midX, y: -4); winSnow.emitterSize = CGSize(width: b.width * 1.2, height: 1)
        let snowing = w.kind == .snow || (xmas && !raining)
        winSnow.emitterCells = snowing ? [snowCell(rate: 14, speed: 12, scale: 0.07, alpha: 0.95, dark: false)] : nil
        winSnow.birthRate = snowing && !reduce ? 1 : 0
        fog.frame = b
        fog.colors = [UIColor(white: 0.92, alpha: 0.15).cgColor, UIColor(white: 0.92, alpha: 0.75).cgColor]
        fog.opacity = w.kind == .fog ? 1 : 0
        flash.frame = b; flash.backgroundColor = UIColor.white.cgColor; flash.opacity = 0
        flash.removeAllAnimations()
        if w.kind == .storm && !reduce {
            let k = CAKeyframeAnimation(keyPath: "opacity")
            k.values = [0, 0, 0.85, 0.1, 0.7, 0, 0]; k.keyTimes = [0, 0.80, 0.81, 0.83, 0.85, 0.88, 1]
            k.duration = 9; k.repeatCount = .infinity
            flash.add(k, forKey: "lightning")
        }
        CATransaction.commit()
    }

    // MARK: hạt

    private static let flake: CGImage = {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 40))
        return r.image { ctx in
            let g = ctx.cgContext
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0.85).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.45, 1])!
            g.drawRadialGradient(grad, startCenter: CGPoint(x: 20, y: 20), startRadius: 0, endCenter: CGPoint(x: 20, y: 20), endRadius: 20, options: [])
        }.cgImage!
    }()

    private static let drop: CGImage = {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 40))
        return r.image { ctx in
            let g = ctx.cgContext
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.cgColor] as CFArray, locations: [0, 1])!
            g.clip(to: CGRect(x: 1, y: 0, width: 2, height: 40))
            g.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: 40), options: [])
        }.cgImage!
    }()

    private func snowCell(rate: Float, speed: CGFloat, scale: CGFloat, alpha: Float, dark: Bool) -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = Self.flake
        c.birthRate = rate; c.lifetime = Float(bounds.height / max(1, speed)) * 1.3
        c.velocity = speed; c.velocityRange = speed * 0.4
        c.emissionLongitude = .pi / 2; c.emissionRange = 0.35
        c.xAcceleration = 2; c.yAcceleration = speed * 0.06
        c.scale = scale; c.scaleRange = scale * 0.6
        c.spin = 0.3; c.spinRange = 1
        c.alphaRange = 0.3
        c.color = dark ? UIColor(white: 0.55, alpha: CGFloat(alpha)).cgColor : UIColor(white: 1, alpha: CGFloat(alpha)).cgColor
        return c
    }

    private func rainCell(heavy: Bool) -> CAEmitterCell {
        let c = CAEmitterCell()
        c.contents = Self.drop
        c.birthRate = heavy ? 90 : 50; c.lifetime = 1.2
        c.velocity = heavy ? 190 : 150; c.velocityRange = 30
        c.emissionLongitude = .pi / 2 + 0.12
        c.scale = 0.28; c.scaleRange = 0.1
        c.color = UIColor(white: 1, alpha: 0.5).cgColor
        return c
    }
}
