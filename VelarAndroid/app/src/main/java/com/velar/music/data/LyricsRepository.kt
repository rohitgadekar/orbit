package com.velar.music.data

import android.content.Context
import android.util.Base64
import com.velar.music.model.LyricLine
import com.velar.music.model.LyricsState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.net.URLEncoder
import java.util.concurrent.TimeUnit
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

@Serializable
private data class LRCLibEntry(
    val syncedLyrics: String? = null,
    val plainLyrics: String? = null
)

class LyricsRepository(context: Context) {
    private val client = OkHttpClient.Builder()
        .callTimeout(5, TimeUnit.SECONDS)
        .build()
    private val json = Json { ignoreUnknownKeys = true }
    private val cacheDir = File(context.cacheDir, "velar_lyrics").apply { mkdirs() }
    private val memoryCache = mutableMapOf<String, LyricsState>()
    private val scope = CoroutineScope(Dispatchers.Main)
    private var activeJob: Job? = null
    private var currentKey: String = ""

    private val _state = MutableStateFlow<LyricsState>(LyricsState.Idle)
    val state: StateFlow<LyricsState> = _state.asStateFlow()

    fun loadLyrics(title: String?, artist: String?, duration: Double?) {
        val rawTitle = title?.trim().orEmpty()
        if (rawTitle.isEmpty()) {
            currentKey = ""
            _state.value = LyricsState.Idle
            return
        }

        val cleanArtist = artist?.trim().orEmpty()
        val key = "$rawTitle::$cleanArtist"
        if (key == currentKey) return
        currentKey = key

        memoryCache[key]?.let {
            _state.value = it
            return
        }

        loadFromDisk(key)?.let { entry ->
            val resolved = resolveState(entry, duration)
            memoryCache[key] = resolved
            _state.value = resolved
            return
        }

        activeJob?.cancel()
        _state.value = LyricsState.Loading

        activeJob = scope.launch {
            val entry = withContext(Dispatchers.IO) { fetchFromLRCLib(rawTitle, cleanArtist, duration) }
            val resolved = if (entry != null) {
                saveToDisk(entry, key)
                resolveState(entry, duration)
            } else {
                LyricsState.NotFound
            }
            memoryCache[key] = resolved
            _state.value = resolved
        }
    }

    private fun resolveState(entry: LRCLibEntry, trackDuration: Double?): LyricsState {
        if (!entry.syncedLyrics.isNullOrBlank()) {
            val lines = parseLRC(entry.syncedLyrics, trackDuration)
            if (lines.isNotEmpty()) return LyricsState.Synced(lines)
        }
        val plain = entry.plainLyrics?.trim()
        if (!plain.isNullOrEmpty()) return LyricsState.Plain(plain)
        return LyricsState.NotFound
    }

    private fun cleanTitle(title: String): String {
        return title
            .replace(Regex("""\s*[\(\[](feat\.|ft\.|with|official|audio|video|lyrics|remastered|version|deluxe|bonus|edit|mix)[^\)\]]*[\)\]]""", RegexOption.IGNORE_CASE), "")
            .replace(Regex("""\.[a-zA-Z0-9]{2,4}$"""), "")
            .trim()
    }

