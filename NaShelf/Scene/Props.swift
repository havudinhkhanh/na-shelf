import UIKit

/// Đồ trên mép kệ: na khều → trượt → rơi (có trọng lực, nảy 1 lần) xuống kệ dưới hoặc sàn.
/// Lâu không đụng app → "con sen" dọn về chỗ cũ, hiện thông báo nhỏ, na cà khịa.
struct Prop {
    enum State { case home, sliding, falling, rolling, fallen }
    let kind: Art.PropKind
    let homeLv: Int, homeX: Double
    var lv: Int, x: Double, y: Double
    var vx = 0.0, vy = 0.0, rot = 0.0, vr = 0.0, restRot = 0.0
    var state: State = .home
    var bounced = false
    var size: CGSize { Art.propSize(kind) }
    var displaced: Bool { state != .home }
}

extension NaSceneView {
    /// đặt đồ: mỗi kệ 1 món, cách mép trong 70 đơn vị (chỗ na đứng khều được)
    func buildProps() {
        propLayers.forEach { $0.removeFromSuperlayer() }
        propLayers = []
        let L = layout, kinds = Art.PropKind.allCases
        var list: [Prop] = []
        for S in L.surf where S.side != .floor {
            let x = S.side == .left ? S.x1 - 70 : S.x0 + 70
            let k = kinds[(S.i - 1) % kinds.count]
            // giữ trạng thái cũ (đổi nền / đổi cỡ) nếu cùng chỗ
            if let old = props.first(where: { $0.homeLv == S.i && $0.kind == k }) {
                var p = old
                if !p.displaced { p.x = x; p.y = S.y; p.lv = S.i }
                list.append(Prop(kind: p.kind, homeLv: S.i, homeX: x, lv: p.lv, x: p.displaced ? p.x : x, y: p.displaced ? p.y : S.y, vx: 0, vy: 0, rot: p.rot, vr: 0, restRot: p.restRot, state: p.displaced ? .fallen : .home, bounced: true))
            } else {
                list.append(Prop(kind: k, homeLv: S.i, homeX: x, lv: S.i, x: x, y: S.y))
            }
        }
        props = list
        let s = CGFloat(L.s), art = Art(theme: theme, lw: 0.5 / s)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = window?.screen.scale ?? 3; fmt.opaque = false
        for p in props {
            let box = Art.propBox(p.kind), sz = CGSize(width: box.width * s, height: box.height * s)
            let img = UIGraphicsImageRenderer(size: sz, format: fmt).image { ctx in
                let g = ctx.cgContext; g.scaleBy(x: s, y: s); g.translateBy(x: -box.minX, y: -box.minY); g.setLineCap(.round); g.setLineJoin(.round)
                art.prop(g, p.kind)
            }
            let l = CALayer()
            l.contents = img.cgImage; l.contentsScale = fmt.scale
            l.bounds = CGRect(origin: .zero, size: sz)
            // xoay quanh tâm vật (không phải tâm khung ảnh)
            l.anchorPoint = CGPoint(x: (0 - box.minX) / box.width, y: (-p.size.height / 2 - box.minY) / box.height)
            l.actions = ["position": NSNull(), "transform": NSNull(), "opacity": NSNull()]
            propsLayer.addSublayer(l)
            propLayers.append(l)
        }
        placeProps()
    }

    func placeProps() {
        let s = layout.s
        for (i, p) in props.enumerated() where i < propLayers.count {
            let w = Double(p.size.width), h = Double(p.size.height)
            let lift = h / 2 * abs(cos(p.rot)) + w / 2 * abs(sin(p.rot))      // tâm cao bao nhiêu so với mặt kệ khi nằm nghiêng
            let off = p.state == .falling ? 0 : (shelfOffset(p.lv))
            propLayers[i].position = CGPoint(x: p.x * s, y: (p.y + off - lift) * s)
            propLayers[i].setAffineTransform(CGAffineTransform(rotationAngle: p.rot))
        }
    }

    /// đồ còn ở chỗ cũ để na khều: (tầng, x đồ, hướng mép)
    func knockTarget(prefer lv: Int) -> (lv: Int, x: Double, dir: Double)? {
        let home = props.filter { !$0.displaced }
        guard !home.isEmpty else { return nil }
        let p = home.first(where: { $0.homeLv == lv }) ?? home.randomElement()!
        let S = layout.surf[p.homeLv]
        return (p.homeLv, p.homeX, S.side == .left ? 1 : -1)
    }

    func propIndex(at pt: CGPoint) -> Int? {
        let s = layout.s
        for (i, p) in props.enumerated() {
            let r = CGRect(x: (p.x - Double(p.size.width) / 2 - 20) * s, y: (p.y - Double(p.size.height) - 20) * s, width: (Double(p.size.width) + 40) * s, height: (Double(p.size.height) + 30) * s)
            if r.contains(pt) { return i }
        }
        return nil
    }

