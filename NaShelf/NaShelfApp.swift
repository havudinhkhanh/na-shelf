import SwiftUI
import WidgetKit

@main
struct NaShelfApp: App {
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            SceneWebView()
                .ignoresSafeArea()
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
                .background(Color("LaunchBG").ignoresSafeArea())
        }
        .onChange(of: phase) { _, p in
            // mở / rời app → cho widget cập nhật dáng của na
            if p == .background { WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}
