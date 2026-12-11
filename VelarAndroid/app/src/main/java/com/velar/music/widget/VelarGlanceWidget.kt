package com.velar.music.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color as AndroidColor
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.graphics.ColorUtils
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.LinearProgressIndicator
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.ContentScale
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.velar.music.MainActivity
import com.velar.music.R
import com.velar.music.VelarApplication
import com.velar.music.data.ArtworkPaletteHelper
import com.velar.music.model.WidgetPlaybackSnapshot
import com.velar.music.ui.theme.formatPlaybackTime

private val SONG_ID_PARAM = ActionParameters.Key<String>("song_id")

class VelarGlanceWidget : GlanceAppWidget() {

    override val sizeMode = SizeMode.Responsive(
        setOf(
            DpSize(140.dp, 120.dp),
            DpSize(280.dp, 130.dp),
            DpSize(310.dp, 260.dp)
        )
    )

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val store = WidgetSnapshotStore(context)
        val snapshot = store.readSnapshot() ?: WidgetPlaybackSnapshot(
            songId = null,
            title = "Velar Hi-Res",
            artist = "Ready to listen",
            album = "",
            isPlaying = false,
            progress = 0.0,
            duration = 0.0,
            accentHex = "#60A5FA",
            coverFilePath = null,
            updatedAtMillis = System.currentTimeMillis(),
            upNext = emptyList()
        )
        val coverBitmap = ArtworkPaletteHelper.loadWidgetCover(snapshot.coverFilePath)

        provideContent {
            WidgetContent(
                snapshot = snapshot,
                coverBitmap = coverBitmap
            )
        }
    }
}

@Composable
private fun WidgetContent(
    snapshot: WidgetPlaybackSnapshot,
    coverBitmap: Bitmap?
) {
    val size = LocalSize.current
    val baseObsidian = AndroidColor.parseColor("#111115")
    val accentParsed = runCatching { AndroidColor.parseColor(snapshot.accentHex) }
        .getOrDefault(AndroidColor.parseColor("#60A5FA"))
    val blendedBg = Color(ColorUtils.blendARGB(baseObsidian, accentParsed, 0.24f))

    val isSmall = size.width < 220.dp
    val isLarge = size.height >= 210.dp && !isSmall

    Box(
        modifier = GlanceModifier
            .fillMaxSize()
            .cornerRadius(22.dp)
            .background(blendedBg)
            .clickable(actionStartActivity<MainActivity>())
            .padding(14.dp)
    ) {
        when {
            isSmall -> SmallWidgetLayout(snapshot = snapshot, coverBitmap = coverBitmap)
            isLarge -> LargeWidgetLayout(snapshot = snapshot, coverBitmap = coverBitmap)
            else -> MediumWidgetLayout(snapshot = snapshot, coverBitmap = coverBitmap)
        }
    }
}

@Composable
private fun SmallWidgetLayout(
    snapshot: WidgetPlaybackSnapshot,
    coverBitmap: Bitmap?
) {
    Column(
        modifier = GlanceModifier.fillMaxSize(),
        verticalAlignment = Alignment.Vertical.CenterVertically
    ) {
        Row(
            modifier = GlanceModifier.fillMaxWidth(),
            verticalAlignment = Alignment.Vertical.CenterVertically
        ) {
            WidgetCoverArt(coverBitmap = coverBitmap, sizeDp = 52)
            Spacer(modifier = GlanceModifier.defaultWeight())
            PlayPauseButton(isPlaying = snapshot.isPlaying, sizeDp = 38)
        }

        Spacer(modifier = GlanceModifier.height(10.dp))

        Text(
            text = snapshot.title,
            style = TextStyle(
                color = ColorProvider(Color.White),
                fontSize = 14.sp,
                fontWeight = FontWeight.Bold
            ),
            maxLines = 1
        )
        Text(
            text = snapshot.artist,
            style = TextStyle(
                color = ColorProvider(Color(0xFFB3B3BC)),
                fontSize = 12.sp
            ),
            maxLines = 1
        )
    }
}

