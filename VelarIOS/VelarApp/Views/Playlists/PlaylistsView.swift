import SwiftUI

struct PlaylistsView: View {
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var showCreateSheet = false
    @State private var newPlaylistName = ""
    @State private var isCreating = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                // Header matching HomeView
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR CURATION")
                        .font(.caption.weight(.bold))
                        .tracking(2.0)
                        .foregroundStyle(VelarTheme.muted)

                    HStack(alignment: .firstTextBaseline) {
                        Text("Playlists")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(.white)

                        Spacer()

                        Button {
                            showCreateSheet = true
                        } label: {
                            Label("New", systemImage: "plus")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(VelarTheme.titanium, in: Capsule())
                                .foregroundStyle(VelarTheme.obsidian)
                        }
                    }
                }
                .padding(.horizontal, 16)

                if catalogService.playlists.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 40))
                            .foregroundStyle(VelarTheme.muted)
                        Text("No Playlists Yet")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("Create a playlist to organize your favourite FLAC tracks.")
                            .font(.caption)
                            .foregroundStyle(VelarTheme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 64)
                    .padding(.horizontal, 24)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(catalogService.playlists) { playlist in
                            NavigationLink {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                HStack(spacing: 14) {
                                    CoverImageView(
                                        url: playlist.coverUrl.flatMap(URL.init(string:)),
                                        title: playlist.name,
                                        cornerRadius: 12
                                    )
                                    .frame(width: 58, height: 58)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(playlist.name)
                                            .font(.headline)
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text("Personal Playlist")
                                            .font(.caption)
                                            .foregroundStyle(VelarTheme.muted)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(VelarTheme.muted)
                                }
                                .padding(10)
                                .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(VelarTheme.subtleBorder, lineWidth: 1)
                                )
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
                    .padding(.horizontal, 16)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await catalogService.refresh(force: true)
        }
        .sheet(isPresented: $showCreateSheet) {
            NavigationStack {
                Form {
                    Section("Playlist Name") {
                        TextField("e.g. Late Night Hi-Res", text: $newPlaylistName)
                            .foregroundStyle(.white)
                    }
                    .listRowBackground(VelarTheme.surface)
                }
                .scrollContentBackground(.hidden)
                .background(VelarTheme.obsidian)
                .navigationTitle("New Playlist")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showCreateSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            Task {
                                isCreating = true
                                _ = await catalogService.createPlaylist(name: newPlaylistName)
                                isCreating = false
                                newPlaylistName = ""
                                showCreateSheet = false
                            }
                        }
                        .disabled(newPlaylistName.trimmingCharacters(in: .whitespaces).isEmpty || isCreating)
                    }
                }
            }
            .presentationDetents([.height(240)])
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
            VStack(spacing: 18) {
                CoverImageView(
                    url: songs.first?.resolvedCoverURL ?? playlist.coverUrl.flatMap(URL.init(string:)),
                    title: playlist.name,
                    cornerRadius: 22,
                    maxPixelSize: 600
                )
                .frame(width: 190, height: 190)

                Text(playlist.name)
                    .font(.title2.weight(.bold))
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
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(VelarTheme.titanium, in: Capsule())
                                .foregroundStyle(VelarTheme.obsidian)
                        }

                        Button {
                            let shuffled = songs.shuffled()
                            if let first = shuffled.first {
                                playerManager.play(song: first, queue: shuffled)
                            }
                        } label: {
                            Label("Shuffle", systemImage: "shuffle")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(VelarTheme.elevated, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.horizontal, 20)
                }

                if isLoading {
                    ProgressView()
                        .tint(VelarTheme.titanium)
                        .padding(.top, 24)
                } else if songs.isEmpty {
                    Text("Add tracks to this playlist from any song's long-press menu.")
                        .font(.caption)
                        .foregroundStyle(VelarTheme.muted)
                        .padding(.top, 24)
                } else {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(songs.enumerated()), id: \.element.id) { idx, song in
                            SongRowView(song: song, queue: songs, index: idx + 1)
                        }
                    }
                    .padding(.horizontal, 6)
                }
            }
            .padding(.top, 16)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .task {
            isLoading = true
            songs = await catalogService.fetchSongsInPlaylist(playlistId: playlist.id)
            isLoading = false
        }
    }
}
