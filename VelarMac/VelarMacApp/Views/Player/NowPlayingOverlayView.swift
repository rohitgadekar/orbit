import SwiftUI

struct NowPlayingOverlayView: View {
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var lyricsService: LyricsService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    private var song: Song? { playerManager.currentSong }

    private var totalDuration: Double {
        let d = playerManager.duration > 0 ? playerManager.duration : (song?.durationSeconds ?? 0)
        return max(1, d)
    }

    var body: some View {
        ZStack {
            MacAmbientBackdrop(
                coverImage: playerManager.currentCoverImage,
                palette: playerManager.currentPalette
            )
            .ignoresSafeArea(.all)

            GeometryReader { geo in
                if let song {
                    VStack(spacing: 0) {
                        // Top Bar (extra top clearance so controls sit cleanly below macOS window traffic lights)
                        HStack {
                            Button {
                                playerManager.isExpandedPlayerPresented = false
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(Color.white.opacity(0.12), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .keyboardShortcut(.escape, modifiers: [])

                            Spacer()

                            Text(playerManager.currentAudioFormatLabel.isEmpty ? song.audioFormatBadge : playerManager.currentAudioFormatLabel)
                                .font(.system(size: 10, weight: .bold))
                                .tracking(1.1)
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.10), in: Capsule())

                            Spacer()

                            HStack(spacing: 10) {
                                Button {
                                    withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                        playerManager.showLyricsInExpanded.toggle()
                                    }
                                } label: {
                                    Image(systemName: playerManager.showLyricsInExpanded ? "quote.bubble.fill" : "quote.bubble")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(playerManager.showLyricsInExpanded ? VelarTheme.obsidian : .white)
                                        .frame(width: 34, height: 34)
                                        .background(
                                            playerManager.showLyricsInExpanded ? VelarTheme.titanium : Color.white.opacity(0.12),
                                            in: Circle()
                                        )
                                }
                                .buttonStyle(.plain)

                                MacAirPlayButton()
                                    .frame(width: 34, height: 34)
                                    .background(Color.white.opacity(0.12), in: Circle())

                                Button {
                                    playerManager.isQueueDrawerPresented.toggle()
                                } label: {
                                    Image(systemName: "list.bullet")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .frame(width: 34, height: 34)
                                        .background(Color.white.opacity(0.12), in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, 38)

                        Spacer(minLength: 16)

                        if playerManager.showLyricsInExpanded {
                            HStack(alignment: .center, spacing: 48) {
                                playerColumn(song: song, artSize: min(320, geo.size.height * 0.42))
                                    .frame(maxWidth: 360)

                                lyricsColumn(song: song)
                                    .frame(maxWidth: 560, maxHeight: geo.size.height * 0.68)
                            }
                            .padding(.horizontal, 44)
                        } else {
                            playerColumn(song: song, artSize: min(360, geo.size.height * 0.46))
                                .frame(maxWidth: 420)
                        }

                        Spacer(minLength: 24)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .ignoresSafeArea(.all)
        }
        .ignoresSafeArea(.all)
        .task(id: song?.id) {
            if let song {
                lyricsService.loadLyrics(
                    title: song.title,
                    artist: song.artistDisplayName,
                    duration: song.durationSeconds
                )
            }
        }
    }

    private func playerColumn(song: Song, artSize: CGFloat) -> some View {
        let isFav = catalogService.favouriteIds.contains(song.id)
        let isDownloaded = offlineManager.isDownloaded(song.id)
        let isDownloading = offlineManager.isDownloading(song.id)

        return VStack(spacing: 20) {
            CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 22, maxPixelSize: 800)
                .frame(width: artSize, height: artSize)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(
                    color: playerManager.currentPalette.primary.opacity(playerManager.isPlaying ? 0.50 : 0.22),
                    radius: playerManager.isPlaying ? 28 : 16,
                    y: 14
                )
                .scaleEffect(playerManager.isPlaying ? 1.0 : 0.96)
                .animation(.spring(response: 0.4, dampingFraction: 0.78), value: playerManager.isPlaying)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(song.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(song.artistDisplayName)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    Task { await offlineManager.toggleDownload(song: song) }
                } label: {
                    if isDownloading {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: isDownloaded ? "checkmark.circle.fill" : "arrow.down.circle")
                            .font(.title3)
                            .foregroundStyle(isDownloaded ? Color(hex: "#60A5FA") : .white.opacity(0.8))
                    }
                }
                .buttonStyle(.plain)

                Button {
                    Task { await catalogService.toggleFavourite(songId: song.id) }
                } label: {
                    Image(systemName: isFav ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundStyle(isFav ? VelarTheme.lovedRed : .white.opacity(0.85))
                }
                .buttonStyle(.plain)
            }

            MacScrubberBar(totalDuration: totalDuration) { target in
                playerManager.seek(to: target)
            }

            HStack(spacing: 28) {
                Button {
                    playerManager.toggleShuffle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(playerManager.shuffleEnabled ? Color(hex: "#60A5FA") : .white.opacity(0.65))
                }
                .buttonStyle(.plain)

                Button {
                    playerManager.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    playerManager.togglePlayPause()
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 58, height: 58)
                        Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(VelarTheme.obsidian)
                            .offset(x: playerManager.isPlaying ? 0 : 2)
                    }
                }
                .buttonStyle(.plain)

                Button {
                    playerManager.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    playerManager.cycleRepeatMode()
                } label: {
                    Image(systemName: playerManager.repeatMode == .one ? "repeat.1" : "repeat")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(playerManager.repeatMode == .off ? .white.opacity(0.65) : Color(hex: "#60A5FA"))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                Image(systemName: "speaker.fill")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
                MacCapsuleSlider(value: $playerManager.volume)
                    .frame(height: 18)
                Image(systemName: "speaker.wave.3.fill")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    @ViewBuilder
    private func lyricsColumn(song: Song) -> some View {
        switch lyricsService.state {
        case .idle, .loading:
            VStack(spacing: 12) {
                ProgressView().tint(VelarTheme.titanium)
                Text("Finding synced lyrics…")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .notFound:
            VStack(spacing: 12) {
                Image(systemName: "quote.bubble")
                    .font(.system(size: 36))
                    .foregroundStyle(.white.opacity(0.45))
                Text("No Lyrics Available")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Lyrics aren't available for \"\(song.title)\"")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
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
            MacSyncedLyricsScrollView(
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

private struct MacAmbientBackdrop: View {
    let coverImage: NSImage?
    let palette: ExtractedArtworkPalette

    var body: some View {
        GeometryReader { geo in
            ZStack {
                VelarTheme.obsidian

                if let coverImage {
                    Image(nsImage: coverImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width * 1.25, height: geo.size.height * 1.25)
                        .blur(radius: 80)
                        .saturation(1.6)
                        .opacity(0.58)
                }

                Circle()
                    .fill(palette.primary.opacity(0.42))
                    .frame(width: geo.size.width * 0.55, height: geo.size.width * 0.55)
                    .blur(radius: 100)
                    .offset(x: -geo.size.width * 0.25, y: -geo.size.height * 0.25)

                Circle()
                    .fill(palette.secondary.opacity(0.36))
                    .frame(width: geo.size.width * 0.55, height: geo.size.width * 0.55)
                    .blur(radius: 110)
                    .offset(x: geo.size.width * 0.25, y: geo.size.height * 0.25)

                LinearGradient(
                    colors: [
                        Color.black.opacity(0.24),
                        Color.black.opacity(0.14),
                        Color.black.opacity(0.38),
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

private struct MacSyncedLyricsScrollView: View {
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
                    Color.clear.frame(height: 60)

                    ForEach(lines) { line in
                        let isActive = line.id == activeIndex
                        let isPast = activeIndex.map { line.id < $0 } ?? false

                        MacLyricWordSweepLine(
                            line: line,
                            isActive: isActive,
                            isPast: isPast,
                            isPlaying: isPlaying,
                            syncDate: syncDate,
                            syncProgress: syncProgress,
                            accentColor: accentColor,
                            onTap: { onSeek(line.time) }
                        )
                        .id(line.id)
                    }

                    Color.clear.frame(height: 120)
                }
            }
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.10),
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

private struct MacLyricWordSweepLine: View {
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

                        MacWordFlowLayout(horizontalSpacing: 8, verticalSpacing: 4) {
                            ForEach(words) { slice in
                                let localP = min(1.0, max(0.0, (lineProgress - slice.startFraction) / slice.lengthFraction))
                                let sweep = localP * 1.28 - 0.14
                                let stopA = max(0, min(1, sweep - 0.14))
                                let stopB = max(0, min(1, sweep + 0.14))

                                Text(slice.text)
                                    .font(.system(size: 30, weight: .bold))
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
                        .shadow(color: accentColor.opacity(0.45), radius: 14)
                    }
                } else {
                    Text(line.text)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(isPast ? Color.white.opacity(0.28) : Color.white.opacity(0.45))
                        .blur(radius: isPast ? 0.4 : 0)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .scaleEffect(isActive ? 1.02 : 1.0, anchor: .leading)
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: isActive)
        }
        .buttonStyle(.plain)
    }
}

private struct MacWordFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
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

struct QueueInspectorView: View {
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Playing Queue")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(playerManager.queue.count) tracks")
                        .font(.caption)
                        .foregroundStyle(VelarTheme.muted)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().overlay(VelarTheme.subtleBorder)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(playerManager.queue.enumerated()), id: \.element.id) { idx, item in
                            let isActive = playerManager.currentSong?.id == item.id

                            Button {
                                playerManager.play(song: item, queue: playerManager.queue)
                            } label: {
                                HStack(spacing: 10) {
                                    Text("\(idx + 1)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(isActive ? VelarTheme.titanium : VelarTheme.muted)
                                        .frame(width: 18)

                                    CoverImageView(url: item.resolvedCoverURL, title: item.title, cornerRadius: 7, maxPixelSize: 100)
                                        .frame(width: 38, height: 38)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(isActive ? VelarTheme.titanium : .white)
                                            .lineLimit(1)
                                        Text(item.artistDisplayName)
                                            .font(.caption2)
                                            .foregroundStyle(VelarTheme.muted)
                                            .lineLimit(1)
                                    }

                                    Spacer()

                                    if let dur = item.durationSeconds, dur > 0 {
                                        Text(formatPlaybackTime(dur))
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(VelarTheme.muted)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    isActive ? Color.white.opacity(0.10) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .id(item.id)
                        }
                    }
                    .padding(8)
                }
                .onAppear {
                    if let cid = playerManager.currentSong?.id {
                        proxy.scrollTo(cid, anchor: .center)
                    }
                }
            }
        }
        .background(VelarTheme.surface)
    }
}
