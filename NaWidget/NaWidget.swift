import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Dáng của na (ảnh dựng sẵn từ cùng bộ khung video – tools/render_assets.py)

enum NaPose: String, CaseIterable {
    case sit, look, groom, loaf, lie, sleep, stretch, meow, stand

    var vi: String {
        switch self {
        case .sit: return "ngồi ngắm"
        case .look: return "ngước nhìn"
        case .groom: return "liếm chân"
        case .loaf: return "nằm bánh mì"
        case .lie: return "nằm duỗi"
        case .sleep: return "ngủ say"
        case .stretch: return "vươn vai"
        case .meow: return "kêu meo"
        case .stand: return "đứng chờ"
        }
    }

    /// câu đanh đá theo dáng (na kiêu, nói cộc)
    var lines: [String] {
        switch self {
        case .sit: return ["Nhìn gì", "Kệ này của na", "Ngồi canh sách. Đừng hỏi", "Sang là biết ngồi yên"]
        case .look: return ["Có con gì trên kia", "Không phải việc của anh", "Nghe thấy gì đó. Anh thì không"]
        case .groom: return ["Đang làm đẹp. Đừng nhìn", "Tắm mèo là việc riêng"]
        case .loaf: return ["Nằm thế này là sang", "Ổ bánh mì này không ăn được"]
        case .lie: return ["Đừng làm phiền", "Nghỉ. Có lý do"]
        case .sleep: return ["Đang ngủ. Cấm gọi", "Năm phút nữa", "Ngủ cũng là kỹ năng"]
        case .stretch: return ["Ngủ đủ rồi", "Vươn vai rồi đi tuần"]
        case .meow: return ["Meo. Dịch: đói", "Meo. Không phải chào anh"]
        case .stand: return ["Đi tuần. Tránh đường", "Đứng đây vì thích"]
        }
    }
}

/// Trạng thái widget nằm ngay trong widget (không cần App Group → ký bằng Apple ID miễn phí vẫn chạy).
enum NaStore {
    static let d = UserDefaults.standard
    static let slotMinutes = 20

    static func pose(at date: Date) -> NaPose {
        if let until = d.object(forKey: "until") as? Date, until > date,
           let p = NaPose(rawValue: d.string(forKey: "pose") ?? "") { return p }
        return scheduled(date)
    }

    /// na sống theo giờ: đêm ngủ, sáng vươn vai, trưa nằm, chiều ngồi ngắm…
    static func scheduled(_ date: Date) -> NaPose {
        let c = Calendar.current
        let h = c.component(.hour, from: date), m = c.component(.minute, from: date)
        let slot = (h * 60 + m) / slotMinutes
        let day: [NaPose]
        switch h {
        case 23, 0..<6: day = [.sleep, .sleep, .lie]
        case 6..<9: day = [.stretch, .sit, .groom, .look]
        case 12..<15: day = [.loaf, .lie, .sleep, .loaf]
        case 21..<23: day = [.loaf, .groom, .lie]
        default: day = [.sit, .look, .groom, .loaf, .stand, .sit]
        }
        return day[slot % day.count]
    }

    static let petLines = ["Gì", "Bỏ tay ra", "Ai cho sờ", "Chọc nữa là tính phí", "Rảnh ghê ha", "Hừ", "Muốn cưng nựng thì đi nuôi chó", "na cào đấy", "Lại nữa hả"]

    static func line(at date: Date) -> String {
        if let until = d.object(forKey: "until") as? Date, until > date, let l = d.string(forKey: "line") { return l }
        let p = scheduled(date), slot = Int(date.timeIntervalSince1970) / (slotMinutes * 60)
        return p.lines[slot % p.lines.count]
    }

    /// chạm widget = vuốt ve na → na đổi dáng, giữ 15 phút rồi về nếp cũ
    static func pet() {
        let cur = pose(at: .now)
        let next: NaPose
        switch cur {
        case .sleep, .lie: next = [.look, .stretch, .loaf].randomElement()!
        case .loaf: next = [.meow, .groom].randomElement()!
        default: next = [.loaf, .meow, .look, .groom, .lie].filter { $0 != cur }.randomElement()!
        }
        d.set(next.rawValue, forKey: "pose")
        d.set(petLines.randomElement()!, forKey: "line")
        d.set(Date().addingTimeInterval(15 * 60), forKey: "until")
    }
}

