import SwiftUI

/// Lists every playlist found in the Music app.
struct LibraryView: View {
    @EnvironmentObject private var library: LibraryService

    var body: some View {
        NavigationStack {
            List(library.playlists) { playlist in
                NavigationLink(value: playlist.id) {
                    HStack(spacing: 12) {
                        ArtworkView(image: playlist.artworkImage(size: CGSize(width: 112, height: 112)), size: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(playlist.name).font(.headline)
                            Text("\(playlist.trackCount) brani").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Le tue playlist")
            .navigationDestination(for: UInt64.self) { id in
                if let playlist = library.playlists.first(where: { $0.id == id }) {
                    PlaylistDetailView(playlist: playlist)
                }
            }
            .overlay {
                if library.playlists.isEmpty {
                    ContentUnavailableView("Nessuna playlist", systemImage: "music.note.list",
                                           description: Text("Crea una playlist nell'app Musica per vederla qui."))
                }
            }
            .refreshable { library.loadPlaylists() }
            .safeAreaInset(edge: .bottom) { MiniPlayerView() }
        }
    }
}

/// Track list of a playlist with play / shuffle actions.
struct PlaylistDetailView: View {
    @EnvironmentObject private var player: PlayerService
    let playlist: PlaylistInfo
    @State private var tracks: [Track] = []

    var body: some View {
        List {
            VStack(spacing: 16) {
                ArtworkView(image: playlist.artworkImage(size: CGSize(width: 480, height: 480)),
                            size: 220, cornerRadius: 10)
                HStack(spacing: 12) {
                    Button { player.play(queue: tracks) } label: {
                        Label("Riproduci", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    Button { player.play(queue: tracks, shuffled: true) } label: {
                        Label("Casuale", systemImage: "shuffle").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)

            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                Button { player.play(queue: tracks, startAt: index) } label: {
                    HStack(spacing: 12) {
                        ArtworkView(image: track.artworkImage(size: CGSize(width: 88, height: 88)), size: 44, cornerRadius: 4)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .foregroundStyle(player.currentTrack == track ? Theme.accent : .primary)
                                .lineLimit(1)
                            Text(track.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        if !track.isPlayable {
                            Image(systemName: "icloud.slash").foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(!track.isPlayable)
                .opacity(track.isPlayable ? 1 : 0.4)
            }
        }
        .listStyle(.plain)
        .navigationTitle(playlist.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { tracks = playlist.tracks }
    }
}
