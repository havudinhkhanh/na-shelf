import Foundation

/// Những gì bộ não cần từ cảnh
@MainActor
protocol CatStage: AnyObject {
    var cat: Cat { get }
    var layout: Layout { get }
    var lampOn: Bool { get }
    func say(_ text: String, duration: Double)
}

/// Tính cách na: đanh đá, kiêu, độc lập (như bên my-bit) – nói cộc, chọc lại, không phải lúc nào cũng nghe lời
enum Lines {
    static let all: [String: [String]] = [
        "poke": ["Gì", "Bỏ tay ra", "Lại nữa hả", "na cào đấy", "Rảnh ghê ha", "Muốn cưng nựng thì đi nuôi chó", "Chọc nữa là tính phí", "Hừ", "Bận lắm. Bận nhìn anh", "na, nhớ tên chưa", "Tay để yên", "Ai cho sờ"],
        "poke2": ["Đã bảo bỏ tay ra", "Lần hai rồi đó", "Hừ. Kiên nhẫn của mèo có hạn", "Thêm phát nữa là na giận"],
        "enough": ["Đủ rồi đó", "na đi đây", "Không chơi với anh nữa", "Tìm mèo khác mà chọc"],
        "ignore": ["Ừ", "Lát", "Không tiếp khách giờ này", "Để lại lời nhắn", "Bận, đang suy nghĩ chuyện lớn"],
        "wake": ["Gì", "Ai cho đánh thức", "Năm phút nữa", "na không ngủ, na suy nghĩ", "Mơ đang đẹp", "Ngủ chút cũng không yên", "Gọi gì giờ này"],
        "go": ["Đi thì đi. Vì na muốn thôi", "Tránh đường", "Ừ, na tới. Đừng quen", "Chỗ đó cũng được. Tạm"],
        "refuse": ["Không. Chỗ này của na", "Tự mà leo", "Ra lệnh cho chó đi", "na không nhận lệnh", "Để sau. Sau là bao giờ thì chưa biết"],
        "climb": ["Lên cao cho thoáng", "Tránh đường", "Nhìn gì, chưa thấy mèo nhảy à"],
        "top": ["Chỗ cao này của na", "Từ đây nhìn ai cũng thấp", "Trên này gió mát, dưới kia ồn"],
        "floor": ["Sàn mát. Đừng hỏi", "Xuống đây cho gần đồ ăn", "Kệ cao mỏi chân lắm"],
        "groom": ["Đừng nhìn, na đang làm đẹp", "Lông mượt thế này là công sức đó", "Tắm mèo là việc riêng"],
        "look": ["Có con gì trên kia", "Không phải việc của anh", "Nghe thấy gì đó. Anh thì không"],
        "roll": ["Không ai thấy gì hết", "na đang thư giãn chiến lược"],
        "stretch": ["Ngủ đủ rồi", "Vươn vai rồi đi tuần"],
        "nap": ["Đi ngủ. Cấm gọi", "Mười phút thôi. Hoặc ba tiếng", "Ngủ cũng là một kỹ năng"],
        "loaf": ["Ổ bánh mì này không ăn được", "Nằm thế này là sang"],
        "meow": ["Meo. Dịch: đói", "Meo. Không phải chào anh đâu"],
        "book": ["Sách để nằm lên, không phải để đọc", "Cuốn này na đọc rồi. Dở", "Đọc nhiều thế, có nhớ gì không", "Kệ này na quản"],
        "gen": ["na không phán xét, na chỉ nhìn, lâu", "Ồn ào quá", "Ngẩng cằm lên, thế mới sang", "Bấm từ tốn thôi, đừng như mèo hoang", "na kén ăn, anh kén việc giùm cái"],
        "aris": ["Cà phê thì Americano Starbucks, khỏi bàn", "Bình tĩnh là món phụ kiện đẹp nhất", "na không đuổi, na đợi nó tới", "na chỉ dùng thời gian cho việc đáng, như ngủ", "Sang là biết ngồi yên"],
        "long": ["Nhìn mèo cả buổi, rảnh ghê ha", "Mắt nghỉ chút đi, nhìn xa xa ấy", "Uống nước đi, na không nhắc lần hai đâu", "Ngồi lâu quá, na tưởng anh là đồ nội thất"],
        "night": ["Khuya rồi, mèo còn biết đi ngủ", "Giờ này na còn ngủ, anh thua na rồi", "Tắt màn hình đi"],
        "back": ["Về rồi hả", "Đi đâu mà lâu thế", "À, nhớ ra na rồi à", "Về đúng lúc na vừa định ngủ"],
        "dawn": ["Dậy sớm thế. Định làm gì", "Gà chưa gáy đã mở app"],
        "morning": ["Dậy rồi hả", "Americano trước, nhìn mèo sau", "Rửa mặt chưa mà đòi xem na"],
        "noon": ["Trưa rồi mới ghé. Ăn cơm chưa", "Nghỉ trưa thì nghỉ"],
        "afternoon": ["Chiều rồi mới nhớ tới na à", "Chiều buồn ngủ, đừng làm phiền"],
        "evening": ["Tối rồi. Làm xong việc chưa", "Ăn tối chưa"],
        "nightHi": ["Giờ này còn chưa ngủ?", "Mất ngủ thì đếm cừu, đừng đếm mèo"],
        "lampOff": ["Tắt đèn rồi. na ngủ đây", "Tối thế này ai thấy na đẹp", "Tiết kiệm điện à"],
        "lampOn": ["Chói", "Ai bật đèn đấy", "Đang ngủ mà"],
        "live": ["Chụp đẹp vào. Góc trái của na", "Làm hình nền thì được. Trả bằng pate", "Mỗi lần mở khoá là phải thấy na. Hợp lý"],
    ]
    private static var recent: [String] = []
    static func pick(_ k: String) -> String {
        let A = all[k] ?? all["gen"]!, fresh = A.filter { !recent.contains($0) }
        let x = (fresh.isEmpty ? A : fresh).randomElement()!
        recent.append(x); if recent.count > 14 { recent.removeFirst() }
        return x
    }
}

