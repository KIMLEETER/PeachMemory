import SwiftUI

@main
struct PeachMemoryApp: App {
    @StateObject private var store = StudyLibraryStore()
    @StateObject private var quizRunner = QuizRunner()
    @StateObject private var guideCenter = GuideCenter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(quizRunner)
                .environmentObject(guideCenter)
                .frame(minWidth: 1180, minHeight: 760)
                .preferredColorScheme(store.settings.appearance.preferredColorScheme)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
    }
}