    private fun fetchFromLRCLib(title: String, artist: String, duration: Double?): LRCLibEntry? {
        val cleaned = cleanTitle(title)
        var synced: String? = null
        var plain: String? = null

        val params = buildString {
            append("track_name=").append(URLEncoder.encode(cleaned, "UTF-8"))
            if (artist.isNotEmpty()) append("&artist_name=").append(URLEncoder.encode(artist, "UTF-8"))
            if (duration != null && duration > 0) append("&duration=").append(duration.roundToInt())
        }

        runCatching {
            val req = Request.Builder()
                .url("https://lrclib.net/api/get?$params")
                .addHeader("Lrclib-Client", "Velar-Android/1.0")
                .build()
            client.newCall(req).execute().use { resp ->
                if (resp.isSuccessful) {
                    val decoded = json.decodeFromString<LRCLibEntry>(resp.body?.string().orEmpty())
                    synced = decoded.syncedLyrics
                    plain = decoded.plainLyrics
                }
            }
        }

        if (synced.isNullOrBlank()) {
            val query = URLEncoder.encode("$cleaned $artist".trim(), "UTF-8")
            runCatching {
                val req = Request.Builder()
                    .url("https://lrclib.net/api/search?q=$query")
                    .addHeader("Lrclib-Client", "Velar-Android/1.0")
                    .build()
                client.newCall(req).execute().use { resp ->
                    if (resp.isSuccessful) {
                        val results = json.decodeFromString<List<LRCLibEntry>>(resp.body?.string() ?: "[]")
                        val bestSynced = results.firstOrNull { !it.syncedLyrics.isNullOrBlank() }
                        if (bestSynced != null) {
                            synced = bestSynced.syncedLyrics
                        } else if (plain.isNullOrBlank()) {
                            plain = results.firstOrNull { !it.plainLyrics.isNullOrBlank() }?.plainLyrics
                        }
                    }
                }
            }
        }

        return if (synced.isNullOrBlank() && plain.isNullOrBlank()) null else LRCLibEntry(synced, plain)
    }

    private fun parseLRC(lrc: String, trackDuration: Double?): List<LyricLine> {
        val timeRegex = Regex("""\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]""")
        val metaRegex = Regex("""^\[(ti|ar|al|by|offset|length|re|ve):""", RegexOption.IGNORE_CASE)
        val raw = mutableListOf<Pair<Double, String>>()

        for (line in lrc.lines()) {
            val trimmed = line.trim()
            if (trimmed.isEmpty() || metaRegex.containsMatchIn(trimmed)) continue
            val matches = timeRegex.findAll(trimmed).toList()
            if (matches.isEmpty()) continue
            val text = trimmed.replace(timeRegex, "").trim()
            if (text.isEmpty()) continue

            for (match in matches) {
                val mins = match.groupValues[1].toDoubleOrNull() ?: 0.0
                val secs = match.groupValues[2].toDoubleOrNull() ?: 0.0
                val frac = match.groupValues.getOrNull(3).orEmpty()
                val millis = when (frac.length) {
                    0 -> 0.0
                    1 -> (frac.toDoubleOrNull() ?: 0.0) * 100.0
                    2 -> (frac.toDoubleOrNull() ?: 0.0) * 10.0
                    else -> frac.take(3).toDoubleOrNull() ?: 0.0
                }
                raw += (mins * 60.0 + secs + millis / 1000.0) to text
            }
        }

        raw.sortBy { it.first }

        return raw.mapIndexed { idx, (time, text) ->
            val nextTime = raw.getOrNull(idx + 1)?.first
            val rawGap = when {
                nextTime != null -> max(0.4, nextTime - time)
                trackDuration != null && trackDuration > time -> max(0.8, trackDuration - time)
                else -> 5.0
            }
            val sweepDuration = if (nextTime != null && rawGap <= 9.0) {
                rawGap * 0.94
            } else {
                min(rawGap * 0.85, max(3.0, text.length * 0.095))
            }
            LyricLine(idx, time, sweepDuration, text)
        }
    }

    private fun diskFile(key: String): File {
        val encoded = Base64.encodeToString(key.toByteArray(), Base64.URL_SAFE or Base64.NO_WRAP).take(80)
        return File(cacheDir, "$encoded.json")
    }

    private fun saveToDisk(entry: LRCLibEntry, key: String) {
        runCatching { diskFile(key).writeText(json.encodeToString(entry)) }
    }

    private fun loadFromDisk(key: String): LRCLibEntry? {
        return runCatching {
            val file = diskFile(key)
            if (!file.exists()) null else json.decodeFromString<LRCLibEntry>(file.readText())
        }.getOrNull()
    }
}
