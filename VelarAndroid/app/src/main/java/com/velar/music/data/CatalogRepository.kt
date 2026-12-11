package com.velar.music.data

import android.content.Context
import com.velar.music.BuildConfig
import com.velar.music.model.Artist
import com.velar.music.model.GroupedAlbum
import com.velar.music.model.ParsedArtist
import com.velar.music.model.Playlist
import com.velar.music.model.SmartMix
import com.velar.music.model.Song
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.File
import java.net.URLEncoder

@Serializable
private data class SongIdRow(@SerialName("song_id") val songId: String)

@Serializable
private data class PlaylistSongRow(
    @SerialName("song_id") val songId: String,
    val position: Int = 0
)

@Serializable
private data class CachedCatalogPayload(
    val songs: List<Song>,
    val artists: List<Artist>,
    val playlists: List<Playlist>,
    val favouriteIds: List<String>,
    val recentlyPlayed: List<Song>
)

class CatalogRepository(
    context: Context,
    private val authRepository: AuthRepository
) {
    private val client = OkHttpClient()
    private val json = Json { ignoreUnknownKeys = true }
    private val jsonMediaType = "application/json; charset=utf-8".toMediaType()
    private val cacheFile = File(context.filesDir, "velar_catalog_cache.json")

    private val preservedBandNames = setOf(
        "simon & garfunkel", "earth, wind & fire", "above & beyond",
        "crosby, stills, nash & young", "hall & oates", "brooks & dunn", "dan + shay"
    )

    private val _songs = MutableStateFlow<List<Song>>(emptyList())
    val songs: StateFlow<List<Song>> = _songs.asStateFlow()

    private val _artists = MutableStateFlow<List<Artist>>(emptyList())
    val artists: StateFlow<List<Artist>> = _artists.asStateFlow()

    private val _playlists = MutableStateFlow<List<Playlist>>(emptyList())
    val playlists: StateFlow<List<Playlist>> = _playlists.asStateFlow()

    private val _favouriteIds = MutableStateFlow<Set<String>>(emptySet())
    val favouriteIds: StateFlow<Set<String>> = _favouriteIds.asStateFlow()

    private val _recentFavouriteIds = MutableStateFlow<List<String>>(emptyList())
    val recentFavouriteIds: StateFlow<List<String>> = _recentFavouriteIds.asStateFlow()

    private val _recentlyPlayed = MutableStateFlow<List<Song>>(emptyList())
    val recentlyPlayed: StateFlow<List<Song>> = _recentlyPlayed.asStateFlow()

    private val _playlistSongsMap = MutableStateFlow<Map<String, List<Song>>>(emptyMap())
    val playlistSongsMap: StateFlow<Map<String, List<Song>>> = _playlistSongsMap.asStateFlow()

    private val _isLoading = MutableStateFlow(false)
    val isLoading: StateFlow<Boolean> = _isLoading.asStateFlow()

    init {
        loadCachedCatalog()
    }

    suspend fun refresh(force: Boolean = false) = withContext(Dispatchers.IO) {
        if (!authRepository.isConfigured) return@withContext
        val userId = authRepository.session.value?.userId ?: return@withContext
        val token = authRepository.validAccessToken() ?: return@withContext

        if (_songs.value.isEmpty() || force) {
            _isLoading.value = true
        }

        try {
            coroutineScope {
                val songsDef = async { fetchSongs(token) }
                val artistsDef = async { fetchArtists(token) }
                val playlistsDef = async { fetchPlaylists(userId, token) }
                val favsDef = async { fetchFavouriteIds(userId, token) }
                val historyDef = async { fetchHistorySongIds(userId, token) }

                val loadedSongs = songsDef.await().distinctBy { it.id }
                val loadedArtists = artistsDef.await()
                val loadedPlaylists = playlistsDef.await()
                val loadedFavIds = favsDef.await()
                val loadedHistoryIds = historyDef.await()

                val byId = loadedSongs.associateBy { it.id }
                val played = loadedHistoryIds.distinct().mapNotNull { byId[it] }

                _songs.value = loadedSongs
                _artists.value = loadedArtists
                _playlists.value = loadedPlaylists
                _recentFavouriteIds.value = loadedFavIds
                _favouriteIds.value = loadedFavIds.toSet()
                _recentlyPlayed.value = played

                saveCachedCatalog()
            }
        } catch (_: Exception) {
            // Keep cached catalog when offline
        } finally {
            _isLoading.value = false
        }
    }

    fun clearOnSignOut() {
        _songs.value = emptyList()
        _artists.value = emptyList()
        _playlists.value = emptyList()
        _favouriteIds.value = emptySet()
        _recentFavouriteIds.value = emptyList()
        _recentlyPlayed.value = emptyList()
        _playlistSongsMap.value = emptyMap()
        if (cacheFile.exists()) cacheFile.delete()
    }

    fun parsedArtists(): List<ParsedArtist> {
        val map = linkedMapOf<String, ParsedArtist>()
        val dbArtists = _artists.value

        for (song in _songs.value) {
            val raw = song.artist?.name ?: "Unknown Artist"
            val credited = (splitArtistNames(raw) + extractArtistsFromTitle(song.title))
                .distinctBy { it.lowercase().trim() }

            for (name in credited) {
                val key = name.lowercase().trim()
                if (key.isEmpty()) continue
                val existing = map[key]
                if (existing == null) {
                    val dbMatch = dbArtists.firstOrNull { it.name.lowercase().trim() == key }
                    map[key] = ParsedArtist(
                        id = dbMatch?.id ?: "artist-$key",
                        name = dbMatch?.name ?: name,
                        imageUrl = dbMatch?.imageUrl,
                        bio = dbMatch?.bio,
                        songs = listOf(song),
                        totalPlays = song.playCount
                    )
                } else if (existing.songs.none { it.id == song.id }) {
                    map[key] = existing.copy(
                        songs = existing.songs + song,
                        totalPlays = existing.totalPlays + song.playCount
                    )
                }
            }
        }

        for (artist in dbArtists) {
            val names = splitArtistNames(artist.name)
            val isSingle = names.size == 1
            for (name in names) {
                val key = name.lowercase().trim()
                if (key.isEmpty()) continue
                val existing = map[key]
                if (existing != null) {
                    map[key] = existing.copy(
                        imageUrl = if (isSingle && !artist.imageUrl.isNullOrBlank()) artist.imageUrl else (existing.imageUrl ?: artist.imageUrl),
                        bio = if (isSingle && !artist.bio.isNullOrBlank()) artist.bio else (existing.bio ?: artist.bio)
                    )
                } else {
                    map[key] = ParsedArtist(
                        id = if (isSingle) artist.id else "artist-$key",
                        name = name,
                        imageUrl = if (isSingle) artist.imageUrl else null,
                        bio = if (isSingle) artist.bio else null,
                        songs = emptyList(),
                        totalPlays = 0
                    )
                }
            }
        }

        return map.values.sortedByDescending { it.totalPlays }
    }

    fun groupedAlbums(): List<GroupedAlbum> {
        val map = linkedMapOf<String, GroupedAlbum>()
        for (song in _songs.value) {
            val title = song.album?.title?.trim().takeIf { !it.isNullOrEmpty() } ?: continue
            val key = song.album?.id ?: title.lowercase()
            val existing = map[key]
            if (existing != null) {
                map[key] = existing.copy(
                    songs = existing.songs + song,
                    coverUrl = existing.coverUrl ?: song.coverUrl ?: song.album?.coverUrl
                )
            } else {
                map[key] = GroupedAlbum(
                    id = key,
                    title = title,
                    artistName = song.artistDisplayName,
                    coverUrl = song.coverUrl ?: song.album?.coverUrl,
                    songs = listOf(song)
                )
            }
        }
        return map.values.sortedByDescending { it.songs.size }
    }

    fun smartMixes(): List<SmartMix> {
        val allSongs = _songs.value
        if (allSongs.isEmpty()) return emptyList()
        val favs = _favouriteIds.value
        val recent = _recentlyPlayed.value
        val mixes = mutableListOf<SmartMix>()

        val daily = (recent + allSongs.filter { favs.contains(it.id) } + allSongs.sortedByDescending { it.playCount })
            .distinctBy { it.id }
            .take(20)
        if (daily.isNotEmpty()) {
            mixes += SmartMix("velar-daily-mix", "Daily Rotation", "Curated from your recent listening", "#3B82F6", daily)
        }

        val loved = allSongs.filter { favs.contains(it.id) }
        if (loved.isNotEmpty()) {
            mixes += SmartMix("velar-loved-mix", "Loved Essentials", "${loved.size} tracks you keep close", "#F5405E", loved)
        }

        val hires = allSongs.filter {
            val u = it.audioUrl.lowercase()
            u.contains(".flac") || u.contains(".wav") || u.contains(".alac")
        }.ifEmpty { allSongs }.take(20)
        if (hires.isNotEmpty()) {
            mixes += SmartMix("velar-hires-mix", "24-Bit Studio Session", "Pure lossless master playback", "#E8E8EA", hires)
        }

        val recentIds = recent.map { it.id }.toSet()
        val deepCuts = allSongs.filter { !recentIds.contains(it.id) }.ifEmpty { allSongs }.sortedBy { it.playCount }.take(18)
        if (deepCuts.isNotEmpty()) {
            mixes += SmartMix("velar-rediscover-mix", "Deep Cuts", "Explore more from the Velar archive", "#10B981", deepCuts)
        }

        val heavy = allSongs.sortedByDescending { it.playCount }.take(18)
        if (heavy.isNotEmpty()) {
            mixes += SmartMix("velar-on-repeat", "Heavy Rotation", "Your most replayed tracks", "#F59E0B", heavy)
        }

        parsedArtists().filter { it.songs.size >= 3 }.take(2).forEach { artist ->
            mixes += SmartMix(
                id = "velar-artist-${artist.id}",
                title = "${artist.name} Mix",
                subtitle = "${artist.songs.size} tracks featuring ${artist.name}",
                accentHex = "#8B5CF6",
                songs = artist.songs
            )
        }

        return mixes
    }

    fun splitArtistNames(raw: String?): List<String> {
        val trimmed = raw?.trim().orEmpty()
        if (trimmed.isEmpty()) return emptyList()
        if (preservedBandNames.contains(trimmed.lowercase())) return listOf(trimmed)

        val normalized = trimmed
            .replace(Regex("""\s+(feat\.?|ft\.?|featuring|with)\s+""", RegexOption.IGNORE_CASE), ", ")
            .replace(" & ", ", ")
            .replace("/", ", ")

        return normalized.split(",")
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .distinctBy { it.lowercase() }
            .ifEmpty { listOf(trimmed) }
    }

    private fun extractArtistsFromTitle(title: String): List<String> {
        val regex = Regex("""(?:\(|\[)?\s*(?:feat\.?|ft\.?|featuring|with)\s+([^\]\)]+)(?:\)|\])?""", RegexOption.IGNORE_CASE)
        return regex.findAll(title).flatMap { match ->
            splitArtistNames(match.groupValues.getOrNull(1))
        }.toList()
    }

    suspend fun toggleFavourite(songId: String) = withContext(Dispatchers.IO) {
        val userId = authRepository.session.value?.userId ?: return@withContext
        val token = authRepository.validAccessToken() ?: return@withContext

        val wasFav = _favouriteIds.value.contains(songId)
        if (wasFav) {
            _favouriteIds.value = _favouriteIds.value - songId
            _recentFavouriteIds.value = _recentFavouriteIds.value.filterNot { it == songId }
        } else {
            _favouriteIds.value = _favouriteIds.value + songId
            _recentFavouriteIds.value = listOf(songId) + _recentFavouriteIds.value.filterNot { it == songId }
        }

        val ok = runCatching {
            val req = if (wasFav) {
                Request.Builder()
                    .url("${BuildConfig.SUPABASE_URL}/rest/v1/favourites?user_id=eq.$userId&song_id=eq.$songId")
                    .delete()
            } else {
                val body = """{"user_id":"$userId","song_id":"$songId"}""".toRequestBody(jsonMediaType)
                Request.Builder()
                    .url("${BuildConfig.SUPABASE_URL}/rest/v1/favourites")
                    .post(body)
            }
                .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
                .addHeader("Authorization", "Bearer $token")
                .build()
            client.newCall(req).execute().use { it.isSuccessful }
        }.getOrDefault(false)

        if (ok) {
            saveCachedCatalog()
        } else {
            if (wasFav) {
                _favouriteIds.value = _favouriteIds.value + songId
                _recentFavouriteIds.value = listOf(songId) + _recentFavouriteIds.value
            } else {
                _favouriteIds.value = _favouriteIds.value - songId
                _recentFavouriteIds.value = _recentFavouriteIds.value.filterNot { it == songId }
            }
        }
    }

    suspend fun createPlaylist(name: String): Playlist? = withContext(Dispatchers.IO) {
        val userId = authRepository.session.value?.userId ?: return@withContext null
        val token = authRepository.validAccessToken() ?: return@withContext null
        val clean = name.trim()
        if (clean.isEmpty()) return@withContext null

        val body = """{"user_id":"$userId","name":${json.encodeToString(clean)}}""".toRequestBody(jsonMediaType)
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/playlists")
            .post(body)
            .addHeader("Prefer", "return=representation")
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()

        return@withContext runCatching {
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@use null
                val created = json.decodeFromString<List<Playlist>>(resp.body?.string() ?: "[]").firstOrNull()
                if (created != null) {
                    _playlists.value = listOf(created) + _playlists.value
                    saveCachedCatalog()
                }
                created
            }
        }.getOrNull()
    }

    suspend fun deletePlaylist(id: String) = withContext(Dispatchers.IO) {
        val token = authRepository.validAccessToken() ?: return@withContext
        val backup = _playlists.value
        _playlists.value = backup.filterNot { it.id == id }
        _playlistSongsMap.value = _playlistSongsMap.value - id

        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/playlists?id=eq.$id")
            .delete()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()

        val ok = runCatching { client.newCall(req).execute().use { it.isSuccessful } }.getOrDefault(false)
        if (ok) saveCachedCatalog() else _playlists.value = backup
    }

    suspend fun fetchSongsInPlaylist(playlistId: String): List<Song> = withContext(Dispatchers.IO) {
        val token = authRepository.validAccessToken() ?: return@withContext _playlistSongsMap.value[playlistId].orEmpty()
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/playlist_songs?playlist_id=eq.$playlistId&select=song_id,position&order=position.asc")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()

        return@withContext runCatching {
            client.newCall(req).execute().use { resp ->
                val rows = json.decodeFromString<List<PlaylistSongRow>>(resp.body?.string() ?: "[]")
                val byId = _songs.value.associateBy { it.id }
                val resolved = rows.mapNotNull { byId[it.songId] }
                _playlistSongsMap.value = _playlistSongsMap.value + (playlistId to resolved)
                resolved
            }
        }.getOrDefault(_playlistSongsMap.value[playlistId].orEmpty())
    }

    suspend fun addSongToPlaylist(playlistId: String, song: Song) = withContext(Dispatchers.IO) {
        val token = authRepository.validAccessToken() ?: return@withContext
        val existing = _playlistSongsMap.value[playlistId].orEmpty()
        if (existing.none { it.id == song.id }) {
            _playlistSongsMap.value = _playlistSongsMap.value + (playlistId to (existing + song))
        }
        val body = """{"playlist_id":"$playlistId","song_id":"${song.id}","position":${existing.size}}"""
            .toRequestBody(jsonMediaType)
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/playlist_songs")
            .post(body)
            .addHeader("Prefer", "resolution=ignore-duplicates")
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        runCatching { client.newCall(req).execute().close() }
    }

    suspend fun recordPlay(song: Song) = withContext(Dispatchers.IO) {
        _recentlyPlayed.value = (listOf(song) + _recentlyPlayed.value.filterNot { it.id == song.id }).take(30)
        val userId = authRepository.session.value?.userId ?: return@withContext
        val token = authRepository.validAccessToken() ?: return@withContext
        val body = """{"user_id":"$userId","song_id":"${song.id}"}""".toRequestBody(jsonMediaType)
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/play_history")
            .post(body)
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        runCatching { client.newCall(req).execute().close() }
        saveCachedCatalog()
    }

    private fun fetchSongs(token: String): List<Song> {
        val select = URLEncoder.encode(
            "id,title,artist_id,album_id,audio_url,cover_url,duration_seconds,play_count,created_at,artist:artists!artist_id(id,name,image_url),album:albums!album_id(id,title)",
            "UTF-8"
        )
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/songs?select=$select&order=created_at.desc")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        client.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) error("Failed to fetch songs")
            return json.decodeFromString(resp.body?.string() ?: "[]")
        }
    }

    private fun fetchArtists(token: String): List<Artist> {
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/artists?select=id,name,image_url,bio&order=name.asc")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        return runCatching {
            client.newCall(req).execute().use { json.decodeFromString<List<Artist>>(it.body?.string() ?: "[]") }
        }.getOrDefault(emptyList())
    }

    private fun fetchPlaylists(userId: String, token: String): List<Playlist> {
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/playlists?user_id=eq.$userId&select=*&order=created_at.desc")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        return runCatching {
            client.newCall(req).execute().use { json.decodeFromString<List<Playlist>>(it.body?.string() ?: "[]") }
        }.getOrDefault(emptyList())
    }

    private fun fetchFavouriteIds(userId: String, token: String): List<String> {
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/favourites?user_id=eq.$userId&select=song_id,created_at&order=created_at.desc")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        return runCatching {
            client.newCall(req).execute().use {
                json.decodeFromString<List<SongIdRow>>(it.body?.string() ?: "[]").map { row -> row.songId }
            }
        }.getOrDefault(emptyList())
    }

    private fun fetchHistorySongIds(userId: String, token: String): List<String> {
        val req = Request.Builder()
            .url("${BuildConfig.SUPABASE_URL}/rest/v1/play_history?user_id=eq.$userId&select=song_id,played_at&order=played_at.desc&limit=24")
            .get()
            .addHeader("apikey", BuildConfig.SUPABASE_ANON_KEY)
            .addHeader("Authorization", "Bearer $token")
            .build()
        return runCatching {
            client.newCall(req).execute().use {
                json.decodeFromString<List<SongIdRow>>(it.body?.string() ?: "[]").map { row -> row.songId }
            }
        }.getOrDefault(emptyList())
    }

    private fun saveCachedCatalog() {
        runCatching {
            val payload = CachedCatalogPayload(
                songs = _songs.value,
                artists = _artists.value,
                playlists = _playlists.value,
                favouriteIds = _recentFavouriteIds.value,
                recentlyPlayed = _recentlyPlayed.value
            )
            cacheFile.writeText(json.encodeToString(payload))
        }
    }

    private fun loadCachedCatalog() {
        runCatching {
            if (!cacheFile.exists()) return
            val payload = json.decodeFromString<CachedCatalogPayload>(cacheFile.readText())
            _songs.value = payload.songs
            _artists.value = payload.artists
            _playlists.value = payload.playlists
            _recentFavouriteIds.value = payload.favouriteIds
            _favouriteIds.value = payload.favouriteIds.toSet()
            _recentlyPlayed.value = payload.recentlyPlayed
        }
    }
}
