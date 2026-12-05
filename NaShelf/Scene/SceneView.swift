import UIKit
import QuartzCore

/// Cảnh kệ sách vẽ thẳng bằng Core Animation, 120 hình/giây trên màn ProMotion.
/// Lớp sau (đèn) và lớp trước (kệ + na) trôi lệch nhau khi nghiêng máy (UIMotionEffect, như hình nền iOS).
@MainActor
final class NaSceneView: UIView, CatStage {
    let cat = Cat()
    private(set) var layout = Layout()
    private(set) lazy var brain = Brain(stage: self)
    private(set) var theme = Theme(dark: true)
    private(set) var lampOn = true

    /// chạm chỗ trống → hiện nút · rung phản hồi do app chọn kiểu
    var onTapEmpty: (() -> Void)?
    var onHaptic: ((String) -> Void)?

    // lớp
    private let bgView = UIView(), fgView = UIView()
    private let lampGroup = CALayer(), lightGroup = CALayer(), glow = CAGradientLayer(), coneBox = CALayer(), cone = CAGradientLayer(), coneMask = CAShapeLayer(), motes = CAEmitterLayer()
    private let lampImage = CALayer(), bulb = CAShapeLayer(), bulbLit = CAShapeLayer()
    private var shelfLayers: [CALayer] = []
    private let veil = CALayer()
    private let shadowA = CAGradientLayer(), shadowB = CAGradientLayer()
    private let catLayer = CALayer(), rim = CAShapeLayer(), body = CAShapeLayer(), iris = CAShapeLayer(), pupil = CAShapeLayer(), glint = CAShapeLayer(), collar = CAShapeLayer(), tongue = CAShapeLayer()
    private let puff = CAEmitterLayer()
    let bubble = BubbleView()

