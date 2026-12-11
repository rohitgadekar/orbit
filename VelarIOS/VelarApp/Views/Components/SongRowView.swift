import SwiftUI

struct SongRowView: View {
    let song: Song
    let queue: [Song]
    var index: Int? = nil

    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var playerManager: AudioPlayerManager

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
        Button {
            let impact = UIImpactFeedbackGenerator(style: .light)
            impact.impactOccurred()
            playerManager.play(song: song, queue: queue)
        } label: {
            HStack(spacing: 12) {
                if let index {
                    Group {
                        if isActive && playerManager.isPlaying {
                            Image(systemName: "waveform")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(VelarTheme.titanium)
                        } else {
                            Text("\(index)")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(isActive ? VelarTheme.titanium : VelarTheme.muted)
                        }
                    }
                    .frame(width: 24)
                }

                CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 10)
                    .frame(width: 50, height: 50)
                    .overlay {
                        if isActive {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(VelarTheme.titanium.opacity(0.6), lineWidth: 1.5)
                        }
                    }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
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
                            .font(.system(size: 8, weight: .bold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(VelarTheme.elevated, in: Capsule())
                            .foregroundStyle(VelarTheme.titanium.opacity(0.8))
                    }
                }

                Spacer(minLength: 8)

                if isDownloading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(VelarTheme.titanium)
                } else {
                    Button {
                        let impact = UIImpactFeedbackGenerator(style: .soft)
                        impact.impactOccurred()
                        Task { await catalogService.toggleFavourite(songId: song.id) }
                    } label: {
                        Image(systemName: isFav ? "heart.fill" : "heart")
                            .font(.subheadline)
                            .foregroundStyle(isFav ? VelarTheme.lovedRed : VelarTheme.muted)
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(
                isActive ? VelarTheme.elevated.opacity(0.9) : Color.clear,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

            Button {
                showPlaylistPicker = true
            } label: {
                Label("Add to Playlist", systemImage: "text.badge.plus")
            }

            Button {
                Task { await offlineManager.toggleDownload(song: song) }
            } label: {
                Label(isDownloaded ? "Remove Download" : "Download Offline", systemImage: isDownloaded ? "trash" : "arrow.down.circle")
            }
        }
        .sheet(isPresented: $showPlaylistPicker) {
            AddToPlaylistSheet(song: song)
                .presentationDetents([.medium])
        }
    }
}

struct AddToPlaylistSheet: View {
    let song: Song
    @EnvironmentObject private var catalogService: CatalogService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if catalogService.playlists.isEmpty {
                    Text("No playlists yet. Create one in the Playlists tab.")
                        .foregroundStyle(VelarTheme.muted)
                        .listRowBackground(VelarTheme.surface)
                } else {
                    ForEach(catalogService.playlists) { playlist in
                        Button {
                            Task {
                                await catalogService.addSongToPlaylist(playlistId: playlist.id, song: song)
                                dismiss()
                            }
                        } label: {
                            HStack {
                                Image(systemName: "music.note.list")
                                    .foregroundStyle(VelarTheme.titanium)
                                Text(playlist.name)
                                    .foregroundStyle(.white)
                            }
                        }
                        .listRowBackground(VelarTheme.surface)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(VelarTheme.obsidian)
            .navigationTitle("Add to Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
