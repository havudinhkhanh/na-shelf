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
}

struct NaProvider: TimelineProvider {
    func placeholder(in context: Context) -> NaEntry { NaEntry(date: .now, pose: .sit) }

    func getSnapshot(in context: Context, completion: @escaping (NaEntry) -> Void) {
        completion(NaEntry(date: .now, pose: context.isPreview ? .sit : NaStore.pose(at: .now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NaEntry>) -> Void) {
        let now = Date(), cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        comps.minute = ((comps.minute ?? 0) / NaStore.slotMinutes) * NaStore.slotMinutes
        let base = cal.date(from: comps) ?? now
        var entries = [NaEntry(date: now, pose: NaStore.pose(at: now))]
        if let until = NaStore.d.object(forKey: "until") as? Date, until > now {
            entries.append(NaEntry(date: until, pose: NaStore.scheduled(until)))
        }
        for k in 1...36 {
            let t = base.addingTimeInterval(TimeInterval(k * NaStore.slotMinutes * 60))
            if t > now { entries.append(NaEntry(date: t, pose: NaStore.pose(at: t))) }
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
                Image("w_\(size)_\(entry.pose.rawValue)_\(scheme == .dark ? "d" : "l")")
                    .resizable()
                    .scaledToFill()
                    .id(entry.pose)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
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
