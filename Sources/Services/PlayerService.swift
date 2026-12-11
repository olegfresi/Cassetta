internal import MediaPlayer
import AVFoundation
import Combine

/// Repeat behaviour of the queue.
enum RepeatMode: CaseIterable {
    case off, all, one

    var next: RepeatMode {
        switch self {
        case .off: .all
        case .all: .one
        case .one: .off
        }
    }

    var symbol: String { self == .one ? "repeat.1" : "repeat" }
}

/// Audio playback built on `AVAudioEngine`: player node -> 10-band EQ -> main mixer.
/// Also publishes Now Playing metadata and handles lock-screen / headset controls.
@MainActor
final class PlayerService: ObservableObject {

    // MARK: - Published state

    @Published private(set) var queue: [Track] = []
    @Published private(set) var currentIndex: Int?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var isShuffleEnabled = false
    @Published var repeatMode: RepeatMode = .off
    @Published var errorMessage: String?

    @Published private(set) var bandGains: [Float]
    @Published private(set) var selectedPreset: EQPreset
    @Published var isEqualizerEnabled: Bool {
        didSet {
            eq.bypass = !isEqualizerEnabled
            defaults.set(isEqualizerEnabled, forKey: Keys.enabled)
        }
    }

    /// The track currently loaded, if any.
    var currentTrack: Track? {
        guard let index = currentIndex, queue.indices.contains(index) else { return nil }
        return queue[index]
    }

    // MARK: - Private state

    private enum Keys {
        static let gains = "eq.gains"
        static let preset = "eq.preset"
        static let enabled = "eq.enabled"
    }

    private let defaults = UserDefaults.standard
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let eq = AVAudioUnitEQ(numberOfBands: 10)
    private var audioFile: AVAudioFile?
    /// Position (seconds) at which the currently scheduled segment starts.
    private var seekOffset: TimeInterval = 0
    /// Incremented on every (re)schedule so stale completion callbacks can be ignored.
    private var scheduleID = 0
    private var timer: Timer?

    // MARK: - Lifecycle

    init() {
        let saved = defaults.array(forKey: Keys.gains) as? [Float]
        bandGains = (saved?.count == 10) ? saved! : EQPreset.flat.gains
        selectedPreset = EQPreset(rawValue: defaults.string(forKey: Keys.preset) ?? "") ?? .flat
        isEqualizerEnabled = defaults.object(forKey: Keys.enabled) as? Bool ?? true

        configureAudioSession()
        configureEngine()
        configureRemoteCommands()
        observeSystemEvents()
    }

    // MARK: - Transport

    /// Replaces the queue and starts playing from `index` (random track when `shuffled`).
    func play(queue newQueue: [Track], startAt index: Int = 0, shuffled: Bool = false) {
        guard !newQueue.isEmpty else { return }
        queue = newQueue
        isShuffleEnabled = shuffled
        let start = shuffled ? Int.random(in: 0..<newQueue.count) : index
        load(index: start, step: 1)
    }

    func togglePlayPause() { isPlaying ? pause() : resume() }

    func resume() {
        guard audioFile != nil else { return }
        startPlayback(at: currentTime)
    }

    func pause() {
        guard isPlaying else { return }
        currentTime = playbackPosition
        scheduleID += 1
        playerNode.stop()
        engine.pause()
        isPlaying = false
        stopTimer()
        updateNowPlaying()
    }

    func next() {
        guard let index = currentIndex, !queue.isEmpty else { return }
        if isShuffleEnabled, queue.count > 1 {
            var candidate = Int.random(in: 0..<queue.count)
            while candidate == index { candidate = Int.random(in: 0..<queue.count) }
            load(index: candidate, step: 1)
        } else {
            load(index: index + 1, step: 1)
        }
    }

    /// Restarts the track if more than 3 s in, otherwise goes to the previous one.
    func previous() {
        guard let index = currentIndex else { return }
        if currentTime > 3 { seek(to: 0) } else { load(index: index - 1, step: -1) }
    }

    func seek(to time: TimeInterval) {
        guard audioFile != nil else { return }
        let clamped = min(max(0, time), max(0, duration - 0.1))
        currentTime = clamped
        if isPlaying { startPlayback(at: clamped) }
        updateNowPlaying()
    }

    // MARK: - Equalizer

    /// Sets the gain (dB, -12...12) of a single band and switches to the custom preset.
    func setGain(_ gain: Float, forBand band: Int) {
        guard bandGains.indices.contains(band) else { return }
        bandGains[band] = gain
        selectedPreset = .custom
        applyEQ()
    }

