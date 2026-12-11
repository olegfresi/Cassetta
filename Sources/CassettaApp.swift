import SwiftUI

/// Application entry point. Owns the two long-lived services and injects them into the view tree.
@main
struct MusicCloneApp: App {
    @StateObject private var library = LibraryService()
    @StateObject private var player = PlayerService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(player)
                .preferredColorScheme(.dark)
        }
    }
}
