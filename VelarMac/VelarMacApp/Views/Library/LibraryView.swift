import SwiftUI

struct LibraryView: View {
    enum SectionTab: String, CaseIterable, Identifiable {
        case songs = "Songs"
        case albums = "Albums"
        case artists = "Artists"
        var id: String { rawValue }
    }

    enum SongSortOption: String, CaseIterable, Identifiable {
        case lastAdded = "Last Added"
        case titleAsc = "Title (A–Z)"
        case titleDesc = "Title (Z–A)"
        case artistAsc = "Artist (A–Z)"
        case mostPlayed = "Most Played"
        var id: String { rawValue }
    }

    enum AlbumSortOption: String, CaseIterable, Identifiable {
        case titleAsc = "Title (A–Z)"
        case titleDesc = "Title (Z–A)"
        case artistAsc = "Artist (A–Z)"
        case mostTracks = "Most Tracks"
        var id: String { rawValue }
    }

    enum ArtistSortOption: String, CaseIterable, Identifiable {
        case nameAsc = "Name (A–Z)"
        case nameDesc = "Name (Z–A)"
        case mostPlayed = "Most Played"
        case mostTracks = "Most Tracks"
        var id: String { rawValue }
    }

    @EnvironmentObject private var catalogService: CatalogService

    @State private var selectedSection: SectionTab
    @State private var searchText: String = ""
    @State private var songSort: SongSortOption = .lastAdded
    @State private var albumSort: AlbumSortOption = .titleAsc
    @State private var artistSort: ArtistSortOption = .nameAsc

    init(initialSection: SectionTab = .songs) {
        _selectedSection = State(initialValue: initialSection)
    }

