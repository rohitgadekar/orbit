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
        // Order albums by newest track appearance in catalogService.songs (already ordered created_at desc)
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
            LazyVStack(alignment: .leading, spacing: 26) {
                // Header Greeting
                VStack(alignment: .leading, spacing: 6) {
                    Text(greeting.uppercased())
                        .font(.caption.weight(.bold))
                        .tracking(2.0)
                        .foregroundStyle(VelarTheme.muted)

                    HStack(alignment: .firstTextBaseline) {
                        Text(firstName)
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(.white)

                        Spacer()

                        Text("24-BIT FLAC")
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

                // Filter Chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(HomeFilter.allCases) { filter in
                            Button {
                                selectedFilter = filter
                            } label: {
                                Text(filter.rawValue)
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(
                                        selectedFilter == filter ? VelarTheme.titanium : VelarTheme.elevated,
                                        in: Capsule()
                                    )
                                    .foregroundStyle(
                                        selectedFilter == filter ? VelarTheme.obsidian : .white
                                    )
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // 1. Jump Back In (2-column compact cards)
                if (selectedFilter == .all || selectedFilter == .onRepeat) && !jumpBackIn.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("Jump Back In")
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(jumpBackIn) { song in
                                Button {
                                    playerManager.play(song: song, queue: jumpBackIn)
                                } label: {
                                    HStack(spacing: 10) {
                                        CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 10)
                                            .frame(width: 48, height: 48)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(song.title)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(song.artistDisplayName)
                                                .font(.caption2)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(6)
                                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(VelarTheme.subtleBorder, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                // 2. Smart Mixes (Made For You)
                let mixes = catalogService.smartMixes()
                if (selectedFilter == .all || selectedFilter == .mixes) && !mixes.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("Made For You")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(mixes) { mix in
                                    NavigationLink {
                                        SmartMixDetailView(mix: mix)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 10) {
                                            ZStack(alignment: .bottomLeading) {
                                                CoverImageView(
                                                    url: mix.songs.first?.resolvedCoverURL,
                                                    title: mix.title,
                                                    cornerRadius: 18
                                                )
                                                .frame(width: 170, height: 170)

                                                LinearGradient(
                                                    colors: [.clear, Color.black.opacity(0.75)],
                                                    startPoint: .center,
                                                    endPoint: .bottom
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                                                Text(mix.title)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(.white)
                                                    .padding(12)
                                            }
                                            Text(mix.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                                .frame(width: 170, alignment: .leading)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // 3. Latest Releases (Singles / Arrivals)
                if (selectedFilter == .all || selectedFilter == .releases) && !latestReleases.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader("Latest Arrivals")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(latestReleases) { song in
                                    Button {
                                        playerManager.play(song: song, queue: latestReleases)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 16)
                                                .frame(width: 148, height: 148)
                                            Text(song.title)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(song.artistDisplayName)
                                                .font(.caption2)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 148, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // 3b. Albums Carousel (shown on All, Mixes, and Releases so every view feels full & curated)
                if (selectedFilter == .mixes || selectedFilter == .releases) && !latestAlbums.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader(selectedFilter == .releases ? "Latest Albums" : "Suggested Albums")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(latestAlbums) { album in
                                    NavigationLink {
                                        AlbumDetailView(album: album)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            CoverImageView(
                                                url: album.coverUrl.flatMap(URL.init(string:)),
                                                title: album.title,
                                                cornerRadius: 16
                                            )
                                            .frame(width: 148, height: 148)

                                            Text(album.title)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)

                                            Text("\(album.artistName) • \(album.songs.count) tracks")
                                                .font(.caption2)
                                                .foregroundStyle(VelarTheme.muted)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 148, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // 4. Top Artists
                let artists = Array(catalogService.parsedArtists().prefix(12))
                if (selectedFilter == .all || selectedFilter == .mixes) && !artists.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionHeader(selectedFilter == .mixes ? "Artists You Might Love" : "Artists")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 16) {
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
                                            .frame(width: 96, height: 96)
                                            .overlay(Circle().stroke(VelarTheme.subtleBorder, lineWidth: 1))

                                            Text(artist.name)
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                                .frame(width: 96)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }

                // 5. Track Lists (Suggested For You on All/Mixes/On Repeat; Latest Tracks on Releases)
                if selectedFilter == .releases {
                    if !newestTracks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            sectionHeader("Latest Release Tracks")
                            VStack(spacing: 4) {
                                ForEach(newestTracks) { song in
                                    SongRowView(song: song, queue: newestTracks)
                                }
                            }
                            .padding(.horizontal, 6)
                        }
                    }
                } else if !suggestedTracks.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader(selectedFilter == .mixes ? "Suggested Songs" : "Suggested For You")
                        VStack(spacing: 4) {
                            ForEach(suggestedTracks) { song in
                                SongRowView(song: song, queue: suggestedTracks)
                            }
                        }
                        .padding(.horizontal, 6)
                    }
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
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
    }
}