    /// na vung chân trúng đồ (gọi từ vòng vẽ khi clip khều tới khung chạm)
    func hitProp(onLevel lv: Int) {
        guard let i = props.firstIndex(where: { $0.homeLv == lv && !$0.displaced }) else { return }
        let S = layout.surf[lv], dir: Double = S.side == .left ? 1 : -1
        props[i].state = props[i].kind == .yarn ? .rolling : .sliding
        props[i].vx = dir * .random(in: 230...380)
        props[i].vr = props[i].kind == .yarn ? 0 : dir * .random(in: 1.5...3)
        onHaptic?("tap")
        lastKnock = cat.now
    }

    func stepProps(_ dt: Double) {
        guard !props.isEmpty else { return }
        let L = layout
        for i in props.indices {
            var p = props[i]
            switch p.state {
            case .home, .fallen:
                if p.state == .fallen && abs(p.rot - p.restRot) > 0.001 { p.rot += (p.restRot - p.rot) * min(1, dt * 14) }
            case .sliding, .rolling:
                let S = L.surf[p.lv]
                p.x += p.vx * dt
                p.vx *= exp(-(p.state == .rolling ? 0.9 : 2.0) * dt)
                if p.kind == .yarn { p.rot += p.vx * dt / 30 } else if p.state == .sliding { p.rot += p.vr * dt * 0.15 }
                let off = (S.side == .left && p.x > S.x1 + 4) || (S.side == .right && p.x < S.x0 - 4) || (S.side == .floor && false)
                if off { p.state = .falling; p.vy = -40; p.vr = p.kind == .yarn ? p.vx / 30 : (p.vx > 0 ? 1 : -1) * .random(in: 4...8) }
                else if abs(p.vx) < 12 { p.vx = 0; p.state = .fallen; p.restRot = p.kind == .yarn ? p.rot : p.rot }
            case .falling:
                let y0 = p.y
                p.vy += 2400 * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.rot += p.vr * dt
                // chạm kệ / sàn nằm ngay dưới
                if p.vy > 0, let S = L.surf.filter({ $0.y > y0 - 1 && $0.y <= p.y && (p.x > $0.x0 + 8 && p.x < $0.x1 - 8 || $0.side == .floor) }).min(by: { $0.y < $1.y }) {
                    p.y = S.y; p.lv = S.i
                    onHaptic?("land")
                    puffAt(x: p.x, lv: S.i, small: true)
                    if S.side != .floor { kickShelf(S.i, 120) }
                    if !p.bounced && p.vy > 520 {
                        p.bounced = true; p.vy = -p.vy * 0.26; p.vx *= 0.55; p.vr *= 0.5
                    } else {
                        p.vy = 0
                        if p.kind == .yarn { p.state = .rolling; p.vx *= 0.7 }
                        else {
                            p.vx = 0; p.state = .fallen
                            let q = (p.rot / (.pi / 2)).rounded()      // nằm trên mặt gần nhất
                            p.restRot = q * .pi / 2
                        }
                    }
                }
                if p.y > L.WH + 400 { p.state = .fallen; p.y = L.surf[0].y; p.lv = 0 }
            }
            props[i] = p
        }
        placeProps()
    }

    /// con sen dọn: đồ mờ đi chỗ rơi, hiện lại đúng chỗ cũ
    func cleanUp() {
        guard props.contains(where: { $0.displaced }) else { return }
        for (i, p) in props.enumerated() where p.displaced && i < propLayers.count {
            let l = propLayers[i]
            CATransaction.begin()
            CATransaction.setCompletionBlock { [weak self] in
                guard let self, i < self.props.count else { return }
                let S = self.layout.surf[p.homeLv]
                self.props[i] = Prop(kind: p.kind, homeLv: p.homeLv, homeX: p.homeX, lv: p.homeLv, x: p.homeX, y: S.y)
                self.placeProps()
                let a = CASpringAnimation(keyPath: "transform.scale"); a.fromValue = 0.6; a.toValue = 1; a.damping = 12; a.duration = a.settlingDuration
                let f = CABasicAnimation(keyPath: "opacity"); f.fromValue = 0; f.toValue = 1; f.duration = 0.35
                l.add(a, forKey: "pop"); l.add(f, forKey: "in"); l.opacity = 1
            }
            let f = CABasicAnimation(keyPath: "opacity"); f.fromValue = 1; f.toValue = 0; f.duration = 0.35
            l.add(f, forKey: "out"); l.opacity = 0
            CATransaction.commit()
        }
        let t = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
        let who = NaSettings.shared.ownerName
        onToast?("🧹 \(who.prefix(1).uppercased() + who.dropFirst()) đã dọn đồ na làm rơi · \(t)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in self?.brain.say("cleaned", 4) }
    }

    var anyDisplaced: Bool { props.contains { $0.displaced } }
}
