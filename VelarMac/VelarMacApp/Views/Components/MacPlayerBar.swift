import AVKit
import SwiftUI

struct MacPlayerBar: View {
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var playerManager: AudioPlayerManager

    private var song: Song? { playerManager.currentSong }

    private var totalDuration: Double {
        let d = playerManager.duration > 0 ? playerManager.duration : (song?.durationSeconds ?? 0)
        return max(1, d)
    }

    var body: some View {
        if let song {
            let isFav = catalogService.favouriteIds.contains(song.id)

            HStack(spacing: 18) {
                // Left: Cover + Metadata + Heart + Format Pill
                HStack(spacing: 12) {
                    CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 9, maxPixelSize: 140)
                        .frame(width: 48, height: 48)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                        )
                        .onTapGesture {
                            playerManager.isExpandedPlayerPresented.toggle()
                        }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(song.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            if offlineManager.isDownloaded(song.id) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(Color(hex: "#60A5FA"))
                            }
                        }

                        HStack(spacing: 6) {
                            Text(song.artistDisplayName)
                                .font(.caption)
                                .foregroundStyle(VelarTheme.muted)
                                .lineLimit(1)

                            Text(playerManager.currentAudioFormatLabel.isEmpty ? song.audioFormatBadge : playerManager.currentAudioFormatLabel)
                                .font(.system(size: 8, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(VelarTheme.elevated, in: Capsule())
                                .foregroundStyle(VelarTheme.titanium.opacity(0.85))
                        }
                    }

                    Button {
                        Task { await catalogService.toggleFavourite(songId: song.id) }
                    } label: {
                        Image(systemName: isFav ? "heart.fill" : "heart")
                            .font(.subheadline)
                            .foregroundStyle(isFav ? VelarTheme.lovedRed : VelarTheme.muted)
                    }
                    .buttonStyle(.plain)
                }
                .frame(minWidth: 230, maxWidth: 320, alignment: .leading)

                // Center: Transport Controls + Live Capsule Scrubber
                VStack(spacing: 6) {
                    HStack(spacing: 18) {
                        Button {
                            playerManager.toggleShuffle()
                        } label: {
                            Image(systemName: "shuffle")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(playerManager.shuffleEnabled ? Color(hex: "#60A5FA") : VelarTheme.muted)
                        }
                        .buttonStyle(.plain)

                        Button {
                            playerManager.previousTrack()
                        } label: {
                            Image(systemName: "backward.fill")
                                .font(.subheadline)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            playerManager.togglePlayPause()
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 32, height: 32)

                                Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(VelarTheme.obsidian)
                                    .offset(x: playerManager.isPlaying ? 0 : 1)
                            }
                        }
                        .buttonStyle(.plain)

                        Button {
                            playerManager.nextTrack()
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.subheadline)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button {
                            playerManager.cycleRepeatMode()
                        } label: {
                            Image(systemName: playerManager.repeatMode == .one ? "repeat.1" : "repeat")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(playerManager.repeatMode == .off ? VelarTheme.muted : Color(hex: "#60A5FA"))
                        }
                        .buttonStyle(.plain)
                    }

                    MacScrubberBar(totalDuration: totalDuration) { target in
                        playerManager.seek(to: target)
                    }
                    .frame(maxWidth: 460)
                }
                .frame(maxWidth: .infinity)

                // Right: Volume, AirPlay, Lyrics, Queue, Expand
                HStack(spacing: 12) {
                    HStack(spacing: 6) {
                        Button {
                            playerManager.volume = playerManager.volume > 0 ? 0 : 0.8
                        } label: {
                            Image(systemName: playerManager.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.caption)
                                .foregroundStyle(VelarTheme.muted)
                        }
                        .buttonStyle(.plain)

                        MacCapsuleSlider(value: $playerManager.volume)
                            .frame(width: 82, height: 14)
                    }

                    MacAirPlayButton()
                        .frame(width: 24, height: 24)

                    Button {
                        if !playerManager.isExpandedPlayerPresented {
                            playerManager.showLyricsInExpanded = true
                            playerManager.isExpandedPlayerPresented = true
                        } else {
                            playerManager.showLyricsInExpanded.toggle()
                        }
                    } label: {
                        Image(systemName: "quote.bubble")
                            .font(.subheadline)
                            .foregroundStyle(playerManager.isExpandedPlayerPresented && playerManager.showLyricsInExpanded ? .white : VelarTheme.muted)
                    }
                    .buttonStyle(.plain)
                    .help("Lyrics (⌘L)")

                    Button {
                        playerManager.isQueueDrawerPresented.toggle()
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.subheadline)
                            .foregroundStyle(playerManager.isQueueDrawerPresented ? .white : VelarTheme.muted)
                    }
                    .buttonStyle(.plain)
                    .help("Playing Queue (⌘U)")

                    Button {
                        playerManager.showLyricsInExpanded = false
                        playerManager.isExpandedPlayerPresented.toggle()
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(VelarTheme.muted)
                    }
                    .buttonStyle(.plain)
                    .help("Expand Now Playing")
                }
                .frame(minWidth: 230, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(VelarTheme.playerBar.opacity(0.96))
            .overlay(alignment: .top) {
                Divider().overlay(VelarTheme.subtleBorder)
            }
        }
    }
}

struct MacScrubberBar: View {
    let totalDuration: Double
    let onCommitSeek: (Double) -> Void

    @EnvironmentObject private var clock: PlaybackClock
    @State private var isDragging = false
    @State private var dragFraction: Double = 0

    private var displayedTime: Double {
        isDragging ? dragFraction * totalDuration : min(clock.progress, totalDuration)
    }

    private var fraction: Double {
        if isDragging { return dragFraction }
        guard totalDuration > 0 else { return 0 }
        return min(1.0, max(0.0, clock.progress / totalDuration))
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(formatPlaybackTime(displayedTime))
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(VelarTheme.muted)
                .frame(width: 36, alignment: .trailing)

            GeometryReader { geo in
                let h: CGFloat = isDragging ? 7 : 4
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.18))
                        .frame(height: h)
                    Capsule()
                        .fill(isDragging ? Color.white : VelarTheme.titanium)
                        .frame(width: max(h, geo.size.width * fraction), height: h)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            dragFraction = min(1.0, max(0.0, value.location.x / max(1, geo.size.width)))
                        }
                        .onEnded { value in
                            let ratio = min(1.0, max(0.0, value.location.x / max(1, geo.size.width)))
                            isDragging = false
                            onCommitSeek(ratio * totalDuration)
                        }
                )
            }
            .frame(height: 14)

            Text(formatPlaybackTime(totalDuration))
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(VelarTheme.muted)
                .frame(width: 36, alignment: .leading)
        }
    }
}

struct MacCapsuleSlider: View {
    @Binding var value: Double
    @State private var isDragging = false

    var body: some View {
        GeometryReader { geo in
            let h: CGFloat = isDragging ? 6 : 4
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18)).frame(height: h)
                Capsule()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: max(h, geo.size.width * min(1, max(0, value))), height: h)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        value = min(1.0, max(0.0, drag.location.x / max(1, geo.size.width)))
                    }
                    .onEnded { _ in
                        isDragging = false
                    }
            )
        }
    }
}

struct MacAirPlayButton: NSViewRepresentable {
    func makeNSView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.isRoutePickerButtonBordered = false
        picker.setRoutePickerButtonColor(.lightGray, for: .normal)
        picker.setRoutePickerButtonColor(.white, for: .normalHighlighted)
        return picker
    }

    func updateNSView(_ nsView: AVRoutePickerView, context: Context) {}
}