private final class Flag { var on = false }

@MainActor
final class Brain {
    unowned let stage: CatStage
    private var cat: Cat { stage.cat }
    private var L: Layout { stage.layout }
    private var task: Task<Void, Never>?
    private var goal: (() async throws -> Void)?
    var frozen = false
    private var chatAt: Double = 0
    private var pokeN = 0, pokeAt: Double = 0, sulkUntil: Double = 0
    private let started = Date()

    init(stage: CatStage) { self.stage = stage }

    func start() { if task == nil { spawn() } }
    func stop() { task?.cancel(); task = nil }
    private func spawn() { task = Task { [weak self] in await self?.life() } }

    private func life() async {
        while !Task.isCancelled {
            do {
                if let g = goal { goal = nil; try await g() }
                else { try await behave(next()); try await pause(.random(in: 3.5...9)) }
            } catch {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
        }
    }

    /// lệnh mới (chạm) → huỷ việc đang làm, làm ngay (trừ lúc đang bay giữa 2 kệ)
    @discardableResult
    func command(_ g: @escaping () async throws -> Void) -> Bool {
        if cat.jmp != nil || frozen { return false }
        goal = g; task?.cancel(); cat.walk = nil; spawn()
        return true
    }

    func freeze() { frozen = true; stop(); goal = nil; cat.walk = nil; foldJump() }
    func unfreeze() { frozen = false; start() }

    // MARK: nói

    func say(_ k: String, _ dur: Double = 3.6) { guard !frozen else { return }; stage.say(Lines.all[k] != nil ? Lines.pick(k) : k, duration: dur) }
    private func chat(_ k: String, _ p: Double = 0.35) {
        guard cat.now >= chatAt, Double.random(in: 0...1) <= p else { return }
        chatAt = cat.now + .random(in: 70...150); say(k)
    }
    private func chatter() -> String {
        let h = Calendar.current.component(.hour, from: Date())
        if h < 5 { return "night" }
        if Date().timeIntervalSince(started) > 25 * 60 && Double.random(in: 0...1) < 0.3 { return "long" }
        if L.surf[cat.lv].side != .floor && Double.random(in: 0...1) < 0.35 { return "book" }
        return Double.random(in: 0...1) < 0.4 ? "aris" : "gen"
    }
    func greet() {
        let h = Calendar.current.component(.hour, from: Date())
        say(h < 5 ? "nightHi" : h < 7 ? "dawn" : h < 11 ? "morning" : h < 14 ? "noon" : h < 18 ? "afternoon" : h < 22 ? "evening" : "nightHi", 4.2)
        chatAt = cat.now + 60
    }
    func welcomeBack() { say(Calendar.current.component(.hour, from: Date()) < 5 ? "nightHi" : "back") }

    // MARK: động tác

    private func pause(_ s: Double) async throws { try await Task.sleep(nanoseconds: UInt64(max(0, s) * 1e9)) }

    func seq(_ names: [String], md: Double = 0.36) async throws {
        for nm in names {
            try Task.checkCancellation()
            let f = Flag()
            cat.play(nm, md: md) { f.on = true }
            while !f.on { try await Task.sleep(nanoseconds: 16_000_000) }
            if nm == "turn" { cat.leave(flip: true) }
        }
    }
    private func upSeq() -> [String] {
        let p = cat.name
        if Cat.SITS.contains(p) { return ["s2st"] }
        if Cat.LIES.contains(p) { return ["l2st"] }
        if Cat.NAPS.contains(p) { return ["wake"] }
        return []
    }
    private func toSit() -> [String] { Cat.SITS.contains(cat.name) ? [] : upSeq() + ["st2s"] }
    private func standUp() -> [String] { var p = upSeq(); if p.isEmpty && !Cat.STANDS.contains(cat.name) { p.append("s2st") }; return p }

    func walkTo(_ target: Double) async throws {
        let S = L.surf[cat.lv], x = min(max(target, S.lo), S.hi), dx = x - cat.x
        if abs(dx) < 30 { return }
        let need: Double = dx > 0 ? 1 : -1
        var pre = upSeq()
        if need != cat.face { if pre.isEmpty && !Cat.STANDS.contains(cat.name) { pre.append("s2st") }; pre.append("turn") }
        try await seq(pre)
        cat.play("walk", md: 0.32)
        try await pause(0.33)
        cat.walk = Cat.Walk(to: x)
        while cat.walk != nil { try await Task.sleep(nanoseconds: 16_000_000) }
    }
    private func faceTo(_ d: Double) async throws { if cat.face != d { try await seq(standUp() + ["turn"]) } }

    private func foldJump() {
        guard let J = cat.jmp else { return }
        cat.x += cat.jx; cat.lv = J.to; cat.jx = 0; cat.jy = 0; cat.jmp = nil
    }

    func hop(_ B: Int) async throws {
        let A = cat.lv, (x0, x1) = L.hopPoints(A, B), dir: Double = x1 > x0 ? 1 : -1
        try await walkTo(x0)
        try await faceTo(dir)
        guard let F = cat.store["vjump"] else { return }
        let dy = L.surf[B].y - L.surf[A].y, txd = Double(F.txAt(F.count - 1) - F.txAt(12)) * dir
        cat.jmp = Cat.Jump(f0: 74, f1: 92, air: 0.5 + abs(dy) / 2200, dx: x1 - cat.x - txd, dy: dy, arc: dy < 0 ? 90 : 50, to: B)
        do { try await seq(["jump"], md: 0.32) } catch { foldJump(); throw error }
        foldJump()
    }
    func goTo(_ lv: Int, _ x: Double?) async throws {
        var a = cat.lv
        while a != lv { a += lv > a ? 1 : -1; try await hop(a) }
        if let x { try await walkTo(x) }
        try await seq(toSit()); cat.hold("sit")
    }

    // MARK: hành vi thong thả ("đủng đỉnh")

    private func next() -> String {
        let h = Calendar.current.component(.hour, from: Date()), night = h >= 23 || h < 6
        var W: [(String, Double)] = [("rest", 3), ("groom", 2), ("look", 1.6), ("lick", 0.8), ("loaf", 1.6), ("nap", night || !stage.lampOn ? 4 : 1.1),
                                     ("stretch", 0.9), ("meow", 0.35), ("roll", 0.3), ("wander", 2), ("climb", cat.lv == 0 ? 3.2 : 2.4)]
        W = W.filter { k, _ in
            switch k {
            case "groom": return cat.has("gpaw", "gbody")
            case "look": return cat.has("look")
            case "lick": return cat.has("lick")
            case "loaf": return cat.has("loafIn")
            case "nap": return cat.has("l2c", "s2l", "sleep", "wake")
            case "stretch": return cat.has("stretch")
            case "meow": return cat.has("meow")
            case "roll": return cat.has("roll")
            default: return true
            }
        }
        var t = W.reduce(0) { $0 + $1.1 } * Double.random(in: 0..<1)
        for (k, w) in W { t -= w; if t <= 0 { return k } }
        return "rest"
    }

    private func behave(_ k: String) async throws {
        switch k {
        case "groom":
            try await seq(toSit()); chat("groom", 0.25); try await seq([Double.random(in: 0...1) < 0.65 ? "gpaw" : "gbody"]); cat.hold("sit")
        case "look":
            try await seq(toSit()); chat("look", 0.25); try await seq(["look"]); cat.hold("sit")
        case "lick":
            try await seq(toSit() + ["lick"]); cat.hold("sit")
        case "loaf":
            if !Cat.LIES.contains(cat.name) { try await seq(toSit() + ["loafIn"]) }
            cat.hold("loafH"); chat("loaf", 0.2); try await pause(.random(in: 18...45))
        case "nap":
            try await nap()
        case "stretch":
            try await seq(standUp() + ["stretch", "st2s"]); cat.hold("sit"); chat("stretch", 0.2)
        case "meow":
            try await seq(standUp()); chat("meow", 0.6); try await seq(["meow", "st2s"]); cat.hold("sit")
        case "roll":
            try await seq(toSit() + ["roll"]); cat.hold("sit"); chat("roll", 0.4)
        case "wander":
            let S = L.surf[cat.lv]
            if S.hi - S.lo < 80 { try await behave("rest"); return }
            try await walkTo(.random(in: S.lo...S.hi)); try await seq(["st2s"]); cat.hold("sit")
        case "climb":
            let up = cat.lv < L.surf.count - 1, dn = cat.lv > 0
            guard up || dn else { return }
            chat("climb", 0.15)
            try await hop(up && (!dn || Double.random(in: 0...1) < 0.55) ? cat.lv + 1 : cat.lv - 1)
            try await seq(toSit()); cat.hold("sit")
            if cat.lv == L.surf.count - 1 { chat("top", 0.5) } else if cat.lv == 0 { chat("floor", 0.4) }
        default:
            try await seq(toSit()); cat.hold("sit"); chat(chatter(), 0.3); try await pause(.random(in: 6...14))
        }
    }

    func nap() async throws {
        let curl = Bool.random()
        chat("nap", 0.3)
        try await seq(standUp() + [curl ? "l2c" : "s2l"])
        cat.hold(curl ? "vcurl" : "vlie"); try await pause(.random(in: 8...16))
        cat.hold("sleep", md: 1.4); try await pause(.random(in: 40...110))
        try await seq(["wake", "st2s"]); cat.hold("sit"); chat("stretch", 0.2)
    }

    // MARK: chạm

    /// chọc liên tục: lần 1–2 cáu nhẹ · lần 3 quất đuôi · lần 4 bỏ sang kệ khác rồi dỗi. Thỉnh thoảng lờ luôn (mèo độc lập)
    func tapCat() {
        guard cat.jmp == nil, !frozen else { return }
        let t = cat.now
        if t < sulkUntil { say("ignore"); return }
        pokeN = t - pokeAt < 20 ? pokeN + 1 : 1; pokeAt = t
        if Cat.NAPS.contains(cat.name) || Cat.LIES.contains(cat.name) {
            say("wake"); command { [self] in try await seq(["wake", "st2s"]); cat.hold("sit") }; return
        }
        if pokeN >= 4 {
            pokeN = 0; sulkUntil = t + 15; say("enough")
            let go = cat.lv < L.surf.count - 1 ? cat.lv + 1 : cat.lv - 1
            command { [self] in if cat.has("annoy") { try await seq(standUp() + ["annoy"]) }; try await hop(go); try await seq(toSit()); cat.hold("sit") }
            return
        }
        if pokeN == 3 && cat.has("annoy") { say("poke2"); command { [self] in try await seq(standUp() + ["annoy", "st2s"]); cat.hold("sit") }; return }
        if pokeN == 1 && Double.random(in: 0...1) < 0.2 { say("ignore"); return }
        say(pokeN == 2 ? "poke2" : "poke")
        let pool = Cat.STANDS.contains(cat.name) ? ["meow", "swat", "meow"] : ["startle", "look", "gpaw", "startle", "roll"]
        let k = pool.filter { cat.has($0) }.randomElement() ?? "startle"
        command { [self] in
            if ["startle", "roll", "look", "gpaw"].contains(k) { try await seq(toSit() + [k]) } else { try await seq(standUp() + [k, "st2s"]) }
            cat.hold("sit")
        }
    }

    func tapSurface(_ S: Surface, x: Double) {
        guard cat.jmp == nil, !frozen else { return }
        if Double.random(in: 0...1) < 0.25 {      // không phải lúc nào cũng nghe lời
            say("refuse")
            if !Cat.NAPS.contains(cat.name) { command { [self] in try await seq(toSit() + ["look"]); cat.hold("sit") } }
            return
        }
        let tx = min(max(x, S.lo), S.hi)
        if S.i != cat.lv || abs(tx - cat.x) > 60 { say("go", 2.6) }
        command { [self] in try await goTo(S.i, tx) }
    }

    func lampChanged(on: Bool) {
        if !on && !Cat.NAPS.contains(cat.name) { say("lampOff"); if Bool.random() { command { [self] in try await nap() } } }
        else if on && Cat.NAPS.contains(cat.name) { say("lampOn"); command { [self] in try await seq(["wake", "st2s"]); cat.hold("sit") } }
    }

    func afterLive() { say("live") }
}
