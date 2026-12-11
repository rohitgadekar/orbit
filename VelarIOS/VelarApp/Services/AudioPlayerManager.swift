import AVFoundation
import Combine
import CoreMedia
import Foundation
import MediaPlayer
import SwiftUI
import UIKit
import WidgetKit

extension Notification.Name {
    static let velarWidgetCommandReceived = Notification.Name("velar.widget.command.received")
}

/// Isolated high-frequency clock so 20Hz progress ticks only re-render the scrubber & lyrics,
/// never the entire library, home feed, or transport controls.
@MainActor
final class PlaybackClock: ObservableObject {
    @Published var progress: Double = 0
}

@MainActor
final class AudioPlayerManager: ObservableObject {
    @Published private(set) var currentSong: Song?
    @Published private(set) var queue: [Song] = []
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isBuffering: Bool = false
    @Published private(set) var duration: Double = 0
    @Published var shuffleEnabled: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var volume: Double = 1.0 {
        didSet {
            player.volume = Float(min(1.0, max(0.0, volume)))
        }
    }
    @Published var isNowPlayingPresented: Bool = false
    @Published private(set) var currentPalette: ExtractedArtworkPalette = .fallback
    @Published private(set) var currentCoverImage: UIImage?
    @Published private(set) var currentAudioFormatLabel: String = ""

    let clock = PlaybackClock()

    private let player = AVPlayer()
    private var timeObserverToken: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?
    private var rateObserver: NSKeyValueObservation?
    private var widgetCommandObserver: NSObjectProtocol?
    private var recordedSongId: String?
    private var currentCoverFileName: String?
    private var lastWidgetPeriodicSyncTime: Double = -100

    private weak var catalogService: CatalogService?
    private weak var offlineManager: OfflineManager?

    init(catalogService: CatalogService, offlineManager: OfflineManager) {
        self.catalogService = catalogService
        self.offlineManager = offlineManager

        configureAudioSession()
        configureRemoteCommands()
        observePlayerState()
        registerDarwinWidgetObserver()
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let widgetCommandObserver {
            NotificationCenter.default.removeObserver(widgetCommandObserver)
        }
    }

    // MARK: - Playback Controls

    func play(song: Song, queue newQueue: [Song]? = nil) {
        if let newQueue, !newQueue.isEmpty {
            queue = newQueue
        } else if queue.isEmpty || !queue.contains(where: { $0.id == song.id }) {
            queue = [song] + queue.filter { $0.id != song.id }
        }

        currentSong = song
        clock.progress = 0
        duration = song.durationSeconds ?? 0
        recordedSongId = nil
        lastWidgetPeriodicSyncTime = 0
        currentAudioFormatLabel = song.audioFormatBadge
        isBuffering = true

        let playbackURL: URL? = offlineManager?.localAudioURL(for: song) ?? URL(string: song.audioUrl)
        guard let url = playbackURL else {
            isBuffering = false
            return
        }

        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)

        Task { [weak self] in
            await self?.inspectAudioFormat(for: item, song: song)
        }

        statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let itemStatus = item.status
            let itemDur = item.duration.seconds
            Task { @MainActor in
                guard let self else { return }
                if itemStatus == .readyToPlay {
                    self.isBuffering = false
                    if itemDur.isFinite && itemDur > 0 {
                        self.duration = itemDur
                    }
                    self.updateNowPlayingMetadata()
                    self.syncWidgetSnapshot(reloadTimeline: true)
                } else if itemStatus == .failed {
                    self.isBuffering = false
                    self.isPlaying = false
                    self.syncWidgetSnapshot(reloadTimeline: true)
                }
            }
        }

        activateAudioSession()
        player.play()
        isPlaying = true

        loadArtworkAndPalette(for: song)
        updateNowPlayingMetadata()
        syncWidgetSnapshot(reloadTimeline: true)
    }

    func togglePlayPause() {
        guard currentSong != nil else {
            if let first = catalogService?.recentlyPlayed.first ?? catalogService?.songs.first {
                play(song: first, queue: catalogService?.songs ?? [first])
            }
            return
        }

        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            activateAudioSession()
            player.play()
            isPlaying = true
        }
        updateNowPlayingMetadata()
        syncWidgetSnapshot(reloadTimeline: true)
    }

    func seek(to seconds: Double) {
        let clamped = max(0, min(seconds, duration > 0 ? duration : seconds))
        clock.progress = clamped
        lastWidgetPeriodicSyncTime = clamped
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                self?.updateNowPlayingMetadata()
                self?.syncWidgetSnapshot(reloadTimeline: true)
            }
        }
    }

    func nextTrack() {
        guard !queue.isEmpty else { return }
        if repeatMode == .one, let currentSong {
            play(song: currentSong, queue: queue)
            return
        }

        if shuffleEnabled && queue.count > 1 {
            let candidates = queue.filter { $0.id != currentSong?.id }
            if let pick = candidates.randomElement() {
                play(song: pick, queue: queue)
                return
            }
        }

        guard let currentSong, let idx = queue.firstIndex(where: { $0.id == currentSong.id }) else {
            if let first = queue.first { play(song: first, queue: queue) }
            return
        }

        if idx + 1 < queue.count {
            play(song: queue[idx + 1], queue: queue)
        } else if repeatMode == .all, let first = queue.first {
            play(song: first, queue: queue)
        } else {
            player.pause()
            isPlaying = false
            seek(to: 0)
        }
    }

    func previousTrack() {
        if clock.progress > 3.0 {
            seek(to: 0)
            return
        }
        guard !queue.isEmpty,
              let currentSong,
              let idx = queue.firstIndex(where: { $0.id == currentSong.id }) else {
            seek(to: 0)
            return
        }

        if idx > 0 {
            play(song: queue[idx - 1], queue: queue)
        } else if repeatMode == .all, let last = queue.last {
            play(song: last, queue: queue)
        } else {
            seek(to: 0)
        }
    }

    func toggleShuffle() {
        shuffleEnabled.toggle()
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func stopAndReset() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentSong = nil
        queue = []
        isPlaying = false
        isBuffering = false
        clock.progress = 0
        duration = 0
        isNowPlayingPresented = false
        currentCoverImage = nil
        currentPalette = .fallback
        currentCoverFileName = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        WidgetSharedStore.saveSnapshot(.empty)
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarNowPlayingWidget")
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "velar" else { return }
        if url.host == "now-playing" {
            if currentSong != nil {
                isNowPlayingPresented = true
            }
        } else if url.host == "play",
                  let songId = url.pathComponents.dropFirst().first,
                  let found = catalogService?.songs.first(where: { $0.id == songId }) {
            play(song: found, queue: catalogService?.songs ?? [found])
            isNowPlayingPresented = true
        }
    }

    func processPendingWidgetCommands() {
        guard let command = WidgetSharedStore.consumePendingCommand() else { return }
        switch command.type {
        case .togglePlayPause:
            if currentSong == nil {
                if let sid = command.songId,
                   let found = catalogService?.songs.first(where: { $0.id == sid }) {
                    let mixQueue = catalogService?.smartMixes().first?.songs ?? catalogService?.songs ?? [found]
                    play(song: found, queue: mixQueue)
                    return
                }
            }
            togglePlayPause()
        case .nextTrack:
            if currentSong == nil {
                syncIdleWidgetSuggestionIfNeeded()
                togglePlayPause()
            } else {
                nextTrack()
            }
        case .previousTrack:
            if currentSong == nil {
                syncIdleWidgetSuggestionIfNeeded()
                togglePlayPause()
            } else {
                previousTrack()
            }
        case .playSong:
            if let sid = command.songId,
               let found = catalogService?.songs.first(where: { $0.id == sid }) {
                play(song: found, queue: catalogService?.songs ?? [found])
            }
        }
    }

    func syncIdleWidgetSuggestionIfNeeded() {
        guard currentSong == nil, let catalog = catalogService else { return }

        let existing = WidgetSharedStore.loadSnapshot()
        let mixSongs = catalog.smartMixes().first?.songs ?? []
        let candidateSongs = catalog.recentlyPlayed + mixSongs + catalog.songs

        // Prefer existing persisted last-played track if it still exists in catalog
        let heroSong: Song? = {
            if let existingId = existing.songId,
               let matched = catalog.songs.first(where: { $0.id == existingId }) {
                return matched
            }
            return catalog.recentlyPlayed.first ?? mixSongs.first ?? catalog.songs.first
        }()

        guard let hero = heroSong else {
            WidgetSharedStore.saveSnapshot(.empty)
            WidgetCenter.shared.reloadTimelines(ofKind: "VelarNowPlayingWidget")
            return
        }

        // Build 4 suggested / up-next tracks excluding hero
        var seenIds: Set<String> = [hero.id]
        var suggested: [WidgetTrackItem] = []
        for item in candidateSongs where !seenIds.contains(item.id) {
            seenIds.insert(item.id)
            suggested.append(
                WidgetTrackItem(
                    id: item.id,
                    title: item.title,
                    artist: item.artistDisplayName,
                    album: item.albumDisplayTitle,
                    coverFileName: nil,
                    formatBadge: item.audioFormatBadge
                )
            )
            if suggested.count >= 4 { break }
        }

        let preservedProgress = (existing.songId == hero.id) ? existing.progress : 0
        let totalDuration = (existing.songId == hero.id && existing.duration > 0)
            ? existing.duration
            : (hero.durationSeconds ?? 0)

        let baseSnapshot = WidgetPlaybackSnapshot(
            songId: hero.id,
            title: hero.title,
            artist: hero.artistDisplayName,
            album: hero.albumDisplayTitle,
            isPlaying: false,
            progress: preservedProgress,
            duration: totalDuration,
            accentHex: existing.songId == hero.id ? existing.accentHex : "#E8E8EA",
            formatBadge: hero.audioFormatBadge,
            coverFileName: existing.songId == hero.id ? existing.coverFileName : nil,
            updatedAt: Date(),
            upNext: suggested
        )
        WidgetSharedStore.saveSnapshot(baseSnapshot)
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarNowPlayingWidget")

        if let coverURL = hero.resolvedCoverURL {
            Task {
                guard let img = await ArtworkLoader.shared.image(for: coverURL, maxPixelSize: 400) else { return }
                let palette = await ArtworkLoader.shared.extractPalette(from: img)
                let savedFile = WidgetSharedStore.saveCoverImage(img, forKey: "cover_\(hero.id)")
                await MainActor.run {
                    guard self.currentSong == nil else { return }
                    var updated = WidgetSharedStore.loadSnapshot()
                    if updated.songId == hero.id {
                        updated.accentHex = palette.primaryHex
                        updated.coverFileName = savedFile
                        WidgetSharedStore.saveSnapshot(updated)
                        WidgetCenter.shared.reloadTimelines(ofKind: "VelarNowPlayingWidget")
                    }
                }
            }
        }
    }

    func syncWidgetSnapshot(reloadTimeline: Bool) {
        guard let song = currentSong else {
            syncIdleWidgetSuggestionIfNeeded()
            return
        }

        let upcoming: [WidgetTrackItem] = {
            guard let idx = queue.firstIndex(where: { $0.id == song.id }) else { return [] }
            let nextSlice = queue.dropFirst(idx + 1).prefix(4)
            return nextSlice.map { item in
                WidgetTrackItem(
                    id: item.id,
                    title: item.title,
                    artist: item.artistDisplayName,
                    album: item.albumDisplayTitle,
                    coverFileName: nil,
                    formatBadge: item.audioFormatBadge
                )
            }
        }()

        let totalDuration = duration > 0 ? duration : (song.durationSeconds ?? 0)
        let snapshot = WidgetPlaybackSnapshot(
            songId: song.id,
            title: song.title,
            artist: song.artistDisplayName,
            album: song.albumDisplayTitle,
            isPlaying: isPlaying,
            progress: clock.progress,
            duration: totalDuration,
            accentHex: currentPalette.primaryHex,
            formatBadge: song.audioFormatBadge,
            coverFileName: currentCoverFileName,
            updatedAt: Date(),
            upNext: upcoming
        )
        WidgetSharedStore.saveSnapshot(snapshot)
        if reloadTimeline {
            WidgetCenter.shared.reloadTimelines(ofKind: "VelarNowPlayingWidget")
        }
    }

    // MARK: - Audio Session & Observers

    private func configureAudioSession() {
        activateAudioSession()
    }

    private func activateAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Retried when playback starts
        }
    }

    private func observePlayerState() {
        let interval = CMTime(seconds: 1.0 / 20.0, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let secs = time.seconds
            Task { @MainActor in
                guard let self else { return }
                if secs.isFinite && secs >= 0 {
                    self.clock.progress = secs
                    if let song = self.currentSong,
                       secs >= 5.0,
                       self.recordedSongId != song.id {
                        self.recordedSongId = song.id
                        await self.catalogService?.recordPlay(song: song)
                    }
                    if abs(secs - self.lastWidgetPeriodicSyncTime) >= 10.0 {
                        self.lastWidgetPeriodicSyncTime = secs
                        self.syncWidgetSnapshot(reloadTimeline: false)
                    }
                }
            }
        }

        rateObserver = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let controlStatus = player.timeControlStatus
            Task { @MainActor in
                guard let self else { return }
                switch controlStatus {
                case .playing:
                    self.isPlaying = true
                    self.isBuffering = false
                case .paused:
                    self.isPlaying = false
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = self.currentSong != nil
                @unknown default:
                    break
                }
                self.updateNowPlayingMetadata()
                self.syncWidgetSnapshot(reloadTimeline: true)
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.nextTrack()
            }
        }
    }

    // MARK: - Lock Screen / Control Center (Apple Native Now Playing)

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.togglePlayPause()
            }
            return .success
        }

        center.nextTrackCommand.isEnabled = true
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.nextTrack()
            }
            return .success
        }

        center.previousTrackCommand.isEnabled = true
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.previousTrack()
            }
            return .success
        }

        center.changePlaybackPositionCommand.isEnabled = true
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let targetTime = posEvent.positionTime
            Task { @MainActor in
                self?.seek(to: targetTime)
            }
            return .success
        }
    }

    private func updateNowPlayingMetadata() {
        guard let song = currentSong else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artistDisplayName,
            MPMediaItemPropertyAlbumTitle: song.albumDisplayTitle,
            MPMediaItemPropertyPlaybackDuration: duration > 0 ? duration : (song.durationSeconds ?? 0),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: clock.progress,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]

        if let coverImage = currentCoverImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: coverImage.size) { _ in coverImage }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    private func inspectAudioFormat(for item: AVPlayerItem, song: Song) async {
        do {
            let tracks = try await item.asset.loadTracks(withMediaType: .audio)
            guard let track = tracks.first else { return }
            let descs = try await track.load(.formatDescriptions)
            let rate = try? await track.load(.estimatedDataRate)

            guard let desc = descs.first,
                  let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee else {
                return
            }

            let resolved: String
            switch asbd.mFormatID {
            case kAudioFormatFLAC:
                let bits = asbd.mBitsPerChannel > 0 ? Int(asbd.mBitsPerChannel) : 24
                resolved = "FLAC \(bits)-BIT"
            case kAudioFormatAppleLossless:
                let bits = asbd.mBitsPerChannel > 0 ? Int(asbd.mBitsPerChannel) : 24
                resolved = "ALAC \(bits)-BIT"
            case kAudioFormatLinearPCM:
                let bits = asbd.mBitsPerChannel > 0 ? Int(asbd.mBitsPerChannel) : 24
                resolved = "WAV \(bits)-BIT"
            case kAudioFormatMPEGLayer3:
                let kbps = snappedBitrate(from: rate, fallback: 320)
                resolved = "MP3 \(kbps)KBPS"
            case kAudioFormatMPEG4AAC, kAudioFormatMPEG4AAC_HE, kAudioFormatMPEG4AAC_HE_V2:
                let kbps = snappedBitrate(from: rate, fallback: 256)
                resolved = "AAC \(kbps)KBPS"
            default:
                resolved = song.audioFormatBadge
            }

            await MainActor.run {
                guard self.currentSong?.id == song.id else { return }
                self.currentAudioFormatLabel = resolved
            }
        } catch {
            // Keep extension-based fallback label
        }
    }

    private func snappedBitrate(from bps: Float?, fallback: Int) -> Int {
        guard let bps, bps > 16000 else { return fallback }
        let rawKbps = Int((bps / 1000.0).rounded())
        let standardRates = [96, 128, 160, 192, 256, 320]
        return standardRates.min(by: { abs($0 - rawKbps) < abs($1 - rawKbps) }) ?? rawKbps
    }

    // MARK: - Artwork & Palette

    private func loadArtworkAndPalette(for song: Song) {
        currentCoverImage = nil
        currentCoverFileName = nil

        guard let coverURL = song.resolvedCoverURL else {
            currentPalette = .fallback
            syncWidgetSnapshot(reloadTimeline: true)
            return
        }

        let songId = song.id
        Task {
            guard let img = await ArtworkLoader.shared.image(for: coverURL, maxPixelSize: 800) else { return }
            let palette = await ArtworkLoader.shared.extractPalette(from: img)
            let savedFileName = WidgetSharedStore.saveCoverImage(img, forKey: "cover_\(songId)")

            await MainActor.run {
                guard self.currentSong?.id == songId else { return }
                self.currentCoverImage = img
                self.currentPalette = palette
                self.currentCoverFileName = savedFileName
                self.updateNowPlayingMetadata()
                self.syncWidgetSnapshot(reloadTimeline: true)
            }
        }
    }

    // MARK: - Darwin Notifications from Widget Extension

    private func registerDarwinWidgetObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterAddObserver(
            center,
            nil,
            { _, _, _, _, _ in
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .velarWidgetCommandReceived, object: nil)
                }
            },
            WidgetSharedStore.darwinCommandNotificationName,
            nil,
            .deliverImmediately
        )

        widgetCommandObserver = NotificationCenter.default.addObserver(
            forName: .velarWidgetCommandReceived,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.processPendingWidgetCommands()
            }
        }
    }
}
