package com.velar.music.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class UserProfile(
    val id: String,
    @SerialName("display_name") val displayName: String? = null,
    @SerialName("avatar_url") val avatarUrl: String? = null,
    val role: String? = null
) {
    val isAdmin: Boolean get() = role?.equals("admin", ignoreCase = true) == true
}

@Serializable
data class Artist(
    val id: String,
    val name: String,
    @SerialName("image_url") val imageUrl: String? = null,
    val bio: String? = null
)

@Serializable
data class Album(
    val id: String,
    val title: String,
    @SerialName("artist_id") val artistId: String? = null,
    @SerialName("cover_url") val coverUrl: String? = null
)

@Serializable
data class Song(
    val id: String,
    val title: String,
    @SerialName("artist_id") val artistId: String,
    @SerialName("album_id") val albumId: String? = null,
    @SerialName("audio_url") val audioUrl: String,
    @SerialName("cover_url") val coverUrl: String? = null,
    @SerialName("duration_seconds") val durationSeconds: Double? = null,
    @SerialName("play_count") val playCount: Int = 0,
    @SerialName("created_at") val createdAt: String = "",
    val artist: Artist? = null,
    val album: Album? = null
) {
    val resolvedCoverUrl: String?
        get() = coverUrl?.takeIf { it.isNotBlank() }
            ?: album?.coverUrl?.takeIf { it.isNotBlank() }
            ?: artist?.imageUrl?.takeIf { it.isNotBlank() }

    val artistDisplayName: String
        get() = artist?.name ?: "Unknown Artist"

    val albumDisplayTitle: String
        get() = album?.title ?: "Velar Studio Catalog"

    val audioFormatBadge: String
        get() {
            val lower = audioUrl.lowercase()
            return when {
                lower.contains(".flac") || lower.contains("/flac") -> "FLAC 24-BIT"
                lower.contains(".wav") -> "WAV 24-BIT"
                lower.contains(".alac") -> "ALAC LOSSLESS"
                lower.contains(".m4a") || lower.contains(".aac") -> "AAC 256KBPS"
                else -> "MP3 320KBPS"
            }
        }

    val shortFormatBadge: String
        get() {
            val lower = audioUrl.lowercase()
            return when {
                lower.contains(".flac") || lower.contains("/flac") -> "FLAC"
                lower.contains(".wav") -> "WAV"
                lower.contains(".alac") -> "ALAC"
                lower.contains(".m4a") || lower.contains(".aac") -> "AAC"
                else -> "MP3"
            }
        }
}

@Serializable
data class Playlist(
    val id: String,
    @SerialName("user_id") val userId: String,
    val name: String,
    @SerialName("cover_url") val coverUrl: String? = null,
    @SerialName("created_at") val createdAt: String = ""
)

data class ParsedArtist(
    val id: String,
    val name: String,
    val imageUrl: String?,
    val bio: String?,
    val songs: List<Song>,
    val totalPlays: Int
) {
    val trackCount: Int get() = songs.size
}

data class GroupedAlbum(
    val id: String,
    val title: String,
    val artistName: String,
    val coverUrl: String?,
    val songs: List<Song>
)

data class SmartMix(
    val id: String,
    val title: String,
    val subtitle: String,
    val accentHex: String,
    val songs: List<Song>
)

enum class RepeatMode {
    OFF, ALL, ONE
}

data class LyricLine(
    val id: Int,
    val time: Double,
    val duration: Double,
    val text: String
)

sealed class LyricsState {
    data object Idle : LyricsState()
    data object Loading : LyricsState()
    data class Synced(val lines: List<LyricLine>) : LyricsState()
    data class Plain(val text: String) : LyricsState()
    data object NotFound : LyricsState()
}

@Serializable
data class WidgetTrackItem(
    val id: String,
    val title: String,
    val artist: String,
    val album: String,
    val formatBadge: String
)

@Serializable
data class WidgetPlaybackSnapshot(
    val songId: String? = null,
    val title: String = "Daily Rotation",
    val artist: String = "Curated Studio Mix",
    val album: String = "Velar",
    val isPlaying: Boolean = false,
    val progress: Double = 0.0,
    val duration: Double = 0.0,
    val accentHex: String = "#E8E8EA",
    val coverFilePath: String? = null,
    val updatedAtMillis: Long = System.currentTimeMillis(),
    val upNext: List<WidgetTrackItem> = emptyList()
) {
    val effectiveProgress: Double
        get() {
            if (!isPlaying) return progress
            val elapsed = ((System.currentTimeMillis() - updatedAtMillis).coerceAtLeast(0L)) / 1000.0
            return if (duration > 0) (progress + elapsed).coerceAtMost(duration) else progress + elapsed
        }
}