    private var filteredSongs: [Song] {
        var list = catalogService.songs
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.title.lowercased().contains(q) ||
                $0.artistDisplayName.lowercased().contains(q) ||
                $0.albumDisplayTitle.lowercased().contains(q)
            }
        }

        switch songSort {
        case .lastAdded:
            return list.sorted { $0.createdAt > $1.createdAt }
        case .titleAsc:
            return list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .titleDesc:
            return list.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending }
        case .artistAsc:
            return list.sorted {
                let cmp = $0.artistDisplayName.localizedCaseInsensitiveCompare($1.artistDisplayName)
                if cmp == .orderedSame {
                    return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                }
                return cmp == .orderedAscending
            }
        case .mostPlayed:
            return list.sorted { $0.playCount > $1.playCount }
        }
    }

    private var filteredAlbums: [GroupedAlbum] {
        var albums = catalogService.groupedAlbums()
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            albums = albums.filter {
                $0.title.lowercased().contains(q) || $0.artistName.lowercased().contains(q)
            }
        }

        switch albumSort {
        case .titleAsc:
            return albums.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .titleDesc:
            return albums.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending }
        case .artistAsc:
            return albums.sorted { $0.artistName.localizedCaseInsensitiveCompare($1.artistName) == .orderedAscending }
        case .mostTracks:
            return albums.sorted { $0.songs.count > $1.songs.count }
        }
    }

    private var filteredArtists: [ParsedArtist] {
        var artists = catalogService.parsedArtists()
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            artists = artists.filter { $0.name.lowercased().contains(q) }
        }

        switch artistSort {
        case .nameAsc:
            return artists.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .nameDesc:
            return artists.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedDescending }
        case .mostPlayed:
            return artists.sorted { $0.totalPlays > $1.totalPlays }
        case .mostTracks:
            return artists.sorted { $0.trackCount > $1.trackCount }
        }
    }

    private var activeSortLabel: String {
        switch selectedSection {
        case .songs: return songSort.rawValue
        case .albums: return albumSort.rawValue
        case .artists: return artistSort.rawValue
        }
    }

    private var currentCountLabel: String {
        switch selectedSection {
        case .songs: return "\(filteredSongs.count) songs"
        case .albums: return "\(filteredAlbums.count) albums"
        case .artists: return "\(filteredArtists.count) artists"
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("BROWSE CATALOG")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(selectedSection.rawValue)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    Spacer()

                    Menu {
                        switch selectedSection {
                        case .songs:
                            ForEach(SongSortOption.allCases) { option in
                                Button {
                                    songSort = option
                                } label: {
                                    HStack {
                                        Text(option.rawValue)
                                        if songSort == option { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                        case .albums:
                            ForEach(AlbumSortOption.allCases) { option in
                                Button {
                                    albumSort = option
                                } label: {
                                    HStack {
                                        Text(option.rawValue)
                                        if albumSort == option { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                        case .artists:
                            ForEach(ArtistSortOption.allCases) { option in
                                Button {
                                    artistSort = option
                                } label: {
                                    HStack {
                                        Text(option.rawValue)
                                        if artistSort == option { Image(systemName: "checkmark") }
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 11, weight: .bold))
                            Text(activeSortLabel)
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(VelarTheme.elevated, in: Capsule())
                        .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                        .foregroundStyle(.white)
                    }
                    .menuStyle(.borderlessButton)
                }
                .padding(.horizontal, 24)

                HStack(spacing: 12) {
                    Picker("Section", selection: $selectedSection) {
                        ForEach(SectionTab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 280)

                    Spacer()

                    Text(currentCountLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VelarTheme.muted)
                }
                .padding(.horizontal, 24)

                switch selectedSection {
                case .songs:
                    LazyVStack(spacing: 2) {
                        ForEach(Array(filteredSongs.enumerated()), id: \.element.id) { idx, song in
                            SongRowView(song: song, queue: filteredSongs, index: idx + 1)
                        }
                    }
                    .padding(.horizontal, 14)

                case .albums:
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 165), spacing: 18)], spacing: 20) {
                        ForEach(filteredAlbums) { album in
                            NavigationLink {
                                AlbumDetailView(album: album)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    CoverImageView(
                                        url: album.coverUrl.flatMap(URL.init(string:)),
                                        title: album.title,
                                        cornerRadius: 14
                                    )
                                    .aspectRatio(1, contentMode: .fit)

                                    Text(album.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)

                                    Text("\(album.artistName) • \(album.songs.count) tracks")
                                        .font(.caption)
                                        .foregroundStyle(VelarTheme.muted)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 24)

                case .artists:
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 18)], spacing: 20) {
                        ForEach(filteredArtists) { artist in
                            NavigationLink {
                                ArtistDetailView(artist: artist)
                            } label: {
                                VStack(spacing: 10) {
                                    CoverImageView(
                                        url: artist.imageUrl.flatMap(URL.init(string:)),
                                        title: artist.name,
                                        isCircular: true
                                    )
                                    .aspectRatio(1, contentMode: .fit)
                                    .overlay(Circle().stroke(VelarTheme.subtleBorder, lineWidth: 1))

                                    VStack(spacing: 2) {
                                        Text(artist.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text("\(artist.trackCount) \(artist.trackCount == 1 ? "track" : "tracks")")
                                            .font(.caption)
                                            .foregroundStyle(VelarTheme.muted)
                                    }
                                }
                                .padding(10)
                                .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
        .searchable(text: $searchText, placement: .toolbar, prompt: "Search songs, artists, albums")
    }
}

struct AlbumDetailView: View {
    let album: GroupedAlbum
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .bottom, spacing: 22) {
                    CoverImageView(
                        url: album.coverUrl.flatMap(URL.init(string:)),
                        title: album.title,
                        cornerRadius: 18,
                        maxPixelSize: 600
                    )
                    .frame(width: 210, height: 210)
                    .shadow(color: .black.opacity(0.45), radius: 22, y: 10)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("ALBUM")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(album.title)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)

                        Text("\(album.artistName) • \(album.songs.count) tracks")
                            .font(.subheadline)
                            .foregroundStyle(VelarTheme.muted)

                        HStack(spacing: 12) {
                            Button {
                                if let first = album.songs.first {
                                    playerManager.play(song: first, queue: album.songs)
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
                                let shuffled = album.songs.shuffled()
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
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 24)

                LazyVStack(spacing: 2) {
                    ForEach(Array(album.songs.enumerated()), id: \.element.id) { idx, song in
                        SongRowView(song: song, queue: album.songs, index: idx + 1)
                    }
                }
                .padding(.horizontal, 14)
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
    }
}

struct ArtistDetailView: View {
    let artist: ParsedArtist
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .center, spacing: 22) {
                    CoverImageView(
                        url: artist.imageUrl.flatMap(URL.init(string:)),
                        title: artist.name,
                        isCircular: true,
                        maxPixelSize: 500
                    )
                    .frame(width: 180, height: 180)
                    .overlay(Circle().stroke(VelarTheme.subtleBorder, lineWidth: 1.5))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("ARTIST")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(artist.name)
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)

                        Text("\(artist.trackCount) \(artist.trackCount == 1 ? "track" : "tracks") • \(artist.totalPlays) plays")
                            .font(.subheadline)
                            .foregroundStyle(VelarTheme.muted)

                        if !artist.songs.isEmpty {
                            HStack(spacing: 12) {
                                Button {
                                    if let first = artist.songs.first {
                                        playerManager.play(song: first, queue: artist.songs)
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
                                    let shuffled = artist.songs.shuffled()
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
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(.horizontal, 24)

                if let bio = artist.bio?.trimmingCharacters(in: .whitespacesAndNewlines), !bio.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("About")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(bio)
                            .font(.subheadline)
                            .foregroundStyle(VelarTheme.muted)
                            .lineSpacing(4)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 24)
                }

                if !artist.songs.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tracks")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 24)

                        LazyVStack(spacing: 2) {
                            ForEach(Array(artist.songs.enumerated()), id: \.element.id) { idx, song in
                                SongRowView(song: song, queue: artist.songs, index: idx + 1)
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
}

struct SmartMixDetailView: View {
    let mix: SmartMix
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .bottom, spacing: 22) {
                    CoverImageView(
                        url: mix.songs.first?.resolvedCoverURL,
                        title: mix.title,
                        cornerRadius: 18,
                        maxPixelSize: 600
                    )
                    .frame(width: 200, height: 200)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("CURATED MIX")
                            .font(.caption.weight(.bold))
                            .tracking(2.0)
                            .foregroundStyle(VelarTheme.muted)

                        Text(mix.title)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)

                        Text(mix.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(VelarTheme.muted)

                        Button {
                            if let first = mix.songs.first {
                                playerManager.play(song: first, queue: mix.songs)
                            }
                        } label: {
                            Label("Play Mix", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 24)
                                .padding(.vertical, 10)
                                .background(VelarTheme.titanium, in: Capsule())
                                .foregroundStyle(VelarTheme.obsidian)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 24)

                LazyVStack(spacing: 2) {
                    ForEach(Array(mix.songs.enumerated()), id: \.element.id) { idx, song in
                        SongRowView(song: song, queue: mix.songs, index: idx + 1)
                    }
                }
                .padding(.horizontal, 14)
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
    }
}
