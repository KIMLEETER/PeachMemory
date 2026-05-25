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
                #if os(macOS)
                .frame(minWidth: 820, minHeight: 620)
                #endif
                .preferredColorScheme(store.settings.appearance.preferredColorScheme)
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        #endif
    }
}
