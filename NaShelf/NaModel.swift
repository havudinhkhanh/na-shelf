import SwiftUI
import WebKit
import UIKit

/// Trạng thái phần native (nút kính, bảng Live Photo) – web chỉ lo cảnh + na.
@MainActor
final class NaModel: ObservableObject {
    enum Live: Equatable { case idle, working, done, failed(String) }

    @Published var theme: String = UserDefaults.standard.string(forKey: "theme")
        ?? (UITraitCollection.current.userInterfaceStyle == .light ? "light" : "dark")
    @Published var chrome = true
    @Published var showLive = false
    @Published var live: Live = .idle
    @Published var progress: Double = 0
    @Published var doneTick = 0

    weak var web: WKWebView?
    private var hideTask: Task<Void, Never>?

    var isDark: Bool { theme != "light" }

    /// hiện nút một lúc rồi tự ẩn → màn hình như hình nền
    func pokeChrome() {
        withAnimation(.smooth(duration: 0.35)) { chrome = true }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_600_000_000)
            guard !Task.isCancelled, let self, !self.showLive else { return }
            withAnimation(.smooth(duration: 0.45)) { self.chrome = false }
        }
    }

    func toggleTheme(from point: CGPoint) {
        let next = isDark ? "light" : "dark"
        Haptics.selection()
        web?.evaluateJavaScript("NaScene.setTheme('\(next)', true, {x: \(Int(point.x)), y: \(Int(point.y))})")
        // nút đổi màu cùng nhịp vòng lan của cảnh
        withAnimation(.easeInOut(duration: 0.6)) { theme = next }
        UserDefaults.standard.set(next, forKey: "theme")
        pokeChrome()
    }

    func openLive() {
        Haptics.tap(0.5)
        live = .idle; progress = 0
        hideTask?.cancel()
        showLive = true
    }

    func makeLive(_ action: String) {
        guard let web, live != .working else { return }
        Haptics.tap(0.6)
        withAnimation(.smooth) { live = .working; progress = 0 }
        web.callAsyncJavaScript("return await NaScene.liveToNative(action)", arguments: ["action": action], in: nil, in: .page) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                switch result {
                case .success(let v) where (v as? String) == "ok":
                    withAnimation(.smooth) { self.progress = 1; self.live = .done; self.doneTick += 1 }
                    Haptics.success()
                case .success(let v):
                    withAnimation(.smooth) { self.live = .failed((v as? String) ?? "Không lưu được") }
                    Haptics.error()
                case .failure(let e):
                    withAnimation(.smooth) { self.live = .failed(e.localizedDescription) }
                    Haptics.error()
                }
            }
        }
    }

    /// khung thứ i / n đã dựng xong (0…0,9) · phần còn lại là ghép video + lưu
    func frameDone(_ i: Int, of n: Int) {
        let p = 0.9 * Double(i + 1) / Double(max(1, n))
        withAnimation(.linear(duration: 0.12)) { progress = p }
    }
}

enum Haptics {
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let sel = UISelectionFeedbackGenerator()
    private static let note = UINotificationFeedbackGenerator()

    static func tap(_ i: CGFloat = 0.7) { soft.impactOccurred(intensity: i) }
    static func land() { light.impactOccurred(intensity: 0.55) }
    static func lamp() { rigid.impactOccurred(intensity: 0.6) }
    static func selection() { sel.selectionChanged() }
    static func success() { note.notificationOccurred(.success) }
    static func error() { note.notificationOccurred(.error) }
}
