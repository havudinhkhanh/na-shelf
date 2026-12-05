import SwiftUI
import WidgetKit

@main
struct NaShelfApp: App {
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: phase) { _, p in
            // rời app → widget cập nhật dáng của na
            if p == .background { WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}
