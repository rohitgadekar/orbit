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
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var selectedSection: SectionTab = .songs
    @State private var searchText: String = ""
    @State private var songSort: SongSortOption = .lastAdded
    @State private var albumSort: AlbumSortOption = .titleAsc
    @State private var artistSort: ArtistSortOption = .nameAsc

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

    private var currentCountLabel: String {
        switch selectedSection {
        case .songs: return "\(filteredSongs.count) \(filteredSongs.count == 1 ? "song" : "songs")"
        case .albums: return "\(filteredAlbums.count) \(filteredAlbums.count == 1 ? "album" : "albums")"
        case .artists: return "\(filteredArtists.count) \(filteredArtists.count == 1 ? "artist" : "artists")"
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                // Header matching HomeView
                VStack(alignment: .leading, spacing: 6) {
                    Text("BROWSE CATALOG")
                        .font(.caption.weight(.bold))
                        .tracking(2.0)
                        .foregroundStyle(VelarTheme.muted)

                    HStack(alignment: .firstTextBaseline) {
                        Text("Library")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(.white)

                        Spacer()

                        Text("\(catalogService.songs.count) TRACKS")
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

                // Sleek Search Pill
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.subheadline)
                        .foregroundStyle(VelarTheme.muted)

                    TextField("Search songs, artists, albums", text: $searchText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .foregroundStyle(.white)

                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(VelarTheme.muted)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(VelarTheme.inputBackground, in: Capsule())
                .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                .padding(.horizontal, 16)

                Picker("Library Section", selection: $selectedSection) {
                    ForEach(SectionTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                // Sort By Bar
                sortBar
                    .padding(.horizontal, 16)

                switch selectedSection {
                case .songs:
                    LazyVStack(spacing: 4) {
                        ForEach(filteredSongs) { song in
                            SongRowView(song: song, queue: filteredSongs)
                        }
                    }
                    .padding(.horizontal, 6)

                case .albums:
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
                        spacing: 18
                    ) {
                        ForEach(filteredAlbums) { album in
                            NavigationLink {
                                AlbumDetailView(album: album)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    CoverImageView(
                                        url: album.coverUrl.flatMap(URL.init(string:)),
                                        title: album.title,
                                        cornerRadius: 16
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
                    .padding(.horizontal, 16)

                case .artists:
                    LazyVStack(spacing: 10) {
                        ForEach(filteredArtists) { artist in
                            NavigationLink {
                                ArtistDetailView(artist: artist)
                            } label: {
                                HStack(spacing: 14) {
                                    CoverImageView(
                                        url: artist.imageUrl.flatMap(URL.init(string:)),
                                        title: artist.name,
                                        isCircular: true
                                    )
                                    .frame(width: 56, height: 56)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(artist.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text("\(artist.trackCount) \(artist.trackCount == 1 ? "track" : "tracks")")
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
                            }
                            .buttonStyle(.plain)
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
        .scrollDismissesKeyboard(.interactively)
        .refreshable {
            await catalogService.refresh(force: true)
        }
    }

    @ViewBuilder
    private var sortBar: some View {
        HStack(spacing: 8) {
            Text(currentCountLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(VelarTheme.muted)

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
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 10, weight: .bold))
                    Text(activeSortLabel)
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(VelarTheme.elevated, in: Capsule())
                .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                .foregroundStyle(.white)
            }
        }
    }

    private var activeSortLabel: String {
        switch selectedSection {
        case .songs: return songSort.rawValue
        case .albums: return albumSort.rawValue
        case .artists: return artistSort.rawValue
        }
    }
}

struct AlbumDetailView: View {
    let album: GroupedAlbum
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                CoverImageView(
                    url: album.coverUrl.flatMap(URL.init(string:)),
                    title: album.title,
                    cornerRadius: 24,
                    maxPixelSize: 600
                )
                .frame(width: 220, height: 220)
                .shadow(color: .black.opacity(0.5), radius: 24, y: 12)

                VStack(spacing: 6) {
                    Text(album.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Text("\(album.artistName) • \(album.songs.count) tracks")
                        .font(.subheadline)
                        .foregroundStyle(VelarTheme.muted)
                }

                HStack(spacing: 12) {
                    Button {
                        if let first = album.songs.first {
                            playerManager.play(song: first, queue: album.songs)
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
                        let shuffled = album.songs.shuffled()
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

                LazyVStack(spacing: 4) {
                    ForEach(Array(album.songs.enumerated()), id: \.element.id) { idx, song in
                        SongRowView(song: song, queue: album.songs, index: idx + 1)
                    }
                }
                .padding(.horizontal, 6)
            }
            .padding(.top, 16)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ArtistDetailView: View {
    let artist: ParsedArtist
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 14) {
                    CoverImageView(
                        url: artist.imageUrl.flatMap(URL.init(string:)),
                        title: artist.name,
                        isCircular: true,
                        maxPixelSize: 500
                    )
                    .frame(width: 170, height: 170)
                    .overlay(Circle().stroke(VelarTheme.subtleBorder, lineWidth: 1.5))

                    Text(artist.name)
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text("\(artist.trackCount) \(artist.trackCount == 1 ? "track" : "tracks") • \(artist.totalPlays) plays")
                        .font(.caption.weight(.semibold))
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
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(VelarTheme.titanium, in: Capsule())
                                    .foregroundStyle(VelarTheme.obsidian)
                            }

                            Button {
                                let shuffled = artist.songs.shuffled()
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
                }
                .frame(maxWidth: .infinity)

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
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 16)
                }

                if !artist.songs.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Tracks")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)

                        LazyVStack(spacing: 4) {
                            ForEach(Array(artist.songs.enumerated()), id: \.element.id) { idx, song in
                                SongRowView(song: song, queue: artist.songs, index: idx + 1)
                            }
                        }
                        .padding(.horizontal, 6)
                    }
                }
            }
            .padding(.top, 16)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SmartMixDetailView: View {
    let mix: SmartMix
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                CoverImageView(
                    url: mix.songs.first?.resolvedCoverURL,
                    title: mix.title,
                    cornerRadius: 24,
                    maxPixelSize: 600
                )
                .frame(width: 210, height: 210)

                VStack(spacing: 6) {
                    Text(mix.title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                    Text(mix.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(VelarTheme.muted)
                }

                Button {
                    if let first = mix.songs.first {
                        playerManager.play(song: first, queue: mix.songs)
                    }
                } label: {
                    Label("Play Mix", systemImage: "play.fill")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(VelarTheme.titanium, in: Capsule())
                        .foregroundStyle(VelarTheme.obsidian)
                }

                LazyVStack(spacing: 4) {
                    ForEach(Array(mix.songs.enumerated()), id: \.element.id) { idx, song in
                        SongRowView(song: song, queue: mix.songs, index: idx + 1)
                    }
                }
                .padding(.horizontal, 6)
            }
            .padding(.top, 16)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
    }
}
