import SwiftUI
internal import MediaPlayer

/// Switches between the permission screen and the main tab bar.
struct RootView: View {
    @EnvironmentObject private var library: LibraryService

    var body: some View {
        Group {
            if library.authorization == .authorized {
                MainTabView()
            } else {
                PermissionView()
            }
        }
        .tint(Theme.accent)
    }
}

/// Explains why the media library is needed and requests access.
struct PermissionView: View {
    @EnvironmentObject private var library: LibraryService

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "music.note.list").font(.system(size: 64)).foregroundStyle(Theme.accent)
            Text("Accedi alla tua musica").font(.title.bold())
            Text("Serve l'accesso alla libreria dell'app Musica per mostrare le tue playlist e riprodurle.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if library.authorization == .denied || library.authorization == .restricted {
                Button("Apri Impostazioni") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Consenti accesso") { Task { await library.requestAccess() } }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(32)
    }
}

/// Library + equalizer tabs, each with the mini player docked above the tab bar.
struct MainTabView: View {
    var body: some View {
        TabView {
            LibraryView()
                .tabItem { Label("Libreria", systemImage: "books.vertical.fill") }
            NavigationStack {
                EqualizerView()
                    .navigationTitle("Equalizzatore")
                    .safeAreaInset(edge: .bottom) { MiniPlayerView() }
            }
            .tabItem { Label("Equalizzatore", systemImage: "slider.vertical.3") }
        }
    }
}
