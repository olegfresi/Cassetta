import SwiftUI

/// Compact player docked above the tab bar. Tap to open the full player.
struct MiniPlayerView: View {
    @EnvironmentObject private var player: PlayerService
    @State private var showNowPlaying = false

    var body: some View {
        if let track = player.currentTrack {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    ArtworkView(image: track.artworkImage(size: CGSize(width: 80, height: 80)), size: 40, cornerRadius: 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title).font(.subheadline.bold()).lineLimit(1)
                        Text(track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Button { player.togglePlayPause() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.title3)
                    }
                    Button { player.next() } label: { Image(systemName: "forward.fill").font(.title3) }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                ProgressView(value: player.currentTime, total: max(player.duration, 1))
                    .tint(Theme.accent)
            }
            .foregroundStyle(.primary)
            .background(.ultraThinMaterial)
            .contentShape(Rectangle())
            .onTapGesture { showNowPlaying = true }
            .fullScreenCover(isPresented: $showNowPlaying) { NowPlayingView() }
        }
    }
}

/// Full-screen player with seek bar, transport controls and equalizer access.
struct NowPlayingView: View {
    @EnvironmentObject private var player: PlayerService
    @Environment(\.dismiss) private var dismiss
    @State private var scrubTime: Double = 0
    @State private var isScrubbing = false
    @State private var showEqualizer = false

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.down").font(.title2) }
                Spacer()
                Button { showEqualizer = true } label: { Image(systemName: "slider.vertical.3").font(.title2) }
            }
            .foregroundStyle(.primary)

            Spacer()
            ArtworkView(image: player.currentTrack?.artworkImage(size: CGSize(width: 640, height: 640)),
                        size: 320, cornerRadius: 12)
                .shadow(radius: 20)
            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Text(player.currentTrack?.title ?? "—").font(.title2.bold()).lineLimit(1)
                Text(player.currentTrack?.artist ?? "").foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 4) {
                Slider(
                    value: Binding(get: { isScrubbing ? scrubTime : player.currentTime },
                                   set: { scrubTime = $0 }),
                    in: 0...max(player.duration, 1)
                ) { editing in
                    if editing { scrubTime = player.currentTime }
                    isScrubbing = editing
                    if !editing { player.seek(to: scrubTime) }
                }
                HStack {
                    Text(formatTime(isScrubbing ? scrubTime : player.currentTime))
                    Spacer()
                    Text(formatTime(player.duration))
                }
                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }

            HStack(spacing: 32) {
                Button { player.isShuffleEnabled.toggle() } label: {
                    Image(systemName: "shuffle").foregroundStyle(player.isShuffleEnabled ? Theme.accent : .secondary)
                }
                Button { player.previous() } label: { Image(systemName: "backward.fill").font(.title) }
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill").font(.system(size: 72))
                }
                Button { player.next() } label: { Image(systemName: "forward.fill").font(.title) }
                Button { player.repeatMode = player.repeatMode.next } label: {
                    Image(systemName: player.repeatMode.symbol)
                        .foregroundStyle(player.repeatMode == .off ? .secondary : Theme.accent)
                }
            }
            .font(.title3)
            .foregroundStyle(.primary)
            .padding(.bottom, 16)
        }
        .padding(24)
        .background(Theme.background.ignoresSafeArea())
        .sheet(isPresented: $showEqualizer) {
            NavigationStack {
                EqualizerView()
                    .navigationTitle("Equalizzatore")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium, .large])
        }
        .alert("Errore", isPresented: Binding(get: { player.errorMessage != nil },
                                              set: { if !$0 { player.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(player.errorMessage ?? "") }
    }
}
