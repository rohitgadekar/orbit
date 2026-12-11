import AVKit
import MediaPlayer
import SwiftUI

struct NowPlayingView: View {
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var lyricsService: LyricsService
    @EnvironmentObject private var playerManager: AudioPlayerManager
    @Environment(\.dismiss) private var dismiss

    @State private var showLyrics = false
    @State private var showQueueSheet = false
    @State private var dragOffsetY: CGFloat = 0

    private var song: Song? { playerManager.currentSong }

    private var totalDuration: Double {
        let d = playerManager.duration > 0 ? playerManager.duration : (song?.durationSeconds ?? 0)
        return max(1, d)
    }

    var body: some View {
        GeometryReader { geo in
            let horizontalPad: CGFloat = 24
            let contentWidth = max(240, geo.size.width - horizontalPad * 2)
            let maxArtSide = min(contentWidth, max(240, geo.size.height * 0.47))
            let sectionGap = min(28, max(16, geo.size.height * 0.032))

            ZStack {
                if let song {
                    VStack(spacing: 0) {
                        // Interactive Grabber Pill
                        Capsule()
                            .fill(Color.white.opacity(0.32))
                            .frame(width: 38, height: 5)
                            .padding(.top, 10)
                            .padding(.bottom, 8)

                        // Header (Compact Artwork+Title when Lyrics ON; Brand+Dismiss when Lyrics OFF)
                        headerBar(song: song)
                            .padding(.bottom, showLyrics ? 10 : 6)

                        // Center Showcase: Artwork OR Synced Lyrics Canvas
                        if showLyrics {
                            lyricsCanvas(song: song)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .transition(.opacity.combined(with: .scale(scale: 0.98)))
                        } else {
                            Spacer(minLength: 10)

                            CoverImageView(
                                url: song.resolvedCoverURL,
                                title: song.title,
                                cornerRadius: 24,
                                maxPixelSize: 800
                            )
                            .frame(width: maxArtSide, height: maxArtSide)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
                            )
                            .shadow(
                                color: playerManager.currentPalette.primary.opacity(playerManager.isPlaying ? 0.48 : 0.24),
                                radius: playerManager.isPlaying ? 30 : 18,
                                y: 14
                            )
                            .scaleEffect(playerManager.isPlaying ? 1.0 : 0.96)
                            .animation(.spring(response: 0.42, dampingFraction: 0.76), value: playerManager.isPlaying)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))

                            Spacer(minLength: 14)
                        }

                        // Metadata Row (shown in Artwork mode; moved to top header in Lyrics mode)
                        if !showLyrics {
                            trackInfoRow(song: song)
                                .padding(.bottom, sectionGap)
                        }

                        // Interactive Capsule Progress Scrubber (isolated clock observer)
                        NowPlayingScrubber(totalDuration: totalDuration) { seekTarget in
                            playerManager.seek(to: seekTarget)
                        }
                        .padding(.bottom, showLyrics ? 18 : sectionGap)

                        // Transport Buttons
                        transportControls(compact: showLyrics)
                            .padding(.bottom, showLyrics ? 18 : sectionGap)

                        // Volume Slider cleanly anchored lower at the bottom
                        volumeRow
                            .padding(.bottom, geo.safeAreaInsets.bottom > 0 ? 2 : 14)
                    }
                    .padding(.horizontal, horizontalPad)
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .offset(y: dragOffsetY)
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onChanged { value in
                        // Only pull down when not scrolling inside lyrics
                        if !showLyrics && value.translation.height > 0 && abs(value.translation.height) > abs(value.translation.width) {
                            dragOffsetY = value.translation.height * 0.75
                        }
                    }
                    .onEnded { value in
                        if !showLyrics && value.translation.height > 110 {
                            dismiss()
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                dragOffsetY = 0
                            }
                        }
                    }
            )
        }
        .background {
            NowPlayingAmbientBackdrop(
                coverImage: playerManager.currentCoverImage,
                palette: playerManager.currentPalette
            )
            .ignoresSafeArea()
        }
        .animation(.spring(response: 0.40, dampingFraction: 0.86), value: showLyrics)
        .task(id: song?.id) {
            if let song {
                lyricsService.loadLyrics(
                    title: song.title,
                    artist: song.artistDisplayName,
                    duration: song.durationSeconds
                )
            }
        }
        .sheet(isPresented: $showQueueSheet) {
            QueueSheetView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Header

    @ViewBuilder
    private func headerBar(song: Song) -> some View {
        if showLyrics {
            // Compact Apple Music Lyrics Header: Mini Cover + Title/Artist + Fav + Close
            HStack(spacing: 12) {
                CoverImageView(
                    url: song.resolvedCoverURL,
                    title: song.title,
                    cornerRadius: 10,
                    maxPixelSize: 140
                )
                .frame(width: 46, height: 46)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(song.artistDisplayName)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                favouriteButton(song: song, size: .subheadline)

                Button {
                    let impact = UIImpactFeedbackGenerator(style: .light)
                    impact.impactOccurred()
                    showLyrics = false
                } label: {
                    Image(systemName: "quote.bubble.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(VelarTheme.obsidian)
                        .frame(width: 34, height: 34)
                        .background(VelarTheme.titanium, in: Circle())
                }

                moreMenu(song: song, size: 34)

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.12), in: Circle())
                }
            }
        } else {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.12), in: Circle())
                }

                Spacer()

                Text(playerManager.currentAudioFormatLabel.isEmpty ? song.audioFormatBadge : playerManager.currentAudioFormatLabel)
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.10), in: Capsule())

                Spacer()

                moreMenu(song: song, size: 36)
            }
        }
    }

    private func moreMenu(song: Song, size: CGFloat) -> some View {
        Menu {
            Button {
                withAnimation { showLyrics.toggle() }
            } label: {
                Label(showLyrics ? "Show Artwork" : "Show Lyrics", systemImage: showLyrics ? "photo" : "quote.bubble")
            }

            Button {
                showQueueSheet = true
            } label: {
                Label("Playing Queue", systemImage: "list.bullet")
            }

            Button {
                presentAirPlayRoutePicker()
            } label: {
                Label("AirPlay & Speakers", systemImage: "airplayaudio")
            }

            Button {
                Task { await offlineManager.toggleDownload(song: song) }
            } label: {
                Label(
                    offlineManager.isDownloaded(song.id) ? "Remove Offline Download" : "Download Offline",
                    systemImage: offlineManager.isDownloaded(song.id) ? "trash" : "arrow.down.circle"
                )
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Color.white.opacity(0.12), in: Circle())
        }
    }

    private func presentAirPlayRoutePicker() {
        let picker = AVRoutePickerView(frame: .zero)
        func findButton(in view: UIView) -> UIButton? {
            if let btn = view as? UIButton { return btn }
            for sub in view.subviews {
                if let found = findButton(in: sub) { return found }
            }
            return nil
        }
        findButton(in: picker)?.sendActions(for: .touchUpInside)
    }

    // MARK: - Track Info Row

    private func trackInfoRow(song: Song) -> some View {
        let isDownloaded = offlineManager.isDownloaded(song.id)
        let isDownloading = offlineManager.isDownloading(song.id)

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(song.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(song.artistDisplayName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
                Task { await offlineManager.toggleDownload(song: song) }
            } label: {
                Group {
                    if isDownloading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(VelarTheme.titanium)
                    } else {
                        Image(systemName: isDownloaded ? "checkmark.circle.fill" : "arrow.down.circle")
                            .font(.title3)
                            .foregroundStyle(isDownloaded ? Color(hex: "#60A5FA") : .white.opacity(0.82))
                    }
                }
                .frame(width: 36, height: 36)
            }

            favouriteButton(song: song, size: .title3)
        }
    }

    private func favouriteButton(song: Song, size: Font) -> some View {
        let isFav = catalogService.favouriteIds.contains(song.id)
        return Button {
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
            Task { await catalogService.toggleFavourite(songId: song.id) }
        } label: {
            Image(systemName: isFav ? "heart.fill" : "heart")
                .font(size)
                .foregroundStyle(isFav ? VelarTheme.lovedRed : .white.opacity(0.85))
                .frame(width: 32, height: 36, alignment: .trailing)
        }
    }

    // MARK: - Transport Row

    private func transportControls(compact: Bool) -> some View {
        HStack {
            Button {
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
                playerManager.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(playerManager.shuffleEnabled ? Color(hex: "#60A5FA") : .white.opacity(0.65))
                    .frame(width: 38, height: 38, alignment: .leading)
            }

            Spacer()

            Button {
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
                playerManager.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .font(compact ? .title3 : .title2)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
            }

            Spacer()

            Button {
                let impact = UIImpactFeedbackGenerator(style: .medium)
                impact.impactOccurred()
                playerManager.togglePlayPause()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: compact ? 58 : 66, height: compact ? 58 : 66)
                        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)

                    if playerManager.isBuffering && !playerManager.isPlaying {
                        ProgressView()
                            .tint(VelarTheme.obsidian)
                    } else {
                        Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(compact ? .title2.weight(.bold) : .title.weight(.bold))
                            .foregroundStyle(VelarTheme.obsidian)
                            .offset(x: playerManager.isPlaying ? 0 : 2)
                    }
                }
            }

            Spacer()

            Button {
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
                playerManager.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .font(compact ? .title3 : .title2)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
            }

            Spacer()

            Button {
                let impact = UIImpactFeedbackGenerator(style: .light)
                impact.impactOccurred()
                playerManager.cycleRepeatMode()
            } label: {
                Image(systemName: playerManager.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(playerManager.repeatMode == .off ? .white.opacity(0.65) : Color(hex: "#60A5FA"))
                    .frame(width: 38, height: 38, alignment: .trailing)
            }
        }
    }

    // MARK: - Volume Row

    private var volumeRow: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                .frame(width: 16, height: 30, alignment: .center)

            #if targetEnvironment(simulator)
            SimulatorVolumeSlider(volume: $playerManager.volume)
                .frame(height: 30)
            #else
            SystemVolumeSlider()
                .frame(height: 30)
            #endif

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                .frame(width: 18, height: 30, alignment: .center)
        }
    }

    // MARK: - Lyrics Canvas

    @ViewBuilder
    private func lyricsCanvas(song: Song) -> some View {
        switch lyricsService.state {
        case .idle, .loading:
            VStack(spacing: 12) {
                ProgressView()
                    .tint(VelarTheme.titanium)
                Text("Finding synced lyrics…")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .notFound:
            VStack(spacing: 14) {
                Image(systemName: "quote.bubble")
                    .font(.system(size: 36))
                    .foregroundStyle(.white.opacity(0.45))
                Text("No Lyrics Available")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Lyrics aren't available for \"\(song.title)\"")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                Button {
                    showLyrics = false
                } label: {
                    Text("Back to Artwork")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.14), in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .plain(let text):
            ScrollView(showsIndicators: false) {
                Text(text)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineSpacing(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 36)
            }
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.10),
                        .init(color: .black, location: 0.90),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

        case .synced(let lines):
            SyncedLyricsScrollView(
                lines: lines,
                isPlaying: playerManager.isPlaying,
                accentColor: playerManager.currentPalette.primary,
                onSeek: { time in
                    playerManager.seek(to: time)
                }
            )
        }
    }
}

