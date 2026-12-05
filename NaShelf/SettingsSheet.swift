import SwiftUI

/// Cài đặt: tên con sen, na hoạt động / nói bao nhiêu, Giáng sinh, thời tiết, nghịch đồ
struct SettingsSheet: View {
    @ObservedObject private var cfg = NaSettings.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("ông Khánh", text: $cfg.owner)
                        .textInputAutocapitalization(.never)
                } header: { Text("Con sen") } footer: { Text("na gọi người dọn đồ bằng tên này.") }

                Section("na") {
                    Picker("Hoạt động", selection: $cfg.activity) {
                        Text("Lười").tag(0); Text("Vừa").tag(1); Text("Năng động").tag(2)
                    }
                    Picker("Nói", selection: $cfg.talk) {
                        Text("Khi bị chọc").tag(0); Text("Thỉnh thoảng").tag(1); Text("Nhiều").tag(2)
                    }
                    Toggle("Khều đồ cho rơi", isOn: $cfg.mischief)
                }

                Section {
                    Picker("Giáng sinh", selection: $cfg.xmas) {
                        Text("Tự động").tag(0); Text("Bật").tag(1); Text("Tắt").tag(2)
                    }
                    Toggle("Thời tiết thật ngoài cửa sổ", isOn: $cfg.weather)
                } header: { Text("Không khí") } footer: { Text("Giáng sinh tự bật từ 1/12 đến 6/1: tuyết, nón Noel, cây thông, đèn màu. Thời tiết lấy theo vị trí của bạn (Open-Meteo).") }
            }
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong", systemImage: "checkmark") { dismiss() }
                }
            }
        }
    }
}

/// thông báo nhỏ ở góc trên
struct ToastView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 14).padding(.vertical, 9)
            .modifier(ToastBackground())
            .accessibilityAddTraits(.updatesFrequently)
    }
}

private struct ToastBackground: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content.background(.ultraThinMaterial, in: Capsule())
        }
    }
}
