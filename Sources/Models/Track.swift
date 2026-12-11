internal import MediaPlayer
import UIKit

/// A single item coming from the user's Music library.
struct Track: Identifiable, Hashable {
    /// Persistent identifier of the underlying `MPMediaItem`.
    let id: UInt64
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    /// Local file URL. `nil` for streaming-only or DRM-protected items.
    let assetURL: URL?
    private let artwork: MPMediaItemArtwork?

    /// `true` when the track can be decoded by `AVAudioEngine`.
    var isPlayable: Bool { assetURL != nil }

    init(item: MPMediaItem) {
        id = item.persistentID
        title = item.title ?? "Titolo sconosciuto"
        artist = item.artist ?? "Artista sconosciuto"
        album = item.albumTitle ?? ""
        duration = item.playbackDuration
        assetURL = item.assetURL
        artwork = item.artwork
    }

    /// Returns the cover art rendered at the requested size, if any.
    func artworkImage(size: CGSize) -> UIImage? { artwork?.image(at: size) }

    static func == (lhs: Track, rhs: Track) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Lightweight wrapper around an `MPMediaPlaylist`.
struct PlaylistInfo: Identifiable {
    let id: UInt64
    let name: String
    let trackCount: Int
    private let source: MPMediaPlaylist

    init(playlist: MPMediaPlaylist) {
        id = playlist.persistentID
        name = playlist.name ?? "Playlist senza nome"
        trackCount = playlist.count
        source = playlist
    }

    /// Tracks of the playlist, in the order defined in the Music app.
    var tracks: [Track] { source.items.map(Track.init(item:)) }

    func artworkImage(size: CGSize) -> UIImage? {
        source.representativeItem?.artwork?.image(at: size)
    }
}
