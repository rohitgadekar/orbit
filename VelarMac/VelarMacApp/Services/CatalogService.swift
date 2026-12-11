import Foundation

@MainActor
final class CatalogService: ObservableObject {
    @Published private(set) var songs: [Song] = []
    @Published private(set) var artists: [Artist] = []
    @Published private(set) var playlists: [Playlist] = []
    @Published private(set) var favouriteIds: Set<String> = []
    @Published private(set) var recentFavouriteIds: [String] = []
    @Published private(set) var recentlyPlayed: [Song] = []
    @Published private(set) var playlistSongsMap: [String: [Song]] = [:]
    @Published private(set) var isLoading: Bool = false
    @Published var errorMessage: String?

    private weak var authService: AuthService?

    private let preservedBandNames: Set<String> = [
        "simon & garfunkel",
        "earth, wind & fire",
        "above & beyond",
        "crosby, stills, nash & young",
        "hall & oates",
        "brooks & dunn",
        "dan + shay",
    ]

    init(authService: AuthService) {
        self.authService = authService
        loadCachedCatalog()
    }

    // MARK: - Refresh Catalog

    func refresh(force: Bool = false) async {
        guard AppConfig.isConfigured,
              let auth = authService,
              let userId = auth.userId,
              let token = await auth.validAccessToken() else {
            return
        }

        if songs.isEmpty || force {
            isLoading = true
        }
        errorMessage = nil
        defer { isLoading = false }

        do {
            async let fetchedSongs = fetchSongs(token: token)
            async let fetchedArtists = fetchArtists(token: token)
            async let fetchedPlaylists = fetchPlaylists(userId: userId, token: token)
            async let fetchedFavIds = fetchFavouriteIds(userId: userId, token: token)
            async let fetchedHistoryIds = fetchHistorySongIds(userId: userId, token: token)

            let (loadedSongs, loadedArtists, loadedPlaylists, loadedFavIds, loadedHistoryIds) = try await (
                fetchedSongs,
                fetchedArtists,
                fetchedPlaylists,
                fetchedFavIds,
                fetchedHistoryIds
            )

            // Deduplicate songs by id
            var seenIds = Set<String>()
            var uniqueSongs: [Song] = []
            for song in loadedSongs where !seenIds.contains(song.id) {
                seenIds.insert(song.id)
                uniqueSongs.append(song)
            }

            let byId = Dictionary(uniqueKeysWithValues: uniqueSongs.map { ($0.id, $0) })
            var played: [Song] = []
            var seenPlayed = Set<String>()
            for sid in loadedHistoryIds {
                if let song = byId[sid], !seenPlayed.contains(sid) {
                    seenPlayed.insert(sid)
                    played.append(song)
                }
            }

            songs = uniqueSongs
            artists = loadedArtists
            playlists = loadedPlaylists
            recentFavouriteIds = loadedFavIds
            favouriteIds = Set(loadedFavIds)
            recentlyPlayed = played

            saveCachedCatalog()
        } catch {
            if songs.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }

    func clearOnSignOut() {
        songs = []
        artists = []
        playlists = []
        favouriteIds = []
        recentFavouriteIds = []
        recentlyPlayed = []
        playlistSongsMap = [:]
        errorMessage = nil
        if let url = cacheFileURL {
            try? FileManager.default.removeItem(at: url)
        }
    }

    // MARK: - Derived Views (Artists, Albums, Smart Mixes)

    func parsedArtists() -> [ParsedArtist] {
        var map: [String: ParsedArtist] = [:]

        for song in songs {
            let rawArtist = song.artist?.name ?? "Unknown Artist"
            var credited = splitArtistNames(rawArtist)
            credited.append(contentsOf: extractArtistsFromTitle(song.title))
            var uniqueNames = Set<String>()

            for name in credited {
                let key = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                guard !key.isEmpty, !uniqueNames.contains(key) else { continue }
                uniqueNames.insert(key)

                if map[key] == nil {
                    let catalogMatch = artists.first { $0.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) == key }
                    map[key] = ParsedArtist(
                        id: catalogMatch?.id ?? "artist-\(key)",
                        name: catalogMatch?.name ?? name,
                        imageUrl: catalogMatch?.imageUrl,
                        bio: catalogMatch?.bio,
                        songs: [],
                        totalPlays: 0
                    )
                }

                if var existing = map[key], !existing.songs.contains(where: { $0.id == song.id }) {
                    existing.songs.append(song)
                    existing.totalPlays += song.playCount
                    map[key] = existing
                }
            }
        }

        for artist in artists {
            let names = splitArtistNames(artist.name)
            let isSingle = names.count == 1
            for name in names {
                let key = name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                guard !key.isEmpty else { continue }

                if var existing = map[key] {
                    if isSingle {
                        if let img = artist.imageUrl, !img.isEmpty { existing.imageUrl = img }
                        if let bio = artist.bio, !bio.isEmpty { existing.bio = bio }
                    } else {
                        if existing.imageUrl == nil { existing.imageUrl = artist.imageUrl }
                        if existing.bio == nil { existing.bio = artist.bio }
                    }
                    map[key] = existing
                } else {
                    map[key] = ParsedArtist(
                        id: isSingle ? artist.id : "artist-\(key)",
                        name: name,
                        imageUrl: isSingle ? artist.imageUrl : nil,
                        bio: isSingle ? artist.bio : nil,
                        songs: [],
                        totalPlays: 0
                    )
                }
            }
        }

        return Array(map.values).sorted { $0.totalPlays > $1.totalPlays }
    }