struct PetNaIntent: AppIntent {
    static var title: LocalizedStringResource = "Vuốt ve na"
    static var description = IntentDescription("Chạm để na đổi dáng.")
    func perform() async throws -> some IntentResult {
        NaStore.pet()
        return .result()
    }
}

// MARK: - Dòng thời gian

struct NaEntry: TimelineEntry {
    let date: Date
    let pose: NaPose
    var line: String = ""

    static func at(_ d: Date) -> NaEntry { NaEntry(date: d, pose: NaStore.pose(at: d), line: NaStore.line(at: d)) }
}

struct NaProvider: TimelineProvider {
    func placeholder(in context: Context) -> NaEntry { NaEntry(date: .now, pose: .sit) }

    func getSnapshot(in context: Context, completion: @escaping (NaEntry) -> Void) {
        completion(context.isPreview ? NaEntry(date: .now, pose: .sit, line: "Kệ này của na") : .at(.now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NaEntry>) -> Void) {
        let now = Date(), cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        comps.minute = ((comps.minute ?? 0) / NaStore.slotMinutes) * NaStore.slotMinutes
        let base = cal.date(from: comps) ?? now
        var entries = [NaEntry.at(now)]
        if let until = NaStore.d.object(forKey: "until") as? Date, until > now {
            entries.append(.at(until.addingTimeInterval(1)))
        }
        for k in 1...36 {
            let t = base.addingTimeInterval(TimeInterval(k * NaStore.slotMinutes * 60))
            if t > now { entries.append(.at(t)) }
        }
        entries.sort { $0.date < $1.date }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

// MARK: - Giao diện

struct NaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let entry: NaEntry

    private var bg: Color {
        scheme == .dark ? Color(red: 0.051, green: 0.051, blue: 0.055) : Color(red: 0.984, green: 0.980, blue: 0.969)
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("na · \(entry.pose.vi)")
                .containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            Button(intent: PetNaIntent()) {
                ZStack {
                    AccessoryWidgetBackground()
                    Image("maskc_\(entry.pose.rawValue)").resizable().scaledToFit().padding(4)
                        .id(entry.pose).transition(.opacity)
                }
            }
            .buttonStyle(.plain)
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            Button(intent: PetNaIntent()) {
                Image("mask_\(entry.pose.rawValue)").resizable().scaledToFit()
                    .id(entry.pose).transition(.opacity)
            }
            .buttonStyle(.plain)
            .containerBackground(.clear, for: .widget)
        default:
            let size = family == .systemSmall ? "s" : family == .systemMedium ? "m" : "l"
            Button(intent: PetNaIntent()) {
                ZStack(alignment: .topLeading) {
                    Image("w_\(size)_\(entry.pose.rawValue)_\(scheme == .dark ? "d" : "l")")
                        .resizable()
                        .scaledToFill()
                        .id(entry.pose)
                        .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    if !entry.line.isEmpty {
                        Text(entry.line)
                            .font(.system(size: family == .systemSmall ? 12 : 13.5, weight: .medium))
                            .foregroundStyle(scheme == .dark ? Color(red: 0.93, green: 0.91, blue: 0.86) : Color(red: 0.11, green: 0.11, blue: 0.12))
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(family == .systemSmall ? 10 : 14)
                            .lineLimit(2)
                            .id(entry.line)
                            .transition(.opacity)
                    }
                }
            }
            .buttonStyle(.plain)
            .containerBackground(for: .widget) { bg }
        }
    }
}

struct NaWidget: Widget {
    let kind = "NaWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NaProvider()) { entry in
            NaWidgetView(entry: entry)
        }
        .configurationDisplayName("na trên kệ sách")
        .description("na sống theo giờ của bạn. Chạm để vuốt ve.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

@main
struct NaWidgets: WidgetBundle {
    var body: some Widget { NaWidget() }
}
