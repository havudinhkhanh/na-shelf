import Foundation
import Combine

/// Tuỳ chỉnh của app (lưu trong máy) – app vui chơi, không có gói trả phí
@MainActor
final class NaSettings: ObservableObject {
    static let shared = NaSettings()
    private let d = UserDefaults.standard

    /// tên "con sen" – na gọi người dọn đồ bằng tên này
    @Published var owner: String { didSet { d.set(owner, forKey: "owner") } }
    /// 0 lười · 1 vừa · 2 năng động
    @Published var activity: Int { didSet { d.set(activity, forKey: "activity") } }
    /// 0 chỉ khi bị chọc · 1 thỉnh thoảng · 2 nói nhiều
    @Published var talk: Int { didSet { d.set(talk, forKey: "talk") } }
    /// 0 tự động (1/12 – 6/1) · 1 bật · 2 tắt
    @Published var xmas: Int { didSet { d.set(xmas, forKey: "xmas") } }
    @Published var weather: Bool { didSet { d.set(weather, forKey: "weather") } }
    /// na khều đồ cho rơi
    @Published var mischief: Bool { didSet { d.set(mischief, forKey: "mischief") } }

    private init() {
        owner = d.string(forKey: "owner") ?? "ông Khánh"
        activity = d.object(forKey: "activity") as? Int ?? 1
        talk = d.object(forKey: "talk") as? Int ?? 1
        xmas = d.object(forKey: "xmas") as? Int ?? 0
        weather = d.object(forKey: "weather") as? Bool ?? true
        mischief = d.object(forKey: "mischief") as? Bool ?? true
    }

    var ownerName: String { let t = owner.trimmingCharacters(in: .whitespaces); return t.isEmpty ? "sen" : t }

    var xmasOn: Bool {
        switch xmas {
        case 1: return true
        case 2: return false
        default:
            let c = Calendar.current.dateComponents([.month, .day], from: Date())
            return c.month == 12 || (c.month == 1 && (c.day ?? 0) <= 6)
        }
    }

    /// nhịp nghỉ giữa các việc (lười nghỉ lâu, năng động nghỉ ngắn)
    var pauseScale: Double { [1.8, 1, 0.5][max(0, min(2, activity))] }
    /// độ ham đi lại / leo trèo / nghịch
    var moveScale: Double { [0.5, 1, 1.8][max(0, min(2, activity))] }
}
