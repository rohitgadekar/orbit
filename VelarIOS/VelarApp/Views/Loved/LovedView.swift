import SwiftUI

struct LovedView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case loved = "Loved"
        case offline = "Offline"
        var id: String { rawValue }
    }

    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var selectedFilter: Filter = .loved

    private var lovedSongs: [Song] {
        let byId = Dictionary(uniqueKeysWithValues: catalogService.songs.map { ($0.id, $0) })
        let ordered = catalogService.recentFavouriteIds.compactMap { byId[$0] }
        if !ordered.isEmpty { return ordered }
        return catalogService.songs.filter { catalogService.favouriteIds.contains($0.id) }
    }

    private var offlineSongs: [Song] {
        Array(offlineManager.downloadedSongs.values).sorted { $0.title < $1.title }
    }

    private var activeList: [Song] {
        selectedFilter == .loved ? lovedSongs : offlineSongs
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                // Header matching HomeView
                VStack(alignment: .leading, spacing: 6) {
                    Text("PERSONAL VAULT")
                        .font(.caption.weight(.bold))
                        .tracking(2.0)
                        .foregroundStyle(VelarTheme.muted)

                    HStack(alignment: .firstTextBaseline) {
                        Text(selectedFilter.rawValue)
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(.white)

                        Spacer()

                        Text("\(activeList.count) TRACKS")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(VelarTheme.elevated, in: Capsule())
                            .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                            .foregroundStyle(VelarTheme.titanium)
                    }
                }
                .padding(.horizontal, 16)

                Picker("Collection", selection: $selectedFilter) {
                    ForEach(Filter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                if !activeList.isEmpty {
                    HStack(spacing: 12) {
                        Button {
                            if let first = activeList.first {
                                playerManager.play(song: first, queue: activeList)
                            }
                        } label: {
                            Label("Play All", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(VelarTheme.titanium, in: Capsule())
                                .foregroundStyle(VelarTheme.obsidian)
                        }

                        Button {
                            let shuffled = activeList.shuffled()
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
                    .padding(.horizontal, 16)
                }

                if activeList.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: selectedFilter == .loved ? "heart" : "arrow.down.circle")
                            .font(.system(size: 40))
                            .foregroundStyle(VelarTheme.muted)
                        Text(selectedFilter == .loved ? "No Loved Tracks Yet" : "No Offline Tracks")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text(selectedFilter == .loved
                             ? "Tap the heart on any song to keep it here."
                             : "Download FLAC tracks for gapless playback without internet.")
                            .font(.caption)
                            .foregroundStyle(VelarTheme.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 56)
                    .padding(.horizontal, 32)
                } else {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(activeList.enumerated()), id: \.element.id) { idx, song in
                            SongRowView(song: song, queue: activeList, index: idx + 1)
                        }
                    }
                    .padding(.horizontal, 6)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}