    // nhịp vẽ
    private var link: CADisplayLink?
    private var lastTS: CFTimeInterval = 0
    private var booted = false
    private var builtFor: CGSize = .zero
    private var shelfOff: [Double] = [], shelfVel: [Double] = []
    private var squash = 0.0, squashV = 0.0
    private var blinkAt = 0.0, blinkT0 = -1.0
    private var lastShape: Shape?
    private var bubbleUntil = 0.0
    private var calmRate = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = false
        backgroundColor = theme.bg
        for v in [bgView, fgView] { v.isUserInteractionEnabled = false; addSubview(v) }
        // lớp đèn
        bgView.layer.addSublayer(lampGroup)
        lampGroup.addSublayer(lightGroup)
        glow.type = .radial
        lightGroup.addSublayer(glow)
        coneBox.addSublayer(cone); coneBox.addSublayer(motes); coneBox.mask = coneMask
        lightGroup.addSublayer(coneBox)
        lampGroup.addSublayer(lampImage)
        lampGroup.addSublayer(bulb); lampGroup.addSublayer(bulbLit)
        // lớp trước
        fgView.layer.addSublayer(veil)
        for s in [shadowA, shadowB] { s.type = .radial; s.startPoint = CGPoint(x: 0.5, y: 0.5); s.endPoint = CGPoint(x: 1, y: 1); fgView.layer.addSublayer(s) }
        fgView.layer.addSublayer(puff)
        catLayer.anchorPoint = .zero
        for l in [rim, body, iris, pupil, glint, collar, tongue] { l.actions = ["path": NSNull(), "opacity": NSNull()]; catLayer.addSublayer(l) }
        rim.fillColor = nil; rim.lineJoin = .round
        fgView.layer.addSublayer(catLayer)
        fgView.addSubview(bubble)
        addMotion()
        let tap = UITapGestureRecognizer(target: self, action: #selector(onTap(_:)))
        addGestureRecognizer(tap)
        cat.onLand = { [weak self] to, x in self?.land(on: to, at: x) }
        isAccessibilityElement = true
        accessibilityLabel = "na trên kệ sách"
        accessibilityHint = "Chạm vào na hoặc một kệ"
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: vòng đời

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startLink(); boot() } else { link?.invalidate(); link = nil }
    }

    func setActive(_ on: Bool) { link?.isPaused = !on; lastTS = 0 }

    private func startLink() {
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    private func boot() {
        guard !booted else { return }
        booted = true
        Task { @MainActor in
            for n in Cat.core { await SheetStore.shared.load(n) }
            let L = layout, mid = max(0, min(L.surf.count - 1, L.surf.count / 2))
            if !L.surf.isEmpty { let S = L.surf[mid]; cat.lv = mid; cat.x = (S.lo + S.hi) / 2; cat.face = S.side == .right ? -1 : 1 }
            cat.play("sit")
            UIView.animate(withDuration: 0.6) { self.fgView.alpha = 1; self.bgView.alpha = 1 }
            brain.start()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in self?.brain.greet() }
            for n in Cat.rest { await SheetStore.shared.load(n) }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        bgView.frame = bounds; fgView.frame = bounds
        guard bounds.size != builtFor, bounds.width > 0 else { return }
        builtFor = bounds.size
        let ins = window?.safeAreaInsets ?? safeAreaInsets
        let keepLv = cat.lv
        layout = Layout.make(width: bounds.width, height: bounds.height, insetTop: ins.top, insetBottom: ins.bottom)
        cat.lv = min(keepLv, max(0, layout.surf.count - 1))
        if !layout.surf.isEmpty { let S = layout.surf[cat.lv]; cat.x = min(max(cat.x, S.lo), S.hi) }
        shelfOff = Array(repeating: 0, count: layout.surf.count); shelfVel = shelfOff
        if !booted { fgView.alpha = 0; bgView.alpha = 0 }
        rebuildArt()
    }

    // MARK: vẽ tĩnh (kệ, sách, đèn) – dựng lại khi đổi cỡ / đổi nền

    private var screenScale: CGFloat { window?.screen.scale ?? UIScreen.main.scale }

    func surfaceRect(_ S: Surface) -> CGRect {
        let L = layout
        let r = S.side == .floor ? CGRect(x: -260, y: S.y - 280, width: L.WW + 520, height: 330)
                                 : CGRect(x: S.x0 - 80, y: S.y - 340, width: S.x1 - S.x0 + 160, height: 460)
        return CGRect(x: r.minX * L.s, y: r.minY * L.s, width: r.width * L.s, height: r.height * L.s)
    }

    func surfaceImages() -> [UIImage] {
        let L = layout, art = Art(theme: theme, lw: CGFloat(0.5 / L.s))
        var rng = Seeded(s: 20261205)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = screenScale; fmt.opaque = false
        return L.surf.map { S in
            let rect = surfaceRect(S)
            return UIGraphicsImageRenderer(size: rect.size, format: fmt).image { ctx in
                let g = ctx.cgContext
                g.translateBy(x: -rect.minX, y: -rect.minY); g.scaleBy(x: CGFloat(L.s), y: CGFloat(L.s))
                g.setLineCap(.round); g.setLineJoin(.round)
                if S.side == .floor { art.floor(g, S, worldWidth: CGFloat(L.WW), r: &rng) } else { art.shelf(g, S, r: &rng) }
            }
        }
    }

    func lampImageAndRect() -> (UIImage, CGRect) {
        let L = layout, (lx, ly) = L.lamp, s = CGFloat(L.s)
        let rect = CGRect(x: (lx - 130) * L.s, y: -40 * L.s, width: 260 * L.s, height: (ly + 60) * L.s)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = screenScale; fmt.opaque = false
        let img = UIGraphicsImageRenderer(size: rect.size, format: fmt).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: -rect.minX, y: -rect.minY); g.scaleBy(x: s, y: s)
            Art(theme: theme, lw: 0.5 / s).lamp(g, x: CGFloat(lx), y: CGFloat(ly))
        }
        return (img, rect)
    }

    private func rebuildArt() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        backgroundColor = theme.bg
        let L = layout, s = CGFloat(L.s), (lx, ly) = L.lamp
        // đèn: xoay quanh móc trần
        lampGroup.bounds = bounds
        lampGroup.anchorPoint = CGPoint(x: lx * L.s / max(1, bounds.width), y: 0)
        lampGroup.position = CGPoint(x: lx * L.s, y: -40 * L.s)
        let (img, rect) = lampImageAndRect()
        lampImage.contents = img.cgImage; lampImage.contentsScale = screenScale; lampImage.frame = rect.offsetBy(dx: 0, dy: 40 * s)
        lightGroup.frame = lampGroup.bounds
        let bx = CGFloat(lx) * s, by = (CGFloat(ly) + 6) * s + 40 * s
        let bulbPath = UIBezierPath(arcCenter: CGPoint(x: bx, y: by - 1), radius: 22 * s, startAngle: 0, endAngle: .pi, clockwise: true).cgPath
        bulb.path = bulbPath; bulb.fillColor = theme.ink(theme.dark ? 0.15 : 0.2); bulb.strokeColor = theme.ink(0.95); bulb.lineWidth = 1.2
        bulbLit.path = bulbPath; bulbLit.fillColor = UIColor(red: 1, green: 0.84, blue: 0.59, alpha: 0.95).cgColor
        // quầng sáng + chùm sáng + bụi
        let gr: CGFloat = 950 * s
        glow.frame = CGRect(x: bx - gr, y: by - gr, width: 2 * gr, height: 2 * gr)
        glow.colors = [UIColor(red: 1, green: 0.77, blue: 0.47, alpha: theme.dark ? 0.13 : 0.06).cgColor, UIColor(red: 1, green: 0.77, blue: 0.47, alpha: 0).cgColor]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5); glow.endPoint = CGPoint(x: 1, y: 1)
        let cw: CGFloat = 640 * s, ch: CGFloat = 1500 * s
        coneBox.frame = CGRect(x: bx - cw, y: by, width: 2 * cw, height: ch)
        coneBox.isHidden = !theme.dark
        cone.frame = coneBox.bounds
        cone.colors = [UIColor(red: 1, green: 0.8, blue: 0.55, alpha: 0.08).cgColor, UIColor(red: 1, green: 0.8, blue: 0.55, alpha: 0).cgColor]
        let m = CGMutablePath()
        m.addLines(between: [CGPoint(x: cw - 90 * s, y: 0), CGPoint(x: cw + 90 * s, y: 0), CGPoint(x: cw + 620 * s, y: ch), CGPoint(x: cw - 620 * s, y: ch)]); m.closeSubpath()
        coneMask.path = m; coneMask.frame = coneBox.bounds
        setupMotes(in: coneBox.bounds)
        // kệ
        shelfLayers.forEach { $0.removeFromSuperlayer() }
        shelfLayers = zip(layout.surf, surfaceImages()).map { S, img in
            let l = CALayer(); l.contents = img.cgImage; l.contentsScale = screenScale; l.frame = surfaceRect(S)
            fgView.layer.insertSublayer(l, below: veil); return l
        }
        veil.frame = bounds.insetBy(dx: -40, dy: -40)
        veil.backgroundColor = UIColor.black.cgColor
        veil.opacity = lampOn ? 0 : (theme.dark ? 0.38 : 0.1)
        lightGroup.opacity = lampOn ? 1 : 0; bulbLit.opacity = lampOn ? 1 : 0
        setupPuff()
        startSway()
        CATransaction.commit()
        lastShape = nil
    }

    private static let dot: CGImage = {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32))
        return r.image { ctx in
            let g = ctx.cgContext
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
            g.drawRadialGradient(grad, startCenter: CGPoint(x: 16, y: 16), startRadius: 0, endCenter: CGPoint(x: 16, y: 16), endRadius: 16, options: [])
        }.cgImage!
    }()

    private func setupMotes(in r: CGRect) {
        let c = CAEmitterCell()
        c.contents = Self.dot
        c.birthRate = 2.2; c.lifetime = 16; c.lifetimeRange = 4
        c.velocity = 3; c.velocityRange = 4; c.emissionRange = .pi * 2
        c.scale = 0.09; c.scaleRange = 0.05
        c.color = UIColor(red: 1, green: 0.9, blue: 0.75, alpha: 0.55).cgColor; c.alphaRange = 0.3; c.alphaSpeed = -0.02
        c.spin = 0; c.yAcceleration = -0.6
        motes.emitterCells = [c]
        motes.emitterShape = .rectangle; motes.emitterMode = .volume
        motes.emitterPosition = CGPoint(x: r.midX, y: r.midY * 0.9); motes.emitterSize = CGSize(width: r.width * 0.7, height: r.height * 0.85)
        motes.frame = r
        motes.preservesDepth = false
        if !UIAccessibility.isReduceMotionEnabled, motes.beginTime == 0 { motes.beginTime = CACurrentMediaTime() - 12 }      // có sẵn bụi ngay khi mở
        motes.birthRate = UIAccessibility.isReduceMotionEnabled ? 0 : 1
    }

    private func setupPuff() {
        func cell(_ lon: CGFloat) -> CAEmitterCell {
            let c = CAEmitterCell()
            c.contents = Self.dot; c.birthRate = 140; c.lifetime = 0.6; c.lifetimeRange = 0.2
            c.velocity = 60; c.velocityRange = 28; c.emissionLongitude = lon; c.emissionRange = 0.35
            c.yAcceleration = -20; c.scale = 0.22; c.scaleRange = 0.08; c.scaleSpeed = 0.45
            c.color = theme.ink(theme.dark ? 0.32 : 0.22); c.alphaSpeed = -1.7
            return c
        }
        puff.emitterCells = [cell(0), cell(.pi)]
        puff.emitterShape = .line; puff.emitterSize = CGSize(width: 18, height: 1)
        puff.birthRate = 0
        puff.frame = bounds
    }

    private func startSway() {
        lampGroup.removeAnimation(forKey: "sway")
        guard !UIAccessibility.isReduceMotionEnabled else { lampGroup.transform = CATransform3DIdentity; return }
        let a = CABasicAnimation(keyPath: "transform.rotation.z")
        a.fromValue = -0.012; a.toValue = 0.012; a.duration = 2.4; a.autoreverses = true; a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        lampGroup.add(a, forKey: "sway")
    }

    private func addMotion() {
        func effect(_ amt: CGFloat) -> UIMotionEffectGroup {
            let x = UIInterpolatingMotionEffect(keyPath: "center.x", type: .tiltAlongHorizontalAxis); x.minimumRelativeValue = -amt; x.maximumRelativeValue = amt
            let y = UIInterpolatingMotionEffect(keyPath: "center.y", type: .tiltAlongVerticalAxis); y.minimumRelativeValue = -amt; y.maximumRelativeValue = amt
            let g = UIMotionEffectGroup(); g.motionEffects = [x, y]; return g
        }
        bgView.addMotionEffect(effect(5))
        fgView.addMotionEffect(effect(14))
    }

    // MARK: mỗi khung (CADisplayLink, tới 120 Hz)

    @objc private func tick(_ l: CADisplayLink) {
        let dt = lastTS == 0 ? 0 : min(0.1, l.timestamp - lastTS)
        lastTS = l.timestamp
        step(dt)
        render()
        // nhịp vẽ theo việc na đang làm: ngủ / nằm thở → 30 hình/giây (đỡ pin) · còn lại 120
        let calm = (Cat.NAPS.contains(cat.name) || cat.name == "loafH" || cat.name == "vlie") && !cat.busy && abs(squash) < 0.001 && shelfVel.allSatisfy { abs($0) < 0.5 } && bubble.alpha == 0
        if calm != calmRate {
            calmRate = calm
            l.preferredFrameRateRange = calm ? CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30) : CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        }
    }

    func step(_ dt: Double) {
        cat.update(dt)
        // kệ nhún như lò xo khi na đáp xuống · na nén rồi giãn
        for i in shelfOff.indices where shelfOff[i] != 0 || shelfVel[i] != 0 {
            shelfVel[i] += (-420 * shelfOff[i] - 15 * shelfVel[i]) * dt; shelfOff[i] += shelfVel[i] * dt
            if abs(shelfOff[i]) < 0.05 && abs(shelfVel[i]) < 0.5 { shelfOff[i] = 0; shelfVel[i] = 0 }
        }
        if squash != 0 || squashV != 0 {
            squashV += (-300 * squash - 17 * squashV) * dt; squash += squashV * dt
            if abs(squash) < 0.0005 && abs(squashV) < 0.01 { squash = 0; squashV = 0 }
        }
    }

    private func blinkValue() -> CGFloat {
        let t = cat.now
        if blinkAt == 0 { blinkAt = t + .random(in: 6...14) }
        guard t >= blinkAt else { return 0 }
        let u = (t - blinkAt) / 0.26
        if u >= 1 { blinkAt = t + .random(in: 6...14); return 0 }
        return CGFloat(u < 0.4 ? u / 0.4 : 1 - (u - 0.4) / 0.6)
    }

    var catOrigin: CGPoint {
        guard !layout.surf.isEmpty else { return .zero }
        let S = layout.surf[cat.lv], off = cat.jmp == nil ? shelfOff[safe: cat.lv] ?? 0 : 0
        return CGPoint(x: (cat.x + cat.jx) * layout.s, y: (S.y + cat.jy + off) * layout.s)
    }

    private func render() {
        guard let sh = cat.sh, !layout.surf.isEmpty else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let s = CGFloat(layout.s), o = catOrigin
        for (i, l) in shelfLayers.enumerated() { l.setAffineTransform(CGAffineTransform(translationX: 0, y: CGFloat(shelfOff[safe: i] ?? 0) * s)) }
        let sq = CGFloat(squash)
        catLayer.setAffineTransform(CGAffineTransform(a: s * CGFloat(cat.face) * (1 + sq * 0.55), b: 0, c: 0, d: s * (1 - sq), tx: o.x, ty: o.y))
        var bl = blinkValue(); if sh.eye == nil || cat.walk != nil || cat.jmp != nil { bl = 0 }
        if sh !== lastShape || bl > 0 || blinkT0 > 0 {
            let P = CatPaths(sh, blink: bl)
            rim.path = theme.dark ? P.rim : nil; rim.strokeColor = UIColor(white: 1, alpha: 0.5).cgColor; rim.lineWidth = 1.6 / s
            body.path = P.body; body.fillColor = theme.catFill; body.fillRule = .nonZero
            iris.path = P.iris; iris.fillColor = theme.iris; iris.opacity = P.eyeAlpha
            pupil.path = P.pupil; pupil.fillColor = UIColor(red: 0.043, green: 0.043, blue: 0.047, alpha: 1).cgColor; pupil.opacity = P.eyeAlpha
            glint.path = P.glint; glint.fillColor = UIColor(white: 1, alpha: 0.85).cgColor; glint.opacity = P.eyeAlpha
            collar.path = P.collar; collar.fillColor = Theme.gold
            tongue.path = P.tongue; tongue.fillColor = Theme.pink
            lastShape = sh; blinkT0 = bl > 0 ? 1 : 0
        }
        // bóng: dưới chân · lúc nhảy thì bóng cũ nhạt dần, bóng chỗ đáp đậm dần
        let bb = sh.bbox, cx = Double(bb.midX) * cat.face, rx = Double(bb.width) * 0.45, sa: Float = theme.dark ? 0.6 : 0.22
        let S = layout.surf[cat.lv], X = cat.x + cat.jx
        if let J = cat.jmp, let f = jumpProgress() {
            placeShadow(shadowA, x: X + cx, y: S.y, rx: rx * (1 - 0.6 * f), a: sa * Float(1 - f))
            placeShadow(shadowB, x: X + cx, y: layout.surf[J.to].y, rx: rx * (0.4 + 0.6 * f), a: sa * Float(f * f))
        } else {
            placeShadow(shadowA, x: X + cx, y: S.y + (shelfOff[safe: cat.lv] ?? 0), rx: rx * (1 + Double(sq) * 0.4), a: sa)
            shadowB.opacity = 0
        }
        CATransaction.commit()
        if bubble.alpha > 0 { placeBubble() }
    }

    private func jumpProgress() -> Double? {
        guard let J = cat.jmp else { return nil }
        let fp = cat.ph + Double(Cat.clips["jump"]?.a ?? 12)
        return min(1, max(0, (fp - J.f0) / (J.f1 - J.f0)))
    }

    private func placeShadow(_ l: CAGradientLayer, x: Double, y: Double, rx: Double, a: Float) {
        guard rx > 2 else { l.opacity = 0; return }
        let s = layout.s
        l.colors = [UIColor(white: 0, alpha: 1).cgColor, UIColor(white: 0, alpha: 0).cgColor]
        l.frame = CGRect(x: (x - rx) * s, y: (y - rx * 0.12) * s, width: 2 * rx * s, height: 2 * rx * 0.12 * s)
        l.opacity = a
    }

    // MARK: sự kiện

    private func land(on lv: Int, at x: Double) {
        guard lv < layout.surf.count else { return }
        let p = CGPoint(x: x * layout.s, y: layout.surf[lv].y * layout.s)
        puff.emitterPosition = p
        puff.beginTime = CACurrentMediaTime()
        puff.birthRate = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in self?.puff.birthRate = 0 }
        if shelfVel.indices.contains(lv) { shelfVel[lv] += lv == 0 ? 0 : 210 }      // sàn không nhún
        squash = 0.11; squashV = 0
        onHaptic?("land")
    }

    func toggleLamp() {
        lampOn.toggle()
        onHaptic?("lamp")
        let on = lampOn
        let flick = CAKeyframeAnimation(keyPath: "opacity")
        flick.values = on ? [0, 0.7, 0.15, 0.9, 0.35, 1, 1] : [1, 0.4, 0]
        flick.duration = on ? 0.52 : 0.26
        for l in [lightGroup, bulbLit] { l.add(flick, forKey: "flick"); l.opacity = on ? 1 : 0 }
        let v = CABasicAnimation(keyPath: "opacity")
        v.fromValue = veil.presentation()?.opacity ?? veil.opacity
        let target: Float = on ? 0 : (theme.dark ? 0.38 : 0.1)
        v.toValue = target; v.duration = on ? 0.5 : 0.3
        veil.add(v, forKey: "dim"); veil.opacity = target
        brain.lampChanged(on: on)
    }

    @objc private func onTap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: fgView)
        // đèn (lớp sau)
        let pb = g.location(in: bgView), (lx, ly) = layout.lamp, sc = CGFloat(layout.s)
        if hypot(pb.x - CGFloat(lx) * sc, pb.y - CGFloat(ly - 30) * sc) < 170 * sc { toggleLamp(); return }
        // na
        if let sh = cat.sh {
            let o = catOrigin, s = sc, f = CGFloat(cat.face), bb = sh.bbox
            let a = o.x + bb.minX * s * f, b = o.x + bb.maxX * s * f
            let r = CGRect(x: min(a, b), y: o.y + bb.minY * s, width: abs(b - a), height: bb.height * s).insetBy(dx: -24, dy: -24)
            if r.contains(p) { onHaptic?("tap"); brain.tapCat(); return }
        }
        // kệ
        let wx = Double(p.x / sc), wy = Double(p.y / sc)
        for S in layout.surf where wy > S.y - 330 && wy < S.y + 60 && wx > S.x0 && wx < S.x1 {
            brain.tapSurface(S, x: wx); return
        }
        onTapEmpty?()
    }

    // MARK: lời của na

    func say(_ text: String, duration: Double) {
        bubble.show(text, theme: theme)
        placeBubble()
        let id = UUID(); bubble.token = id
        DispatchQueue.main.asyncAfter(deadline: .now() + max(duration, 1.4 + Double(text.count) * 0.055)) { [weak self] in
            guard let self, self.bubble.token == id else { return }
            self.bubble.hide()
        }
    }

    private func placeBubble() {
        guard let sh = cat.sh else { return }
        let s = CGFloat(layout.s), o = catOrigin, e = sh.eye
        let ex: CGFloat = e.map { CGFloat($0[0]) } ?? sh.bbox.midX
        let hx = o.x + ex * s * CGFloat(cat.face)
        let top = o.y + sh.bbox.minY * s
        bubble.place(tip: CGPoint(x: hx, y: top - 10), in: bounds.width)
    }

    func hideBubble() { bubble.hide() }

    // MARK: đổi nền: ảnh cảnh cũ phủ lên, khoét vòng tròn lan ra từ nút bấm

    func setTheme(dark: Bool, from point: CGPoint?) {
        guard dark != theme.dark else { return }
        guard window != nil, builtFor != .zero else { theme = Theme(dark: dark); backgroundColor = theme.bg; return }      // chưa lên màn hình: dựng lúc bố trí
        let snap = snapshotView(afterScreenUpdates: false)
        theme = Theme(dark: dark)
        rebuildArt(); lastShape = nil; render()
        guard let snap else { return }
        addSubview(snap)
        if UIAccessibility.isReduceMotionEnabled || point == nil {
            UIView.animate(withDuration: 0.35, animations: { snap.alpha = 0 }, completion: { _ in snap.removeFromSuperview() })
            return
        }
        let c = point!, rmax = hypot(max(c.x, bounds.width - c.x), max(c.y, bounds.height - c.y)) + 40
        func hole(_ r: CGFloat) -> CGPath {
            let p = UIBezierPath(rect: bounds.insetBy(dx: -20, dy: -20))
            p.append(UIBezierPath(arcCenter: c, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true))
            return p.cgPath
        }
        let mask = CAShapeLayer(); mask.fillRule = .evenOdd; mask.path = hole(rmax); snap.layer.mask = mask
        CATransaction.begin()
        CATransaction.setCompletionBlock { snap.removeFromSuperview() }
        let a = CABasicAnimation(keyPath: "path")
        a.fromValue = hole(0.5); a.toValue = hole(rmax); a.duration = 0.72
        a.timingFunction = CAMediaTimingFunction(controlPoints: 0.65, 0, 0.35, 1)
        mask.add(a, forKey: "reveal")
        CATransaction.commit()
    }
}

