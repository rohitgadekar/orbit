package com.velar.music.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import java.util.Locale

object VelarColors {
    val Obsidian = Color(0xFF080808)
    val Surface = Color(0xFF121214)
    val Elevated = Color(0xFF1A1A1D)
    val SurfaceHover = Color(0xFF222226)
    val PlayerBar = Color(0xFF0C0C0E)
    val InputBackground = Color(0xFF161619)
    val Titanium = Color(0xFFE8E8EA)
    val LunarWhite = Color(0xFFFFFFFF)
    val LovedRed = Color(0xFFF5405E)
    val AccentBlue = Color(0xFF60A5FA)
    val Muted = Color(0xFFA1A1AA)
    val SubtleBorder = Color.White.copy(alpha = 0.08f)
}

private val VelarDarkColorScheme = darkColorScheme(
    primary = VelarColors.Titanium,
    onPrimary = VelarColors.Obsidian,
    secondary = VelarColors.AccentBlue,
    background = VelarColors.Obsidian,
    onBackground = VelarColors.LunarWhite,
    surface = VelarColors.Surface,
    onSurface = VelarColors.LunarWhite,
    surfaceVariant = VelarColors.Elevated,
    onSurfaceVariant = VelarColors.Muted,
    error = VelarColors.LovedRed
)

@Composable
fun VelarTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = VelarDarkColorScheme,
        content = content
    )
}

fun parseHexColor(hex: String, fallback: Color = VelarColors.Titanium): Color {
    return try {
        val cleaned = hex.removePrefix("#")
        val parsed = cleaned.toLong(16)
        when (cleaned.length) {
            6 -> Color((0xFF000000L or parsed).toInt())
            8 -> Color(parsed.toInt())
            else -> fallback
        }
    } catch (_: Exception) {
        fallback
    }
}

fun formatPlaybackTime(seconds: Double): String {
    if (!seconds.isFinite() || seconds < 0.0) return "0:00"
    val total = seconds.toInt()
    val mins = total / 60
    val secs = total % 60
    return String.format(Locale.US, "%d:%02d", mins, secs)
}
