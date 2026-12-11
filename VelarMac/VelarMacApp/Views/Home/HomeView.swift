import SwiftUI

struct HomeView: View {
    enum HomeFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case mixes = "Mixes"
        case releases = "Releases"
        case onRepeat = "On Repeat"

        var id: String { rawValue }
    }

    @EnvironmentObject private var authService: AuthService
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var selectedFilter: HomeFilter = .all

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Late night listening"
        }
    }

    private var firstName: String {
        if let name = authService.profile?.displayName?.split(separator: " ").first {
            return String(name)
        }
        return authService.session?.email?.components(separatedBy: "@").first ?? "Listener"
    }

    private var jumpBackIn: [Song] {
        var seenIds = Set<String>()
        var seenTitles = Set<String>()
        var result: [Song] = []
        for song in catalogService.recentlyPlayed {
            let titleKey = song.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if !seenIds.contains(song.id) && !seenTitles.contains(titleKey) {
                seenIds.insert(song.id)
                seenTitles.insert(titleKey)
                result.append(song)
                if result.count >= 6 { break }
            }
        }
        return result
    }

    private var latestReleases: [Song] {
        var seen = Set<String>()
        var list: [Song] = []
        for song in catalogService.songs {
            let key = song.album?.title ?? song.id
            if !seen.contains(key) {
                seen.insert(key)
                list.append(song)
                if list.count >= 12 { break }
            }
        }
        return list
    }

    private var latestAlbums: [GroupedAlbum] {
        var seen = Set<String>()
        var ordered: [GroupedAlbum] = []
        let allAlbums = Dictionary(uniqueKeysWithValues: catalogService.groupedAlbums().map { ($0.id, $0) })
        for song in catalogService.songs {
            guard let title = song.album?.title.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
                continue
            }
            let key = song.album?.id ?? title.lowercased()
            if !seen.contains(key), let album = allAlbums[key] {
                seen.insert(key)
                ordered.append(album)
                if ordered.count >= 12 { break }
            }
        }
        return ordered
    }

    private var suggestedTracks: [Song] {
        var seen = Set<String>()
        var list: [Song] = []
        let recentIds = Set(jumpBackIn.map(\.id))
        let sorted = catalogService.songs.sorted { $0.playCount > $1.playCount }
        for song in sorted {
            let titleKey = song.title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if !recentIds.contains(song.id) && !seen.contains(titleKey) {
                seen.insert(titleKey)
                list.append(song)
                if list.count >= 18 { break }
            }
        }
        return list
    }

    private var newestTracks: [Song] {
        Array(catalogService.songs.prefix(20))
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                // Header
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(greeting.uppercased())
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(firstName)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        Text("24-BIT FLAC")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(VelarTheme.elevated, in: Capsule())
                            .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                            .foregroundStyle(VelarTheme.titanium)

                        Button {
                            Task { await catalogService.refresh(force: true) }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.caption.weight(.bold))
                                .padding(8)
                                .background(VelarTheme.elevated, in: Circle())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .help("Refresh Catalog")
                    }
                }
                .padding(.horizontal, 24)

                // Filter Chips
                HStack(spacing: 8) {
                    ForEach(HomeFilter.allCases) { filter in
                        Button {
                            selectedFilter = filter
                        } label: {
                            Text(filter.rawValue)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 7)
                                .background(
                                    selectedFilter == filter ? VelarTheme.titanium : VelarTheme.elevated,
                                    in: Capsule()
                                )
                                .foregroundStyle(
                                    selectedFilter == filter ? VelarTheme.obsidian : .white
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 24)

                // Jump Back In
                if (selectedFilter == .all || selectedFilter == .onRepeat) && !jumpBackIn.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("Jump Back In")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                            ForEach(jumpBackIn) { song in
                                Button {
                                    playerManager.play(song: song, queue: jumpBackIn)
                                } label: {
                                    HStack(spacing: 12) {
                                        CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 10)
                                            .frame(width: 52, height: 52)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(song.title)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(song.artistDisplayName)
                                                .font(.caption)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(8)
                                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(VelarTheme.subtleBorder, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Smart Mixes
                let mixes = catalogService.smartMixes()
                if (selectedFilter == .all || selectedFilter == .mixes) && !mixes.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("Made For You")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(mixes) { mix in
                                    NavigationLink {
                                        SmartMixDetailView(mix: mix)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            ZStack(alignment: .bottomLeading) {
                                                CoverImageView(
                                                    url: mix.songs.first?.resolvedCoverURL,
                                                    title: mix.title,
                                                    cornerRadius: 16
                                                )
                                                .frame(width: 184, height: 184)

                                                LinearGradient(
                                                    colors: [.clear, Color.black.opacity(0.75)],
                                                    startPoint: .center,
                                                    endPoint: .bottom
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                                Text(mix.title)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(.white)
                                                    .padding(12)
                                            }
                                            Text(mix.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                                .frame(width: 184, alignment: .leading)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Latest Arrivals
                if (selectedFilter == .all || selectedFilter == .releases) && !latestReleases.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("Latest Arrivals")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(latestReleases) { song in
                                    Button {
                                        playerManager.play(song: song, queue: latestReleases)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 14)
                                                .frame(width: 156, height: 156)
                                            Text(song.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(song.artistDisplayName)
                                                .font(.caption)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 156, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Suggested / Latest Albums on Mixes & Releases filters
                if (selectedFilter == .mixes || selectedFilter == .releases) && !latestAlbums.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader(selectedFilter == .releases ? "Latest Albums" : "Suggested Albums")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
                                ForEach(latestAlbums) { album in
                                    NavigationLink {
                                        AlbumDetailView(album: album)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            CoverImageView(
                                                url: album.coverUrl.flatMap(URL.init(string:)),
                                                title: album.title,
                                                cornerRadius: 14
                                            )
                                            .frame(width: 156, height: 156)

                                            Text(album.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)

                                            Text("\(album.artistName) • \(album.songs.count) tracks")
                                                .font(.caption)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 156, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Artists
                let artists = Array(catalogService.parsedArtists().prefix(12))
                if (selectedFilter == .all || selectedFilter == .mixes) && !artists.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader(selectedFilter == .mixes ? "Artists You Might Love" : "Artists")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 18) {
                                ForEach(artists) { artist in
                                    NavigationLink {
                                        ArtistDetailView(artist: artist)
                                    } label: {
                                        VStack(spacing: 8) {
                                            CoverImageView(
                                                url: artist.imageUrl.flatMap(URL.init(string:)),
                                                title: artist.name,
                                                isCircular: true
                                            )
                                            .frame(width: 108, height: 108)
                                            .overlay(Circle().stroke(VelarTheme.subtleBorder, lineWidth: 1))

                                            Text(artist.name)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                                .frame(width: 108)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Songs List
                if selectedFilter == .releases {
                    if !newestTracks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionHeader("Latest Release Tracks")
                            VStack(spacing: 2) {
                                ForEach(Array(newestTracks.enumerated()), id: \.element.id) { idx, song in
                                    SongRowView(song: song, queue: newestTracks, index: idx + 1)
                                }
                            }
                            .padding(.horizontal, 14)
                        }
                    }
                } else if !suggestedTracks.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader(selectedFilter == .mixes ? "Suggested Songs" : "Suggested For You")
                        VStack(spacing: 2) {
                            ForEach(Array(suggestedTracks.enumerated()), id: \.element.id) { idx, song in
                                SongRowView(song: song, queue: suggestedTracks, index: idx + 1)
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
    }
}
