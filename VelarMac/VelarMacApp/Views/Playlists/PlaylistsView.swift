import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject private var catalogService: CatalogService

    @State private var showCreateSheet = false
    @State private var newPlaylistName = ""
    @State private var isCreating = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("YOUR CURATION")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text("Playlists")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Button {
                        showCreateSheet = true
                    } label: {
                        Label("New Playlist", systemImage: "plus")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(VelarTheme.titanium, in: Capsule())
                            .foregroundStyle(VelarTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)

                if catalogService.playlists.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 42))
                            .foregroundStyle(VelarTheme.muted)
                        Text("No Playlists Yet")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("Create a playlist to organize your favourite FLAC tracks.")
                            .font(.caption)
                            .foregroundStyle(VelarTheme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 80)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 18)], spacing: 20) {
                        ForEach(catalogService.playlists) { playlist in
                            NavigationLink {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    CoverImageView(
                                        url: playlist.coverUrl.flatMap(URL.init(string:)),
                                        title: playlist.name,
                                        cornerRadius: 14
                                    )
                                    .aspectRatio(1, contentMode: .fit)

                                    Text(playlist.name)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)

                                    Text("Personal Playlist")
                                        .font(.caption)
                                        .foregroundStyle(VelarTheme.muted)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(role: .destructive) {
                                    Task { await catalogService.deletePlaylist(id: playlist.id) }
                                } label: {
                                    Label("Delete Playlist", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
        .sheet(isPresented: $showCreateSheet) {
            VStack(alignment: .leading, spacing: 16) {
                Text("New Playlist")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                TextField("e.g. Late Night Hi-Res", text: $newPlaylistName)
                    .textFieldStyle(.roundedBorder)

                HStack {
                    Spacer()
                    Button("Cancel") {
                        showCreateSheet = false
                    }
                    Button("Create") {
                        Task {
                            isCreating = true
                            _ = await catalogService.createPlaylist(name: newPlaylistName)
                            isCreating = false
                            newPlaylistName = ""
                            showCreateSheet = false
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(newPlaylistName.trimmingCharacters(in: .whitespaces).isEmpty || isCreating)
                }
            }
            .padding(22)
            .frame(width: 340)
            .background(VelarTheme.surface)
        }
    }
}

struct PlaylistDetailView: View {
    let playlist: Playlist

    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var songs: [Song] = []
    @State private var isLoading = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .bottom, spacing: 22) {
                    CoverImageView(
                        url: songs.first?.resolvedCoverURL ?? playlist.coverUrl.flatMap(URL.init(string:)),
                        title: playlist.name,
                        cornerRadius: 18,
                        maxPixelSize: 600
                    )
                    .frame(width: 200, height: 200)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("PLAYLIST")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(playlist.name)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)

                        if !songs.isEmpty {
                            HStack(spacing: 12) {
                                Button {
                                    if let first = songs.first {
                                        playerManager.play(song: first, queue: songs)
                                    }
                                } label: {
                                    Label("Play", systemImage: "play.fill")
                                        .font(.subheadline.weight(.bold))
                                        .padding(.horizontal, 22)
                                        .padding(.vertical, 10)
                                        .background(VelarTheme.titanium, in: Capsule())
                                        .foregroundStyle(VelarTheme.obsidian)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    let shuffled = songs.shuffled()
                                    if let first = shuffled.first {
                                        playerManager.play(song: first, queue: shuffled)
                                    }
                                } label: {
                                    Label("Shuffle", systemImage: "shuffle")
                                        .font(.subheadline.weight(.bold))
                                        .padding(.horizontal, 22)
                                        .padding(.vertical, 10)
                                        .background(VelarTheme.elevated, in: Capsule())
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)

                if isLoading {
                    ProgressView()
                        .tint(VelarTheme.titanium)
                        .padding(.horizontal, 24)
                } else if songs.isEmpty {
                    Text("Right-click any song to add it to this playlist.")
                        .font(.subheadline)
                        .foregroundStyle(VelarTheme.muted)
                        .padding(.horizontal, 24)
                } else {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(songs.enumerated()), id: \.element.id) { idx, song in
                            SongRowView(song: song, queue: songs, index: idx + 1)
                        }
                    }
                    .padding(.horizontal, 14)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
        .task(id: playlist.id) {
            isLoading = true
            songs = await catalogService.fetchSongsInPlaylist(playlistId: playlist.id)
            isLoading = false
        }
    }
}
