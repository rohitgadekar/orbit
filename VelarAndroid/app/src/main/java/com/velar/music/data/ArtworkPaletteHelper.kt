package com.velar.music.data

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.ui.graphics.Color
import androidx.palette.graphics.Palette
import coil.imageLoader
import coil.request.ImageRequest
import coil.request.SuccessResult
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream

data class ArtworkPaletteColors(
    val primary: Color = Color(0xFF3B82F6),
    val secondary: Color = Color(0xFF8B5CF6),
    val tertiary: Color = Color(0xFFEC4899),
    val primaryHex: String = "#3B82F6"
)

object ArtworkPaletteHelper {
    suspend fun loadBitmap(context: Context, url: String, maxSize: Int = 600): Bitmap? = withContext(Dispatchers.IO) {
        val request = ImageRequest.Builder(context)
            .data(url)
            .size(maxSize)
            .allowHardware(false)
            .build()

        val result = runCatching { context.imageLoader.execute(request) }.getOrNull()
        val drawable = (result as? SuccessResult)?.drawable ?: return@withContext null
        val bitmap = (drawable as? android.graphics.drawable.BitmapDrawable)?.bitmap ?: return@withContext null
        bitmap.copy(Bitmap.Config.ARGB_8888, false)
    }

    fun extractPalette(bitmap: Bitmap): ArtworkPaletteColors {
        val palette = Palette.from(bitmap).generate()
        val primaryInt = palette.vibrantSwatch?.rgb
            ?: palette.lightVibrantSwatch?.rgb
            ?: palette.dominantSwatch?.rgb
            ?: 0xFF3B82F6.toInt()
        val secondaryInt = palette.mutedSwatch?.rgb
            ?: palette.darkVibrantSwatch?.rgb
            ?: 0xFF8B5CF6.toInt()
        val tertiaryInt = palette.darkMutedSwatch?.rgb ?: 0xFFEC4899.toInt()

        return ArtworkPaletteColors(
            primary = Color(primaryInt),
            secondary = Color(secondaryInt),
            tertiary = Color(tertiaryInt),
            primaryHex = String.format("#%06X", 0xFFFFFF and primaryInt)
        )
    }

    fun saveWidgetCover(context: Context, bitmap: Bitmap, key: String): String? {
        return runCatching {
            val dir = File(context.filesDir, "widget_covers").apply { mkdirs() }
            val existing = dir.listFiles()?.sortedBy { it.lastModified() }.orEmpty()
            if (existing.size > 6) {
                existing.dropLast(5).forEach { it.delete() }
            }

            val safeKey = key.replace(Regex("[^a-zA-Z0-9_-]"), "_")
            val file = File(dir, "$safeKey.jpg")
            val scaled = if (bitmap.width > 300 || bitmap.height > 300) {
                val ratio = 300f / maxOf(bitmap.width, bitmap.height)
                Bitmap.createScaledBitmap(
                    bitmap,
                    (bitmap.width * ratio).toInt().coerceAtLeast(1),
                    (bitmap.height * ratio).toInt().coerceAtLeast(1),
                    true
                )
            } else bitmap

            FileOutputStream(file).use { out ->
                scaled.compress(Bitmap.CompressFormat.JPEG, 85, out)
            }
            file.absolutePath
        }.getOrNull()
    }

    fun loadWidgetCover(path: String?): Bitmap? {
        if (path.isNullOrBlank()) return null
        val file = File(path)
        if (!file.exists()) return null
        return runCatching { BitmapFactory.decodeFile(file.absolutePath) }.getOrNull()
    }
}
