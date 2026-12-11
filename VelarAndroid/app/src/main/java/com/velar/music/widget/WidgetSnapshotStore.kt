package com.velar.music.widget

import android.content.Context
import com.velar.music.model.Song
import com.velar.music.model.WidgetPlaybackSnapshot
import com.velar.music.model.WidgetTrackItem
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

class WidgetSnapshotStore(private val context: Context) {

    private val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    private val snapshotFile: File
        get() = File(context.filesDir, "velar_widget_snapshot.json")

    fun writeSnapshot(
        currentSong: Song?,
        isPlaying: Boolean,
        progressSeconds: Double,
        durationSeconds: Double,
        accentHex: String,
        coverFilePath: String?,
        upNextSongs: List<Song>,
        suggestedSongs: List<Song>
    ) {
        val existing = readSnapshot()
        val displayTracks = if (currentSong != null) upNextSongs else suggestedSongs

        val snapshot = if (currentSong != null) {
            WidgetPlaybackSnapshot(
                songId = currentSong.id,
                title = currentSong.title,
                artist = currentSong.artistDisplayName,
                album = currentSong.albumDisplayTitle,
                isPlaying = isPlaying,
                progress = progressSeconds.coerceAtLeast(0.0),
                duration = maxOf(durationSeconds, currentSong.durationSeconds ?: 0.0),
                accentHex = accentHex,
                coverFilePath = coverFilePath,
                updatedAtMillis = System.currentTimeMillis(),
                upNext = displayTracks.take(4).map { track ->
                    WidgetTrackItem(
                        id = track.id,
                        title = track.title,
                        artist = track.artistDisplayName,
                        album = track.albumDisplayTitle,
                        formatBadge = track.shortFormatBadge
                    )
                }
            )
        } else if (existing != null && existing.songId != null) {
            // Preserve last played track when idle so widget never shows empty "Nothing Playing"
            existing.copy(
                isPlaying = false,
                updatedAtMillis = System.currentTimeMillis(),
                upNext = if (existing.upNext.isNotEmpty()) existing.upNext else displayTracks.take(4).map { track ->
                    WidgetTrackItem(
                        id = track.id,
                        title = track.title,
                        artist = track.artistDisplayName,
                        album = track.albumDisplayTitle,
                        formatBadge = track.shortFormatBadge
                    )
                }
            )
        } else {
            // Cold launch with no playback history yet -> surface curated suggested songs
            val lead = displayTracks.firstOrNull()
            WidgetPlaybackSnapshot(
                songId = lead?.id,
                title = lead?.title ?: "Velar Hi-Res",
                artist = lead?.artistDisplayName ?: "Ready when you are",
                album = lead?.albumDisplayTitle ?: "",
                isPlaying = false,
                progress = 0.0,
                duration = lead?.durationSeconds ?: 0.0,
                accentHex = "#60A5FA",
                coverFilePath = null,
                updatedAtMillis = System.currentTimeMillis(),
                upNext = displayTracks.drop(if (lead != null) 1 else 0).take(4).map { track ->
                    WidgetTrackItem(
                        id = track.id,
                        title = track.title,
                        artist = track.artistDisplayName,
                        album = track.albumDisplayTitle,
                        formatBadge = track.shortFormatBadge
                    )
                }
            )
        }

        runCatching {
            snapshotFile.writeText(json.encodeToString(snapshot))
        }
    }

    fun readSnapshot(): WidgetPlaybackSnapshot? {
        if (!snapshotFile.exists()) return null
        return runCatching {
            json.decodeFromString<WidgetPlaybackSnapshot>(snapshotFile.readText())
        }.getOrNull()
    }

    fun clear() {
        runCatching {
            if (snapshotFile.exists()) snapshotFile.delete()
        }
    }
}