    /// Applies one of the built-in curves.
    func apply(preset: EQPreset) {
        guard preset != .custom else { return }
        bandGains = preset.gains
        selectedPreset = preset
        applyEQ()
    }

    private func applyEQ() {
        for (index, band) in eq.bands.enumerated() { band.gain = bandGains[index] }
        defaults.set(bandGains, forKey: Keys.gains)
        defaults.set(selectedPreset.rawValue, forKey: Keys.preset)
    }

    // MARK: - Engine

    private func configureEngine() {
        for (index, band) in eq.bands.enumerated() {
            band.filterType = index == 0 ? .lowShelf : (index == 9 ? .highShelf : .parametric)
            band.frequency = EQPreset.frequencies[index]
            band.bandwidth = 1.0
            band.bypass = false
        }
        eq.bypass = !isEqualizerEnabled
        applyEQ()
        engine.attach(playerNode)
        engine.attach(eq)
    }

    private func connectNodes(format: AVAudioFormat) {
        engine.stop()
        engine.connect(playerNode, to: eq, format: format)
        engine.connect(eq, to: engine.mainMixerNode, format: format)
        engine.prepare()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    private func openFile(for track: Track) -> AVAudioFile? {
        guard let url = track.assetURL else { return nil }
        return try? AVAudioFile(forReading: url)
    }

    /// Loads the first playable track starting at `index`, moving by `step` and wrapping around.
    private func load(index: Int, step: Int) {
        guard !queue.isEmpty else { return }
        var candidate = index
        for _ in 0..<queue.count {
            let wrapped = ((candidate % queue.count) + queue.count) % queue.count
            if let file = openFile(for: queue[wrapped]) {
                currentIndex = wrapped
                audioFile = file
                duration = Double(file.length) / file.processingFormat.sampleRate
                connectNodes(format: file.processingFormat)
                startPlayback(at: 0)
                return
            }
            candidate += step
        }
        errorMessage = "Nessun brano riproducibile: i brani in streaming o protetti da DRM non sono supportati."
        pause()
    }

    private func startPlayback(at time: TimeInterval) {
        guard let file = audioFile else { return }
        scheduleID += 1
        let id = scheduleID
        playerNode.stop()

        let sampleRate = file.processingFormat.sampleRate
        let startFrame = AVAudioFramePosition(time * sampleRate)
        let remaining = AVAudioFrameCount(max(0, file.length - startFrame))
        guard remaining > 0 else { trackDidFinish(); return }

        seekOffset = time
        currentTime = time
        playerNode.scheduleSegment(file, startingFrame: startFrame, frameCount: remaining,
                                   at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.scheduleID == id else { return }
                self.trackDidFinish()
            }
        }

        do {
            if !engine.isRunning { try engine.start() }
            playerNode.play()
            isPlaying = true
            startTimer()
        } catch {
            errorMessage = error.localizedDescription
            isPlaying = false
        }
        updateNowPlaying()
    }

    private func trackDidFinish() {
        switch repeatMode {
        case .one:
            load(index: currentIndex ?? 0, step: 1)
        case .all:
            next()
        case .off:
            if isShuffleEnabled || (currentIndex ?? 0) < queue.count - 1 {
                next()
            } else {
                pause()
                currentTime = 0
                updateNowPlaying()
            }
        }
    }

    // MARK: - Progress

    private var playbackPosition: TimeInterval {
        guard isPlaying,
              let nodeTime = playerNode.lastRenderTime,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime) else { return currentTime }
        return min(duration, seekOffset + Double(playerTime.sampleTime) / playerTime.sampleRate)
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.currentTime = self.playbackPosition
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - System integration

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            Task { @MainActor in self?.seek(to: position) }
            return .success
        }
    }

    private func observeSystemEvents() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let typeRaw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ?? 0
            let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in
                guard let self else { return }
                if AVAudioSession.InterruptionType(rawValue: typeRaw) == .began {
                    self.pause()
                } else if AVAudioSession.InterruptionOptions(rawValue: optionsRaw).contains(.shouldResume) {
                    self.resume()
                }
            }
        }

        // Route changes (e.g. headphones) can stop the engine: restart at the same position.
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.startPlayback(at: self.playbackPosition)
            }
        }
    }

    private func updateNowPlaying() {
        guard let track = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let image = track.artworkImage(size: CGSize(width: 512, height: 512)) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
