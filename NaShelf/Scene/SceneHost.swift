import SwiftUI

/// Đưa cảnh Core Animation vào SwiftUI
struct SceneHost: UIViewRepresentable {
    let model: NaModel

    func makeUIView(context: Context) -> NaSceneView {
        let v = NaSceneView(frame: .zero)
        v.setTheme(dark: model.isDark, from: nil)
        v.onTapEmpty = { [weak model] in model?.pokeChrome() }
        v.onToast = { [weak model] t in model?.showToast(t) }
        v.onHaptic = { k in
            switch k {
            case "land": Haptics.land()
            case "lamp": Haptics.lamp()
            default: Haptics.tap()
            }
        }
        model.scene = v
        return v
    }

    func updateUIView(_ v: NaSceneView, context: Context) {}
}
