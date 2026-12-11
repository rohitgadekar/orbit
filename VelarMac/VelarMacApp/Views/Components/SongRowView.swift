import SwiftUI

struct SongRowView: View {
    let song: Song
    let queue: [Song]
    var index: Int? = nil

    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var isHovered = false
    @State private var showPlaylistPicker = false

    private var isActive: Bool {
        playerManager.currentSong?.id == song.id
    }

    private var isFav: Bool {
        catalogService.favouriteIds.contains(song.id)
    }

    private var isDownloaded: Bool {
        offlineManager.isDownloaded(song.id)
    }

    private var isDownloading: Bool {
        offlineManager.isDownloading(song.id)
    }

    var body: some View {
        HStack(spacing: 12) {
            if let index {
                Group {
                    if isActive && playerManager.isPlaying {
                        Image(systemName: "waveform")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(VelarTheme.titanium)
                    } else if isHovered {
                        Image(systemName: "play.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        Text("\(index)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(isActive ? VelarTheme.titanium : VelarTheme.muted)
                    }
                }
                .frame(width: 24)
            }

            CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 8, maxPixelSize: 120)
                .frame(width: 42, height: 42)
                .overlay {
                    if isActive {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(VelarTheme.titanium.opacity(0.6), lineWidth: 1.5)
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(song.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isActive ? VelarTheme.titanium : .white)
                        .lineLimit(1)

                    if isDownloaded {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color(hex: "#60A5FA"))
                    }
                }

                HStack(spacing: 6) {
                    Text(song.artistDisplayName)
                        .font(.caption)
                        .foregroundStyle(VelarTheme.muted)
                        .lineLimit(1)

                    Text(song.shortFormatBadge)
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(VelarTheme.elevated, in: Capsule())
                        .foregroundStyle(VelarTheme.titanium.opacity(0.8))
                }
            }

            Spacer(minLength: 12)

            if let albumTitle = song.album?.title, !albumTitle.isEmpty {
                Text(albumTitle)
                    .font(.caption)
                    .foregroundStyle(VelarTheme.muted)
                    .lineLimit(1)
                    .frame(maxWidth: 180, alignment: .trailing)
            }

            if let dur = song.durationSeconds, dur > 0 {
                Text(formatPlaybackTime(dur))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(VelarTheme.muted)
                    .frame(width: 44, alignment: .trailing)
            }

            if isDownloading {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 28)
            } else {
                Button {
                    Task { await offlineManager.toggleDownload(song: song) }
                } label: {
                    Image(systemName: isDownloaded ? "checkmark.circle.fill" : "arrow.down.circle")
                        .font(.subheadline)
                        .foregroundStyle(isDownloaded ? Color(hex: "#60A5FA") : VelarTheme.muted.opacity(isHovered ? 1 : 0.6))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
            }

            Button {
                Task { await catalogService.toggleFavourite(songId: song.id) }
            } label: {
                Image(systemName: isFav ? "heart.fill" : "heart")
                    .font(.subheadline)
                    .foregroundStyle(isFav ? VelarTheme.lovedRed : VelarTheme.muted.opacity(isHovered ? 1 : 0.7))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            isActive
                ? VelarTheme.elevated
                : (isHovered ? VelarTheme.surfaceHover.opacity(0.75) : Color.clear),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            if isActive {
                playerManager.togglePlayPause()
            } else {
                playerManager.play(song: song, queue: queue)
            }
        }
        .contextMenu {
            Button {
                playerManager.play(song: song, queue: queue)
            } label: {
                Label("Play Now", systemImage: "play.fill")
            }

            Button {
                Task { await catalogService.toggleFavourite(songId: song.id) }
            } label: {
                Label(isFav ? "Remove from Loved" : "Love Track", systemImage: isFav ? "heart.slash" : "heart")
            }

            Menu("Add to Playlist") {
                if catalogService.playlists.isEmpty {
                    Text("No playlists yet")
                } else {
                    ForEach(catalogService.playlists) { playlist in
                        Button(playlist.name) {
                            Task { await catalogService.addSongToPlaylist(playlistId: playlist.id, song: song) }
                        }
                    }
                }
            }

            Button {
                Task { await offlineManager.toggleDownload(song: song) }
            } label: {
                Label(isDownloaded ? "Remove Download" : "Download Offline", systemImage: isDownloaded ? "trash" : "arrow.down.circle")
            }
        }
    }
}