/// bong bóng lời thoại: kính mờ, nảy ra từ đuôi chỉ vào na
final class BubbleView: UIView {
    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private let tint = UIView()
    private let label = UILabel()
    private let tail = CAShapeLayer()
    var token = UUID()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        alpha = 0
        blur.layer.cornerRadius = 15; blur.layer.cornerCurve = .continuous; blur.clipsToBounds = true
        tint.isUserInteractionEnabled = false
        blur.contentView.addSubview(tint)
        addSubview(blur)
        label.font = .systemFont(ofSize: 13.5, weight: .medium)
        label.numberOfLines = 2
        blur.contentView.addSubview(label)
        layer.addSublayer(tail)
    }
    required init?(coder: NSCoder) { fatalError() }

    func show(_ text: String, theme: Theme) {
        label.text = text
        label.textColor = theme.dark ? UIColor(red: 0.93, green: 0.91, blue: 0.86, alpha: 1) : UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
        blur.effect = UIBlurEffect(style: theme.dark ? .systemThinMaterialDark : .systemThinMaterialLight)
        tint.backgroundColor = theme.dark ? UIColor(white: 1, alpha: 0.08) : UIColor(white: 1, alpha: 0.4)
        let sz = label.sizeThatFits(CGSize(width: 206, height: 200))
        let w = ceil(sz.width) + 24, h = ceil(sz.height) + 15
        bounds = CGRect(x: 0, y: 0, width: w, height: h + 6)
        blur.frame = CGRect(x: 0, y: 0, width: w, height: h)
        tint.frame = blur.bounds
        label.frame = CGRect(x: 12, y: 7, width: w - 24, height: h - 15)
        tail.fillColor = theme.dark ? UIColor(white: 0.32, alpha: 0.75).cgColor : UIColor(white: 0.97, alpha: 0.9).cgColor
        if alpha == 0 { transform = CGAffineTransform(scaleX: 0.6, y: 0.6).translatedBy(x: 0, y: 8) }
        UIView.animate(springDuration: 0.42, bounce: 0.45) { self.alpha = 1; self.transform = .identity }
    }

    func hide() {
        UIView.animate(withDuration: 0.22, animations: { self.alpha = 0; self.transform = CGAffineTransform(scaleX: 0.9, y: 0.9) }) { _ in
            if self.alpha == 0 { self.transform = .identity }
        }
    }

    /// đặt đuôi bong bóng ngay trên đầu na (giữ trong màn hình)
    func place(tip: CGPoint, in width: CGFloat) {
        let w = bounds.width, h = bounds.height, left = min(max(tip.x - w / 2, 10), width - w - 10)
        let tx = min(max(tip.x - left, 16), w - 16)
        layer.anchorPoint = CGPoint(x: tx / w, y: 1)
        layer.position = tip
        let p = CGMutablePath(); p.addLines(between: [CGPoint(x: tx - 6, y: h - 6), CGPoint(x: tx + 6, y: h - 6), CGPoint(x: tx, y: h)]); p.closeSubpath()
        CATransaction.begin(); CATransaction.setDisableActions(true); tail.path = p; CATransaction.commit()
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
