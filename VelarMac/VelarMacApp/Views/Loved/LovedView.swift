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

    @State private var selectedFilter: Filter

    init(initialFilter: Filter = .loved) {
        _selectedFilter = State(initialValue: initialFilter)
    }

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
            LazyVStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("PERSONAL VAULT")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(selectedFilter.rawValue)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    if !activeList.isEmpty {
                        HStack(spacing: 10) {
                            Button {
                                if let first = activeList.first {
                                    playerManager.play(song: first, queue: activeList)
                                }
                            } label: {
                                Label("Play All", systemImage: "play.fill")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(VelarTheme.titanium, in: Capsule())
                                    .foregroundStyle(VelarTheme.obsidian)
                            }
                            .buttonStyle(.plain)

                            Button {
                                let shuffled = activeList.shuffled()
                                if let first = shuffled.first {
                                    playerManager.play(song: first, queue: shuffled)
                                }
                            } label: {
                                Label("Shuffle", systemImage: "shuffle")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(VelarTheme.elevated, in: Capsule())
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 24)

                Picker("Collection", selection: $selectedFilter) {
                    ForEach(Filter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
                .padding(.horizontal, 24)

                if activeList.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: selectedFilter == .loved ? "heart" : "arrow.down.circle")
                            .font(.system(size: 40))
                            .foregroundStyle(VelarTheme.muted)
                        Text(selectedFilter == .loved ? "No Loved Tracks Yet" : "No Offline Downloads")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text(selectedFilter == .loved
                             ? "Click the heart on any song to keep it here."
                             : "Download FLAC tracks for instant playback offline.")
                            .font(.caption)
                            .foregroundStyle(VelarTheme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 72)
                } else {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(activeList.enumerated()), id: \.element.id) { idx, song in
                            SongRowView(song: song, queue: activeList, index: idx + 1)
                        }
                    }
                    .padding(.horizontal, 14)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
    }
}