// MARK: - Bounds-Safe Ambient Backdrop

private struct NowPlayingAmbientBackdrop: View {
    let coverImage: UIImage?
    let palette: ExtractedArtworkPalette

    var body: some View {
        GeometryReader { geo in
            ZStack {
                VelarTheme.obsidian

                if let coverImage {
                    Image(uiImage: coverImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width * 1.25, height: geo.size.height * 1.25)
                        .blur(radius: 75)
                        .saturation(1.65)
                        .opacity(0.62)
                }

                Circle()
                    .fill(palette.primary.opacity(0.45))
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .blur(radius: 95)
                    .offset(x: -geo.size.width * 0.25, y: -geo.size.height * 0.28)

                Circle()
                    .fill(palette.secondary.opacity(0.40))
                    .frame(width: geo.size.width * 0.95, height: geo.size.width * 0.95)
                    .blur(radius: 100)
                    .offset(x: geo.size.width * 0.28, y: geo.size.height * 0.34)

                Circle()
                    .fill(palette.tertiary.opacity(0.30))
                    .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                    .blur(radius: 105)
                    .offset(x: -geo.size.width * 0.22, y: geo.size.height * 0.42)

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.24),
                        Color.black.opacity(0.14),
                        Color.black.opacity(0.36),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }
}

// MARK: - Pixel-Perfect Interactive Capsule Scrubber

private struct NowPlayingScrubber: View {
    let totalDuration: Double
    let onCommitSeek: (Double) -> Void