    func groupedAlbums() -> [GroupedAlbum] {
        var map: [String: GroupedAlbum] = [:]
        for song in songs {
            let albumTitle = song.album?.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let title = albumTitle, !title.isEmpty else { continue }
            let key = song.album?.id ?? title.lowercased()
            if var existing = map[key] {
                existing.songs.append(song)
                if existing.coverUrl == nil {
                    existing.coverUrl = song.coverUrl ?? song.album?.coverUrl
                }
                map[key] = existing
            } else {
                map[key] = GroupedAlbum(
                    id: key,
                    title: title,
                    artistName: song.artistDisplayName,
                    coverUrl: song.coverUrl ?? song.album?.coverUrl,
                    songs: [song]
                )
            }
        }
        return Array(map.values).sorted { $0.songs.count > $1.songs.count }
    }

    func smartMixes() -> [SmartMix] {
        guard !songs.isEmpty else { return [] }
        var mixes: [SmartMix] = []

        // 1. Daily Mix (recently played + favourites + popular)
        var dailySeen = Set<String>()
        var dailySongs: [Song] = []
        for song in (recentlyPlayed + songs.filter { favouriteIds.contains($0.id) } + songs.sorted { $0.playCount > $1.playCount }) {
            if !dailySeen.contains(song.id) {
                dailySeen.insert(song.id)
                dailySongs.append(song)
                if dailySongs.count >= 20 { break }
            }
        }
        if !dailySongs.isEmpty {
            mixes.append(SmartMix(
                id: "velar-daily-mix",
                title: "Daily Rotation",
                subtitle: "Curated from your recent listening",
                accentHex: "#3B82F6",
                songs: dailySongs
            ))
        }

        // 2. Loved Essentials
        let loved = songs.filter { favouriteIds.contains($0.id) }
        if !loved.isEmpty {
            mixes.append(SmartMix(
                id: "velar-loved-mix",
                title: "Loved Essentials",
                subtitle: "\(loved.count) tracks you keep close",
                accentHex: "#EC4899",
                songs: loved
            ))
        }

        // 3. Hi-Res Studio Showcase
        let hires = songs.filter {
            let u = $0.audioUrl.lowercased()
            return u.contains(".flac") || u.contains(".wav") || u.contains(".alac")
        }
        let showcase = hires.isEmpty ? Array(songs.prefix(15)) : Array(hires.prefix(20))
        if !showcase.isEmpty {
            mixes.append(SmartMix(
                id: "velar-hires-mix",
                title: "24-Bit Studio Session",
                subtitle: "Pure lossless master playback",
                accentHex: "#E8E8EA",
                songs: showcase
            ))
        }

        // 4. Rediscover (deterministic order so UI artwork doesn't flicker on re-renders)
        let recentIds = Set(recentlyPlayed.map(\.id))
        let unplayed = songs.filter { !recentIds.contains($0.id) }
        let rediscoverPool = (unplayed.isEmpty ? songs : unplayed).sorted { $0.playCount < $1.playCount }
        if !rediscoverPool.isEmpty {
            mixes.append(SmartMix(
                id: "velar-rediscover-mix",
                title: "Deep Cuts",
                subtitle: "Explore more from the Velar archive",
                accentHex: "#10B981",
                songs: Array(rediscoverPool.prefix(18))
            ))
        }

        // 5. Most Played / On Repeat
        let topPlayed = songs.sorted { $0.playCount > $1.playCount }
        if !topPlayed.isEmpty {
            mixes.append(SmartMix(
                id: "velar-on-repeat",
                title: "Heavy Rotation",
                subtitle: "Your most replayed tracks",
                accentHex: "#F59E0B",
                songs: Array(topPlayed.prefix(18))
            ))
        }

        // 6. Top Artist Mixes (up to 2 artists with >= 3 tracks)
        let multiTrackArtists = parsedArtists().filter { $0.songs.count >= 3 }.prefix(2)
        for artist in multiTrackArtists {
            mixes.append(SmartMix(
                id: "velar-artist-\(artist.id)",
                title: "\(artist.name) Mix",
                subtitle: "\(artist.songs.count) tracks featuring \(artist.name)",
                accentHex: "#8B5CF6",
                songs: artist.songs
            ))
        }

        return mixes
    }

