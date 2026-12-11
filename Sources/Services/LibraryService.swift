internal import MediaPlayer
import Combine

/// Handles authorization and querying of the Music app library.
@MainActor
final class LibraryService: ObservableObject {
    @Published private(set) var authorization = MPMediaLibrary.authorizationStatus()
    @Published private(set) var playlists: [PlaylistInfo] = []

    init() {
        if authorization == .authorized { loadPlaylists() }
    }

    /// Asks the user for access to the media library and loads playlists on success.
    func requestAccess() async {
        authorization = await withCheckedContinuation { continuation in
            MPMediaLibrary.requestAuthorization { continuation.resume(returning: $0) }
        }
        if authorization == .authorized { loadPlaylists() }
    }

    /// Reloads every playlist defined in the Music app.
    func loadPlaylists() {
        let collections = MPMediaQuery.playlists().collections as? [MPMediaPlaylist] ?? []
        playlists = collections
            .map(PlaylistInfo.init(playlist:))
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
