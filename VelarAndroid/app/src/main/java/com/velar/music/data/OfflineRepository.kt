package com.velar.music.data

import android.content.Context
import android.net.Uri
import android.text.format.Formatter
import com.velar.music.model.Song
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File

class OfflineRepository(private val context: Context) {
    private val client = OkHttpClient()
    private val json = Json { ignoreUnknownKeys = true }
    private val tracksDir = File(context.filesDir, "offline_tracks").apply { mkdirs() }
    private val manifestFile = File(context.filesDir, "offline_manifest.json")

    private val _downloadedSongs = MutableStateFlow<Map<String, Song>>(emptyMap())
    val downloadedSongs: StateFlow<Map<String, Song>> = _downloadedSongs.asStateFlow()

    private val _downloadingIds = MutableStateFlow<Set<String>>(emptySet())
    val downloadingIds: StateFlow<Set<String>> = _downloadingIds.asStateFlow()

    private val _totalBytesUsed = MutableStateFlow(0L)
    val totalBytesUsed: StateFlow<Long> = _totalBytesUsed.asStateFlow()

    init {
        loadManifest()
        recalculateStorage()
    }

    fun isDownloaded(songId: String): Boolean {
        val song = _downloadedSongs.value[songId] ?: return false
        return trackFile(songId, song.audioUrl).exists()
    }

    fun isDownloading(songId: String): Boolean = _downloadingIds.value.contains(songId)

    fun localAudioUri(song: Song): Uri? {
        if (!isDownloaded(song.id)) return null
        return Uri.fromFile(trackFile(song.id, song.audioUrl))
    }

    val formattedStorageUsed: String
        get() = Formatter.formatShortFileSize(context, _totalBytesUsed.value)

    suspend fun toggleDownload(song: Song) {
        if (isDownloaded(song.id)) removeDownload(song.id) else download(song)
    }

    suspend fun download(song: Song) = withContext(Dispatchers.IO) {
        if (isDownloading(song.id)) return@withContext
        _downloadingIds.value = _downloadingIds.value + song.id

        try {
            val req = Request.Builder()
                .url(song.audioUrl)
                .addHeader("User-Agent", "Velar-Android/1.0")
                .build()

            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) return@use
                val bytes = resp.body?.byteStream() ?: return@use
                val dest = trackFile(song.id, song.audioUrl)
                val tmp = File(tracksDir, "${song.id}.tmp")
                tmp.outputStream().use { out -> bytes.copyTo(out) }
                if (dest.exists()) dest.delete()
                tmp.renameTo(dest)

                _downloadedSongs.value = _downloadedSongs.value + (song.id to song)
                saveManifest()
                recalculateStorage()
            }
        } catch (_: Exception) {
            // Download failure leaves clean state
        } finally {
            _downloadingIds.value = _downloadingIds.value - song.id
        }
    }

    fun removeDownload(songId: String) {
        val existing = _downloadedSongs.value[songId]
        trackFile(songId, existing?.audioUrl ?: "").delete()
        _downloadedSongs.value = _downloadedSongs.value - songId
        saveManifest()
        recalculateStorage()
    }

    fun clearAllDownloads() {
        tracksDir.listFiles()?.forEach { it.delete() }
        _downloadedSongs.value = emptyMap()
        saveManifest()
        recalculateStorage()
    }

    private fun extensionFor(url: String): String {
        val lower = url.lowercase()
        return when {
            lower.contains(".flac") -> "flac"
            lower.contains(".wav") -> "wav"
            lower.contains(".m4a") -> "m4a"
            lower.contains(".aac") -> "aac"
            else -> "mp3"
        }
    }

    private fun trackFile(songId: String, audioUrl: String): File {
        return File(tracksDir, "$songId.${extensionFor(audioUrl)}")
    }

    private fun recalculateStorage() {
        _totalBytesUsed.value = tracksDir.listFiles()?.sumOf { it.length() } ?: 0L
    }

    private fun saveManifest() {
        runCatching { manifestFile.writeText(json.encodeToString(_downloadedSongs.value)) }
    }

    private fun loadManifest() {
        runCatching {
            if (!manifestFile.exists()) return
            val decoded = json.decodeFromString<Map<String, Song>>(manifestFile.readText())
            _downloadedSongs.value = decoded.filter { (id, song) -> trackFile(id, song.audioUrl).exists() }
        }
    }
}
