import SwiftUI
import UIKit

/// Trạng thái phần giao diện (nút kính, bảng Live Photo) – cảnh + na do NaSceneView lo.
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
    @Published var toast: String?
    @Published var showSettings = false
    private var toastTask: Task<Void, Never>?

    /// thông báo nhỏ ở góc (vd: con sen đã dọn đồ)
    func showToast(_ t: String) {
        Haptics.selection()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { toast = t }
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.4)) { self?.toast = nil }
        }
    }

    weak var scene: NaSceneView?
    private var hideTask: Task<Void, Never>?

    var isDark: Bool { theme != "light" }

    /// hiện nút một lúc rồi tự ẩn → màn hình như hình nền
    func pokeChrome() {
        withAnimation(.smooth(duration: 0.35)) { chrome = true }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_600_000_000)
            guard !Task.isCancelled, let self, !self.showLive, !self.showSettings else { return }
            withAnimation(.smooth(duration: 0.45)) { self.chrome = false }
        }
    }

    func toggleTheme(from point: CGPoint) {
        let next = isDark ? "light" : "dark"
        Haptics.selection()
        scene?.setTheme(dark: next == "dark", from: point)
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
        guard let scene, live != .working else { return }
        Haptics.tap(0.6)
        withAnimation(.smooth) { live = .working; progress = 0 }
        Task { @MainActor in
            do {
                try await scene.exportLive(action) { p in
                    withAnimation(.linear(duration: 0.12)) { self.progress = p }
                }
                withAnimation(.smooth) { self.progress = 1; self.live = .done; self.doneTick += 1 }
                Haptics.success()
            } catch {
                withAnimation(.smooth) { self.live = .failed(error.localizedDescription) }
                Haptics.error()
            }
        }
    }

    /// quay lại app: đi lâu thì na hỏi thăm (cà khịa)
    private var leftAt: Date?
    func phaseChanged(active: Bool) {
        scene?.setActive(active)
        if !active { leftAt = Date(); return }
        if let t = leftAt, Date().timeIntervalSince(t) > 600 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in self?.scene?.brain.welcomeBack() } }
        leftAt = nil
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