    @EnvironmentObject private var clock: PlaybackClock
    @State private var isDragging = false
    @State private var dragFraction: Double = 0

    private var displayedTime: Double {
        if isDragging {
            return dragFraction * totalDuration
        }
        return min(clock.progress, totalDuration)
    }

    private var fraction: Double {
        if isDragging { return dragFraction }
        guard totalDuration > 0 else { return 0 }
        return min(1.0, max(0.0, clock.progress / totalDuration))
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let trackHeight: CGFloat = isDragging ? 9 : 6
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.22))
                        .frame(height: trackHeight)

                    Capsule()
                        .fill(isDragging ? Color.white : VelarTheme.titanium)
                        .frame(width: max(trackHeight, geo.size.width * fraction), height: trackHeight)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDragging {
                                let impact = UIImpactFeedbackGenerator(style: .light)
                                impact.impactOccurred()
                            }
                            isDragging = true
                            let ratio = min(1.0, max(0.0, value.location.x / max(1, geo.size.width)))
                            dragFraction = ratio
                        }
                        .onEnded { value in
                            let ratio = min(1.0, max(0.0, value.location.x / max(1, geo.size.width)))
                            let target = ratio * totalDuration
                            isDragging = false
                            onCommitSeek(target)
                        }
                )
                .animation(.easeOut(duration: 0.14), value: isDragging)
            }
            .frame(height: 22)

            HStack {
                Text(formatPlaybackTime(displayedTime))
                Spacer()
                Text("-\(formatPlaybackTime(max(0, totalDuration - displayedTime)))")
            }
            .font(.caption2.monospacedDigit().weight(.semibold))
            .foregroundStyle(.white.opacity(0.68))
        }
    }
}