@Composable
private fun MediumWidgetLayout(
    snapshot: WidgetPlaybackSnapshot,
    coverBitmap: Bitmap?
) {
    HeaderPlayerRow(snapshot = snapshot, coverBitmap = coverBitmap, coverSizeDp = 96)
}

@Composable
private fun LargeWidgetLayout(
    snapshot: WidgetPlaybackSnapshot,
    coverBitmap: Bitmap?
) {
    Column(modifier = GlanceModifier.fillMaxSize()) {
        HeaderPlayerRow(snapshot = snapshot, coverBitmap = coverBitmap, coverSizeDp = 96)

        Spacer(modifier = GlanceModifier.height(12.dp))
        Box(
            modifier = GlanceModifier
                .fillMaxWidth()
                .height(1.dp)
                .background(Color.White.copy(alpha = 0.10f))
        ) {}
        Spacer(modifier = GlanceModifier.height(10.dp))

        val sectionLabel = if (snapshot.isPlaying) "UP NEXT" else "SUGGESTED FOR YOU"
        Text(
            text = sectionLabel,
            style = TextStyle(
                color = ColorProvider(Color(0xFF8E8E98)),
                fontSize = 10.sp,
                fontWeight = FontWeight.Bold
            ),
            maxLines = 1
        )

        Spacer(modifier = GlanceModifier.height(8.dp))

        snapshot.upNext.take(4).forEach { track ->
            Row(
                modifier = GlanceModifier
                    .fillMaxWidth()
                    .cornerRadius(8.dp)
                    .clickable(
                        actionRunCallback<PlayTrackAction>(
                            actionParametersOf(SONG_ID_PARAM to track.id)
                        )
                    )
                    .padding(vertical = 4.dp),
                verticalAlignment = Alignment.Vertical.CenterVertically
            ) {
                Image(
                    provider = ImageProvider(R.drawable.ic_widget_row_play),
                    contentDescription = "Play ${track.title}",
                    modifier = GlanceModifier.size(22.dp)
                )
                Spacer(modifier = GlanceModifier.width(10.dp))
                Column(modifier = GlanceModifier.defaultWeight()) {
                    Text(
                        text = track.title,
                        style = TextStyle(
                            color = ColorProvider(Color.White),
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium
                        ),
                        maxLines = 1
                    )
                    Text(
                        text = track.artist,
                        style = TextStyle(
                            color = ColorProvider(Color(0xFFA1A1AA)),
                            fontSize = 11.sp
                        ),
                        maxLines = 1
                    )
                }
            }
        }
    }
}