    func splitArtistNames(_ raw: String?) -> [String] {
        guard let raw else { return [] }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        if preservedBandNames.contains(trimmed.lowercased()) {
            return [trimmed]
        }

        var normalized = trimmed
        let featRegex = try? NSRegularExpression(pattern: #"\s+(feat\.?|ft\.?|featuring|with)\s+"#, options: .caseInsensitive)
        if let featRegex {
            normalized = featRegex.stringByReplacingMatches(
                in: normalized,
                range: NSRange(location: 0, length: (normalized as NSString).length),
                withTemplate: ", "
            )
        }
        normalized = normalized.replacingOccurrences(of: " & ", with: ", ")
        normalized = normalized.replacingOccurrences(of: "/", with: ", ")

        var seen = Set<String>()
        var result: [String] = []
        for part in normalized.components(separatedBy: ",") {
            let clean = part.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = clean.lowercased()
            if !clean.isEmpty && !seen.contains(key) {
                seen.insert(key)
                result.append(clean)
            }
        }
        return result.isEmpty ? [trimmed] : result
    }

    func extractArtistsFromTitle(_ title: String) -> [String] {
        guard let regex = try? NSRegularExpression(
            pattern: #"(?:\(|\[)?\s*(?:feat\.?|ft\.?|featuring|with)\s+([^\]\)]+)(?:\)|\])?"#,
            options: .caseInsensitive
        ) else { return [] }

        let ns = title as NSString
        let matches = regex.matches(in: title, range: NSRange(location: 0, length: ns.length))
        var names: [String] = []
        for match in matches where match.numberOfRanges > 1 {
            let raw = ns.substring(with: match.range(at: 1))
            names.append(contentsOf: splitArtistNames(raw))
        }
        return names
    }

    // MARK: - Mutations

    func toggleFavourite(songId: String) async {
        guard let auth = authService,
              let userId = auth.userId,
              let token = await auth.validAccessToken() else {
            return
        }

        let wasFav = favouriteIds.contains(songId)
        if wasFav {
            favouriteIds.remove(songId)
            recentFavouriteIds.removeAll { $0 == songId }
        } else {
            favouriteIds.insert(songId)
            recentFavouriteIds.insert(songId, at: 0)
        }

        do {
            var activeToken = token
            var status = try await performFavouriteRequest(
                wasFav: wasFav,
                userId: userId,
                songId: songId,
                token: activeToken
            )

            // Retry once with a force-refreshed token if the JWT expired mid-session
            if status == 401, await auth.refreshSession(force: true), let refreshedToken = auth.accessToken {
                activeToken = refreshedToken
                status = try await performFavouriteRequest(
                    wasFav: wasFav,
                    userId: userId,
                    songId: songId,
                    token: activeToken
                )
            }

            guard (200...299).contains(status) else {
                throw URLError(.badServerResponse)
            }
            saveCachedCatalog()
        } catch {
            // Rollback optimistic update on failure
            if wasFav {
                favouriteIds.insert(songId)
                recentFavouriteIds.insert(songId, at: 0)
            } else {
                favouriteIds.remove(songId)
                recentFavouriteIds.removeAll { $0 == songId }
            }
            errorMessage = "Could not sync favourite. Please check your connection."
        }
    }

    private func performFavouriteRequest(
        wasFav: Bool,
        userId: String,
        songId: String,
        token: String
    ) async throws -> Int {
        if wasFav {
            guard let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/favourites?user_id=eq.\(userId)&song_id=eq.\(songId)") else {
                throw URLError(.badURL)
            }
            var req = URLRequest(url: url)
            req.httpMethod = "DELETE"
            req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (_, resp) = try await URLSession.shared.data(for: req)
            return (resp as? HTTPURLResponse)?.statusCode ?? 0
        } else {
            guard let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/favourites?on_conflict=user_id,song_id") else {
                throw URLError(.badURL)
            }
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
            req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "user_id": userId,
                "song_id": songId,
            ])
            let (_, resp) = try await URLSession.shared.data(for: req)
            return (resp as? HTTPURLResponse)?.statusCode ?? 0
        }
    }

    func createPlaylist(name: String) async -> Playlist? {
        guard let auth = authService,
              let userId = auth.userId,
              let token = await auth.validAccessToken() else { return nil }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/playlists") else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("return=representation", forHTTPHeaderField: "Prefer")
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "user_id": userId,
            "name": clean,
        ])

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let created = try JSONDecoder().decode([Playlist].self, from: data).first {
                playlists.insert(created, at: 0)
                saveCachedCatalog()
                return created
            }
        } catch {}
        return nil
    }

    func deletePlaylist(id: String) async {
        guard let auth = authService,
              let token = await auth.validAccessToken(),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/playlists?id=eq.\(id)") else { return }

        let backup = playlists
        playlists.removeAll { $0.id == id }
        playlistSongsMap.removeValue(forKey: id)

        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                playlists = backup
            } else {
                saveCachedCatalog()
            }
        } catch {
            playlists = backup
        }
    }

    func fetchSongsInPlaylist(playlistId: String) async -> [Song] {
        guard let auth = authService,
              let token = await auth.validAccessToken(),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/playlist_songs?playlist_id=eq.\(playlistId)&select=song_id,position&order=position.asc") else {
            return playlistSongsMap[playlistId] ?? []
        }

        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            let rows = try JSONDecoder().decode([PlaylistSongRow].self, from: data)
            let byId = Dictionary(uniqueKeysWithValues: songs.map { ($0.id, $0) })
            let resolved = rows.compactMap { byId[$0.songId] }
            playlistSongsMap[playlistId] = resolved
            return resolved
        } catch {
            return playlistSongsMap[playlistId] ?? []
        }
    }

    func addSongToPlaylist(playlistId: String, song: Song) async {
        guard let auth = authService,
              let token = await auth.validAccessToken(),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/playlist_songs") else { return }

        let nextPosition = playlistSongsMap[playlistId]?.count ?? 0
        if var list = playlistSongsMap[playlistId], !list.contains(where: { $0.id == song.id }) {
            list.append(song)
            playlistSongsMap[playlistId] = list
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("resolution=ignore-duplicates", forHTTPHeaderField: "Prefer")
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "playlist_id": playlistId,
            "song_id": song.id,
            "position": nextPosition,
        ])
        _ = try? await URLSession.shared.data(for: req)
    }

    func removeSongFromPlaylist(playlistId: String, songId: String) async {
        guard let auth = authService,
              let token = await auth.validAccessToken(),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/playlist_songs?playlist_id=eq.\(playlistId)&song_id=eq.\(songId)") else { return }

        playlistSongsMap[playlistId]?.removeAll { $0.id == songId }

        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        _ = try? await URLSession.shared.data(for: req)
    }

    func recordPlay(song: Song) async {
        // Optimistically update recentlyPlayed
        recentlyPlayed.removeAll { $0.id == song.id }
        recentlyPlayed.insert(song, at: 0)
        if recentlyPlayed.count > 30 {
            recentlyPlayed = Array(recentlyPlayed.prefix(30))
        }

        guard let auth = authService,
              let userId = auth.userId,
              let token = await auth.validAccessToken(),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/play_history") else { return }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "user_id": userId,
            "song_id": song.id,
        ])
        _ = try? await URLSession.shared.data(for: req)
        saveCachedCatalog()
    }

    // MARK: - Supabase REST Fetchers

    private func fetchSongs(token: String) async throws -> [Song] {
        let select = "id,title,artist_id,album_id,audio_url,cover_url,duration_seconds,play_count,created_at,artist:artists!artist_id(id,name,image_url),album:albums!album_id(id,title)"
        guard let encoded = select.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/songs?select=\(encoded)&order=created_at.desc") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode([Song].self, from: data)
    }

    private func fetchArtists(token: String) async throws -> [Artist] {
        guard let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/artists?select=id,name,image_url,bio&order=name.asc") else {
            return []
        }
        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: req)
        return (try? JSONDecoder().decode([Artist].self, from: data)) ?? []
    }

    private func fetchPlaylists(userId: String, token: String) async throws -> [Playlist] {
        guard let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/playlists?user_id=eq.\(userId)&select=*&order=created_at.desc") else {
            return []
        }
        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: req)
        return (try? JSONDecoder().decode([Playlist].self, from: data)) ?? []
    }

    private func fetchFavouriteIds(userId: String, token: String) async throws -> [String] {
        guard let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/favourites?user_id=eq.\(userId)&select=song_id,created_at&order=created_at.desc") else {
            return []
        }
        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if http.statusCode == 401, let auth = authService, await auth.refreshSession(force: true), let newToken = auth.accessToken {
                var retryReq = req
                retryReq.setValue("Bearer \(newToken)", forHTTPHeaderField: "Authorization")
                let (retryData, retryResp) = try await URLSession.shared.data(for: retryReq)
                guard let retryHttp = retryResp as? HTTPURLResponse, (200...299).contains(retryHttp.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                return try JSONDecoder().decode([SongIdRow].self, from: retryData).map(\.songId)
            }
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode([SongIdRow].self, from: data).map(\.songId)
    }

    private func fetchHistorySongIds(userId: String, token: String) async throws -> [String] {
        guard let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/play_history?user_id=eq.\(userId)&select=song_id,played_at&order=played_at.desc&limit=24") else {
            return []
        }
        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: req)
        let rows = (try? JSONDecoder().decode([SongIdRow].self, from: data)) ?? []
        return rows.map(\.songId)
    }

    // MARK: - Local Disk Cache

    private var cacheFileURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("VelarCatalogCache.json")
    }

    private func saveCachedCatalog() {
        guard let url = cacheFileURL else { return }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let payload = CachedCatalogPayload(
            songs: songs,
            artists: artists,
            playlists: playlists,
            favouriteIds: recentFavouriteIds,
            recentlyPlayed: recentlyPlayed
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func loadCachedCatalog() {
        guard let url = cacheFileURL,
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(CachedCatalogPayload.self, from: data) else {
            return
        }
        songs = payload.songs
        artists = payload.artists
        playlists = payload.playlists
        recentFavouriteIds = payload.favouriteIds
        favouriteIds = Set(payload.favouriteIds)
        recentlyPlayed = payload.recentlyPlayed
    }
}

private struct SongIdRow: Codable {
    let songId: String
    enum CodingKeys: String, CodingKey {
        case songId = "song_id"
    }
}

private struct PlaylistSongRow: Codable {
    let songId: String
    let position: Int
    enum CodingKeys: String, CodingKey {
        case songId = "song_id"
        case position
    }
}

private struct CachedCatalogPayload: Codable {
    let songs: [Song]
    let artists: [Artist]
    let playlists: [Playlist]
    let favouriteIds: [String]
    let recentlyPlayed: [Song]
}