// MARK: - Apple Music Left-to-Right Word Sweep Lyrics

private struct SyncedLyricsScrollView: View {
    let lines: [LyricLine]
    let isPlaying: Bool
    let accentColor: Color
    let onSeek: (Double) -> Void

    @EnvironmentObject private var clock: PlaybackClock
    @State private var syncDate: Date = Date()
    @State private var syncProgress: Double = 0

    private var activeIndex: Int? {
        var idx: Int?
        for (i, line) in lines.enumerated() where clock.progress >= line.time {
            idx = i
        }
        return idx
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 20) {
                    Color.clear.frame(height: 50)

                    ForEach(lines) { line in
                        let isActive = line.id == activeIndex
                        let isPast = activeIndex.map { line.id < $0 } ?? false

                        LyricWordSweepLine(
                            line: line,
                            isActive: isActive,
                            isPast: isPast,
                            isPlaying: isPlaying,
                            syncDate: syncDate,
                            syncProgress: syncProgress,
                            accentColor: accentColor,
                            onTap: {
                                let impact = UIImpactFeedbackGenerator(style: .light)
                                impact.impactOccurred()
                                onSeek(line.time)
                            }
                        )
                        .id(line.id)
                    }

                    Color.clear.frame(height: 120)
                }
                .padding(.vertical, 8)
            }
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.08),
                        .init(color: .black, location: 0.88),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .onChange(of: clock.progress) { _, newValue in
                syncProgress = newValue
                syncDate = Date()
            }
            .onAppear {
                syncProgress = clock.progress
                syncDate = Date()
                if let activeIndex {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(activeIndex, anchor: .center)
                        }
                    }
                }
            }
            .onChange(of: activeIndex) { _, newIdx in
                guard let newIdx else { return }
                withAnimation(.easeInOut(duration: 0.45)) {
                    proxy.scrollTo(newIdx, anchor: .center)
                }
            }
        }
    }
}

private struct LyricWordSweepLine: View {
    let line: LyricLine
    let isActive: Bool
    let isPast: Bool
    let isPlaying: Bool
    let syncDate: Date
    let syncProgress: Double
    let accentColor: Color
    let onTap: () -> Void

    private struct WordSlice: Identifiable {
        let id: Int
        let text: String
        let startFraction: Double
        let lengthFraction: Double
    }

    private let words: [WordSlice]