@Composable
private fun HeaderPlayerRow(
    snapshot: WidgetPlaybackSnapshot,
    coverBitmap: Bitmap?,
    coverSizeDp: Int
) {
    val dur = snapshot.duration.coerceAtLeast(1.0)
    val pos = snapshot.effectiveProgress.coerceIn(0.0, dur)
    val progressFraction = (pos / dur).toFloat().coerceIn(0f, 1f)

    Row(
        modifier = GlanceModifier.fillMaxWidth(),
        verticalAlignment = Alignment.Vertical.CenterVertically
    ) {
        WidgetCoverArt(coverBitmap = coverBitmap, sizeDp = coverSizeDp)

        Spacer(modifier = GlanceModifier.width(14.dp))

        Column(
            modifier = GlanceModifier.defaultWeight(),
            verticalAlignment = Alignment.Vertical.CenterVertically
        ) {
            Text(
                text = snapshot.title,
                style = TextStyle(
                    color = ColorProvider(Color.White),
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold
                ),
                maxLines = 1
            )
            Text(
                text = snapshot.artist,
                style = TextStyle(
                    color = ColorProvider(Color(0xFFB3B3BC)),
                    fontSize = 12.sp
                ),
                maxLines = 1
            )

            Spacer(modifier = GlanceModifier.height(7.dp))

            LinearProgressIndicator(
                progress = progressFraction,
                modifier = GlanceModifier
                    .fillMaxWidth()
                    .height(3.dp)
                    .cornerRadius(2.dp),
                color = ColorProvider(Color.White),
                backgroundColor = ColorProvider(Color.White.copy(alpha = 0.22f))
            )

            Spacer(modifier = GlanceModifier.height(3.dp))

            Row(modifier = GlanceModifier.fillMaxWidth()) {
                Text(
                    text = formatPlaybackTime(pos),
                    style = TextStyle(color = ColorProvider(Color(0xFFA1A1AA)), fontSize = 10.sp)
                )
                Spacer(modifier = GlanceModifier.defaultWeight())
                Text(
                    text = formatPlaybackTime(snapshot.duration),
                    style = TextStyle(color = ColorProvider(Color(0xFFA1A1AA)), fontSize = 10.sp)
                )
            }

            Spacer(modifier = GlanceModifier.height(6.dp))

            Row(
                modifier = GlanceModifier.fillMaxWidth(),
                verticalAlignment = Alignment.Vertical.CenterVertically,
                horizontalAlignment = Alignment.Horizontal.CenterHorizontally
            ) {
                Box(
                    modifier = GlanceModifier
                        .size(32.dp)
                        .cornerRadius(16.dp)
                        .clickable(actionRunCallback<PreviousTrackAction>()),
                    contentAlignment = Alignment.Center
                ) {
                    Image(
                        provider = ImageProvider(R.drawable.ic_widget_prev),
                        contentDescription = "Previous",
                        modifier = GlanceModifier.size(20.dp)
                    )
                }

                Spacer(modifier = GlanceModifier.width(16.dp))

                PlayPauseButton(isPlaying = snapshot.isPlaying, sizeDp = 38)

                Spacer(modifier = GlanceModifier.width(16.dp))

                Box(
                    modifier = GlanceModifier
                        .size(32.dp)
                        .cornerRadius(16.dp)
                        .clickable(actionRunCallback<NextTrackAction>()),
                    contentAlignment = Alignment.Center
                ) {
                    Image(
                        provider = ImageProvider(R.drawable.ic_widget_next),
                        contentDescription = "Next",
                        modifier = GlanceModifier.size(20.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun WidgetCoverArt(coverBitmap: Bitmap?, sizeDp: Int) {
    Box(
        modifier = GlanceModifier
            .size(sizeDp.dp)
            .cornerRadius(14.dp)
            .background(Color(0xFF1E1E24)),
        contentAlignment = Alignment.Center
    ) {
        if (coverBitmap != null) {
            Image(
                provider = ImageProvider(coverBitmap),
                contentDescription = "Cover Artwork",
                contentScale = ContentScale.Crop,
                modifier = GlanceModifier
                    .fillMaxSize()
                    .cornerRadius(14.dp)
            )
        } else {
            Image(
                provider = ImageProvider(R.drawable.ic_widget_music_note),
                contentDescription = "Velar",
                modifier = GlanceModifier.size((sizeDp / 2).dp)
            )
        }
    }
}

@Composable
private fun PlayPauseButton(isPlaying: Boolean, sizeDp: Int) {
    Box(
        modifier = GlanceModifier
            .size(sizeDp.dp)
            .cornerRadius((sizeDp / 2).dp)
            .background(Color.White)
            .clickable(actionRunCallback<TogglePlayPauseAction>()),
        contentAlignment = Alignment.Center
    ) {
        Image(
            provider = ImageProvider(
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
            ),
            contentDescription = if (isPlaying) "Pause" else "Play",
            modifier = GlanceModifier.size((sizeDp / 2).dp)
        )
    }
}

class TogglePlayPauseAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val app = context.applicationContext as? VelarApplication ?: return
        app.container.playerController.togglePlayPause()
    }
}

class NextTrackAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val app = context.applicationContext as? VelarApplication ?: return
        app.container.playerController.nextTrack()
    }
}

class PreviousTrackAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val app = context.applicationContext as? VelarApplication ?: return
        app.container.playerController.previousTrack()
    }
}

class PlayTrackAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val app = context.applicationContext as? VelarApplication ?: return
        val songId = parameters[SONG_ID_PARAM]
        app.container.playerController.playFromWidget(songId)
    }
}
