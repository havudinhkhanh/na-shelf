import SwiftUI

struct ContentView: View {
    @StateObject private var model = NaModel()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // lớp nội dung: cảnh kệ sách + na (canvas)
            SceneHost(model: model)
                .ignoresSafeArea()

            // lớp chức năng: 2 nút nổi, tự ẩn
            ChromeButtons(model: model)
                .padding(.top, 6)
                .padding(.trailing, 16)
        }
        .background(Color("LaunchBG").ignoresSafeArea())
        .preferredColorScheme(model.isDark ? .dark : .light)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .overlay(alignment: .topLeading) {
            if let t = model.toast {
                ToastView(text: t)
                    .padding(.leading, 16).padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $model.showSettings, onDismiss: { model.scene?.settingsChanged(); model.pokeChrome() }) {
            SettingsSheet()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $model.showLive, onDismiss: { model.pokeChrome() }) {
            LiveSheet(model: model)
                .presentationDetents([.height(430)])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
                .interactiveDismissDisabled(model.live == .working)
        }
        .onAppear { model.pokeChrome() }
        .onChange(of: phase) { _, p in model.phaseChanged(active: p == .active) }
    }
}

// MARK: - Nút nổi (Liquid Glass trên iOS 26+, vật liệu mờ trên iOS 17–25)

struct ChromeButtons: View {
    @ObservedObject var model: NaModel
    @Namespace private var ns

    var body: some View {
        GeometryReader { geo in
            // tâm nút đổi nền (toạ độ màn hình) → vòng lan đổi nền bắt đầu đúng chỗ ngón tay
            let themeCenter = CGPoint(x: geo.frame(in: .global).maxX - 44 - 10 - 22, y: geo.frame(in: .global).minY + 22)
            HStack { Spacer(minLength: 0); buttons(themeCenter: themeCenter) }
        }
        .frame(height: 56)
    }

    @ViewBuilder
    private func buttons(themeCenter: CGPoint) -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    if model.chrome {
                        gearButton
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .glassEffectID("gear", in: ns)
                            .glassEffectTransition(.materialize)
                        themeButton(themeCenter)
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .glassEffectID("theme", in: ns)
                            .glassEffectTransition(.materialize)
                        liveButton
                            .buttonStyle(.glass)
                            .buttonBorderShape(.circle)
                            .glassEffectID("live", in: ns)
                            .glassEffectTransition(.materialize)
                    }
                }
            }
        } else {
            HStack(spacing: 10) {
                if model.chrome {
                    gearButton.buttonStyle(LegacyCircleStyle())
                    themeButton(themeCenter).buttonStyle(LegacyCircleStyle())
                    liveButton.buttonStyle(LegacyCircleStyle())
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .topTrailing)))
        }
    }

    private func themeButton(_ center: CGPoint) -> some View {
        Button { model.toggleTheme(from: center) } label: {
            Image(systemName: model.isDark ? "moon.stars.fill" : "sun.max.fill")
                .font(.system(size: 17, weight: .semibold))
                .contentTransition(.symbolEffect(.replace.downUp))
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(model.isDark ? "Chuyển nền trắng" : "Chuyển nền đen")
    }

    private var gearButton: some View {
        Button { Haptics.tap(0.5); model.showSettings = true } label: {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Cài đặt")
    }

    private var liveButton: some View {
        Button { model.openLive() } label: {
            Image(systemName: "livephoto")
                .font(.system(size: 18, weight: .semibold))
                .symbolEffect(.pulse, options: .repeat(2), value: model.chrome)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Lưu làm hình nền Live Photo")
    }
}

/// iOS 17–25: nút tròn vật liệu mờ, nhún nhẹ khi bấm
struct LegacyCircleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .background(.ultraThinMaterial, in: Circle())
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Bảng lưu Live Photo

struct LiveSheet: View {
    @ObservedObject var model: NaModel
    @Environment(\.openURL) private var openURL

    private struct LiveAction: Identifiable { let id: String, label: String, symbol: String }
    private let actions: [LiveAction] = [
        .init(id: "tail", label: "Ngồi vẫy đuôi", symbol: "pawprint.fill"), .init(id: "groom", label: "Liếm chân", symbol: "drop.fill"),
        .init(id: "look", label: "Ngước nhìn", symbol: "eye.fill"), .init(id: "yawn", label: "Ngáp, vươn vai", symbol: "sunrise.fill"),
        .init(id: "loaf", label: "Nằm thở", symbol: "wind"), .init(id: "sleep", label: "Ngủ say", symbol: "moon.zzz.fill"),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                switch model.live {
                case .idle: picker.transition(.opacity.combined(with: .move(edge: .leading)))
                case .working: working.transition(.opacity.combined(with: .scale(scale: 0.96)))
                case .done: done.transition(.opacity.combined(with: .scale(scale: 0.96)))
                case .failed(let msg): failed(msg).transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.4), value: model.live)
            .padding(.horizontal, 20)
            .navigationTitle("Lưu làm hình nền")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Đóng", systemImage: "xmark") { model.showLive = false }
                        .disabled(model.live == .working)
                }
            }
        }
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Chọn động tác. na được lưu thành Live Photo trong Ảnh.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(actions) { a in
                    Button { model.makeLive(a.id) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: a.symbol)
                                .font(.system(size: 17, weight: .semibold))
                                .frame(width: 22)
                            Text(a.label).font(.body.weight(.medium))
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 56)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressScale())
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
    }

    private var working: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 0)
            ZStack {
                Circle().stroke(Color.primary.opacity(0.1), lineWidth: 6)
                Circle().trim(from: 0, to: model.progress)
                    .stroke(Color(red: 0.78, green: 0.63, blue: 0.39), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int((model.progress * 100).rounded()))%")
                    .font(.system(.title2, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: model.progress))
            }
            .frame(width: 96, height: 96)
            Text(model.progress < 0.9 ? "Đang dựng từng khung hình…" : "Đang ghép Live Photo…")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    private var done: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 58, weight: .regular))
                .foregroundStyle(Color(red: 0.78, green: 0.63, blue: 0.39))
                .symbolEffect(.bounce, value: model.doneTick)
            Text("Đã lưu vào Ảnh").font(.title3.weight(.semibold))
            Text("Cài đặt › Hình nền › Thêm hình nền mới › Ảnh › chọn ảnh na vừa lưu. Bật Live Photo ở góc dưới.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                Button("Làm thêm") { withAnimation(.smooth) { model.live = .idle } }
                    .modifier(GlassOrBordered(prominent: false))
                Button("Mở Ảnh") { if let u = URL(string: "photos-redirect://") { openURL(u) } }
                    .modifier(GlassOrBordered(prominent: true))
            }
            .controlSize(.large)
            .padding(.top, 4)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    private func failed(_ msg: String) -> some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 44)).foregroundStyle(.orange)
            Text("Chưa lưu được").font(.headline)
            Text(msg).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Thử lại") { withAnimation(.smooth) { model.live = .idle } }
                .modifier(GlassOrBordered(prominent: true))
                .controlSize(.large)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }
}

/// thẻ chọn: nhún khi chạm
struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

/// nút kính (iOS 26+) hoặc nút viền thường (iOS 17–25)
struct GlassOrBordered: ViewModifier {
    let prominent: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if prominent { content.buttonStyle(.glassProminent) } else { content.buttonStyle(.glass) }
        } else {
            if prominent { content.buttonStyle(.borderedProminent) } else { content.buttonStyle(.bordered) }
        }
    }
}