    init(
        line: LyricLine,
        isActive: Bool,
        isPast: Bool,
        isPlaying: Bool,
        syncDate: Date,
        syncProgress: Double,
        accentColor: Color,
        onTap: @escaping () -> Void
    ) {
        self.line = line
        self.isActive = isActive
        self.isPast = isPast
        self.isPlaying = isPlaying
        self.syncDate = syncDate
        self.syncProgress = syncProgress
        self.accentColor = accentColor
        self.onTap = onTap

        let rawWords = line.text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let weights = rawWords.map { Double($0.count) + 1.0 }
        let total = max(1.0, weights.reduce(0, +))
        var cursor = 0.0
        self.words = rawWords.enumerated().map { idx, word in
            let w = weights[idx]
            let slice = WordSlice(
                id: idx,
                text: word,
                startFraction: cursor / total,
                lengthFraction: max(0.01, w / total)
            )
            cursor += w
            return slice
        }
    }

    var body: some View {
        Button(action: onTap) {
            Group {
                if isActive {
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying)) { context in
                        let elapsedOffset = isPlaying ? context.date.timeIntervalSince(syncDate) : 0
                        let liveProgress = syncProgress + max(0, elapsedOffset)
                        let lineProgress = min(1.0, max(0.0, (liveProgress - line.time) / max(0.2, line.duration)))

                        WordFlowLayout(horizontalSpacing: 7, verticalSpacing: 4) {
                            ForEach(words) { slice in
                                let localP = min(1.0, max(0.0, (lineProgress - slice.startFraction) / slice.lengthFraction))
                                let sweep = localP * 1.28 - 0.14
                                let stopA = max(0, min(1, sweep - 0.14))
                                let stopB = max(0, min(1, sweep + 0.14))

                                Text(slice.text)
                                    .font(.system(size: 27, weight: .bold))
                                    .foregroundStyle(
                                        LinearGradient(
                                            stops: [
                                                .init(color: .white, location: stopA),
                                                .init(color: Color.white.opacity(0.36), location: stopB),
                                            ],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                            }
                        }
                        .shadow(color: accentColor.opacity(0.42), radius: 12)
                    }
                } else {
                    Text(line.text)
                        .font(.system(size: 27, weight: .bold))
                        .foregroundStyle(
                            isPast ? Color.white.opacity(0.28) : Color.white.opacity(0.45)
                        )
                        .blur(radius: isPast ? 0.35 : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: isActive)
        }
        .buttonStyle(.plain)
    }
}

private struct WordFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 7
    var verticalSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: proposal.width ?? x, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Queue Sheet & System Volume

private struct QueueSheetView: View {
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(playerManager.queue.enumerated()), id: \.element.id) { idx, item in
                    SongRowView(song: item, queue: playerManager.queue, index: idx + 1)
                        .listRowBackground(VelarTheme.surface)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(VelarTheme.obsidian)
            .navigationTitle("Playing Queue")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct SimulatorVolumeSlider: View {
    @Binding var volume: Double
    @State private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let height: CGFloat = isDragging ? 7 : 5
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.20))
                    .frame(height: height)
                Capsule()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: max(height, geo.size.width * min(1, max(0, volume))), height: height)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        isDragging = true
                        volume = min(1.0, max(0.0, value.location.x / max(1, geo.size.width)))
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
            .animation(.easeOut(duration: 0.12), value: isDragging)
        }
    }
}

private final class CenteredMPVolumeView: MPVolumeView {
    override func volumeSliderRect(forBounds bounds: CGRect) -> CGRect {
        let sliderHeight: CGFloat = 30
        return CGRect(
            x: 0,
            y: (bounds.height - sliderHeight) / 2.0,
            width: bounds.width,
            height: sliderHeight
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        for subview in subviews {
            if let slider = subview as? UISlider {
                let h = max(30, slider.intrinsicContentSize.height)
                slider.frame = CGRect(
                    x: 0,
                    y: (bounds.height - h) / 2.0,
                    width: bounds.width,
                    height: h
                )
            }
        }
    }
}

private struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> CenteredMPVolumeView {
        let view = CenteredMPVolumeView(frame: .zero)
        view.showsVolumeSlider = true
        view.tintColor = UIColor(red: 0.91, green: 0.91, blue: 0.92, alpha: 1.0)
        return view
    }

    func updateUIView(_ uiView: CenteredMPVolumeView, context: Context) {}
}
