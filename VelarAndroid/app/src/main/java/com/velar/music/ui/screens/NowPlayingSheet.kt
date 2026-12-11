package com.velar.music.ui.screens

import android.content.Context
import android.media.AudioManager
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.rounded.ArrowDownward
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Lyrics
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlaylistAdd
import androidx.compose.material.icons.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.RepeatOne
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material.icons.rounded.VolumeDown
import androidx.compose.material.icons.rounded.VolumeUp
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.data.CatalogRepository
import com.velar.music.data.LyricsRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.model.LyricLine
import com.velar.music.model.LyricsState
import com.velar.music.model.RepeatMode
import com.velar.music.model.Song
import com.velar.music.player.PlayerController
import com.velar.music.ui.components.CoverArtwork
import com.velar.music.ui.theme.VelarColors
import com.velar.music.ui.theme.formatPlaybackTime
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

@Composable
fun NowPlayingSheet(
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    lyricsRepository: LyricsRepository,
    playerController: PlayerController,
    onCollapse: () -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    val currentSong by playerController.currentSong.collectAsState()
    val queue by playerController.queue.collectAsState()
    val currentIndex by playerController.currentIndex.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()
    val isBuffering by playerController.isBuffering.collectAsState()
    val currentTime by playerController.currentTime.collectAsState()
    val duration by playerController.duration.collectAsState()
    val isShuffled by playerController.isShuffled.collectAsState()
    val repeatMode by playerController.repeatMode.collectAsState()
    val palette by playerController.paletteColors.collectAsState()
    val artworkBitmap by playerController.artworkBitmap.collectAsState()

    val favouriteIds by catalogRepository.favouriteIds.collectAsState()
    val downloadedSongs by offlineRepository.downloadedSongs.collectAsState()
    val downloadingIds by offlineRepository.downloadingIds.collectAsState()
    val lyricsState by lyricsRepository.state.collectAsState()

    val song = currentSong ?: return

    var showLyrics by remember { mutableStateOf(false) }
    var showQueueSheet by remember { mutableStateOf(false) }
    var overflowOpen by remember { mutableStateOf(false) }

    var isScrubbing by remember { mutableStateOf(false) }
    var scrubValue by remember { mutableFloatStateOf(0f) }

    val audioManager = remember {
        context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    }
    val maxVolume = remember { audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1) }
    var volumeFraction by remember {
        mutableFloatStateOf(audioManager.getStreamVolume(AudioManager.STREAM_MUSIC).toFloat() / maxVolume)
    }

    LaunchedEffect(Unit) {
        while (isActive) {
            val currentVol = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC).toFloat() / maxVolume
            if (kotlin.math.abs(currentVol - volumeFraction) > 0.01f) {
                volumeFraction = currentVol
            }
            delay(400L)
        }
    }

    LaunchedEffect(song.id, showLyrics) {
        if (showLyrics) {
            lyricsRepository.loadLyrics(song.title, song.artistDisplayName, song.durationSeconds)
        }
    }

    val safeDuration = maxOf(duration, song.durationSeconds ?: 0.0, 1.0)
    val displayedTime = if (isScrubbing) scrubValue.toDouble() else currentTime
    val remaining = (safeDuration - displayedTime).coerceAtLeast(0.0)

    val isFavourite = favouriteIds.contains(song.id)
    val isDownloaded = downloadedSongs.containsKey(song.id)
    val isDownloading = downloadingIds.contains(song.id)

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
    ) {
        // Edge-to-edge blurred ambient artwork + Palette glow
        if (artworkBitmap != null) {
            Image(
                bitmap = artworkBitmap!!.asImageBitmap(),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier
                    .fillMaxSize()
                    .blur(80.dp)
                    .alpha(0.45f)
            )
        }

        Canvas(modifier = Modifier.fillMaxSize()) {
            drawRect(
                Brush.verticalGradient(
                    listOf(
                        palette.primary.copy(alpha = 0.36f),
                        palette.secondary.copy(alpha = 0.24f),
                        Color.Black.copy(alpha = 0.86f)
                    )
                )
            )
            drawCircle(
                color = palette.primary.copy(alpha = 0.25f),
                radius = size.width * 0.72f,
                center = Offset(size.width * 0.22f, size.height * 0.26f)
            )
            drawCircle(
                color = palette.secondary.copy(alpha = 0.22f),
                radius = size.width * 0.65f,
                center = Offset(size.width * 0.82f, size.height * 0.72f)
            )
        }

        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp, vertical = 10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            // Top bar: Collapse, Audio Format Pill (no waveform icon), Overflow Menu
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(
                    onClick = onCollapse,
                    modifier = Modifier
                        .size(38.dp)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.10f))
                ) {
                    Icon(
                        imageVector = Icons.Rounded.KeyboardArrowDown,
                        contentDescription = "Collapse",
                        tint = VelarColors.LunarWhite,
                        modifier = Modifier.size(24.dp)
                    )
                }

                // Pure Audio Format badge matching iOS (no waveform icon)
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(Color.White.copy(alpha = 0.10f))
                        .border(0.75.dp, Color.White.copy(alpha = 0.14f), RoundedCornerShape(50))
                        .padding(horizontal = 12.dp, vertical = 5.dp)
                ) {
                    Text(
                        text = song.audioFormatBadge,
                        color = VelarColors.LunarWhite.copy(alpha = 0.9f),
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        letterSpacing = 1.1.sp
                    )
                }

                Box {
                    IconButton(
                        onClick = { overflowOpen = true },
                        modifier = Modifier
                            .size(38.dp)
                            .clip(CircleShape)
                            .background(Color.White.copy(alpha = 0.10f))
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.MoreHoriz,
                            contentDescription = "Options",
                            tint = VelarColors.LunarWhite,
                            modifier = Modifier.size(20.dp)
                        )
                    }

                    DropdownMenu(
                        expanded = overflowOpen,
                        onDismissRequest = { overflowOpen = false },
                        modifier = Modifier.background(VelarColors.Elevated)
                    ) {
                        DropdownMenuItem(
                            text = {
                                Text(
                                    if (showLyrics) "Show Artwork" else "Show Lyrics",
                                    color = VelarColors.LunarWhite
                                )
                            },
                            leadingIcon = { Icon(Icons.Rounded.Lyrics, null, tint = VelarColors.Titanium) },
                            onClick = {
                                overflowOpen = false
                                showLyrics = !showLyrics
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("Playing Queue", color = VelarColors.LunarWhite) },
                            leadingIcon = { Icon(Icons.Rounded.QueueMusic, null, tint = VelarColors.Titanium) },
                            onClick = {
                                overflowOpen = false
                                showQueueSheet = true
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("Add to Playlist", color = VelarColors.LunarWhite) },
                            leadingIcon = { Icon(Icons.Rounded.PlaylistAdd, null, tint = VelarColors.Titanium) },
                            onClick = {
                                overflowOpen = false
                                onAddToPlaylist(song)
                            }
                        )
                        DropdownMenuItem(
                            text = {
                                Text(
                                    if (isDownloaded) "Remove Offline" else "Download Offline",
                                    color = VelarColors.LunarWhite
                                )
                            },
                            leadingIcon = {
                                Icon(
                                    if (isDownloaded) Icons.Rounded.DeleteOutline else Icons.Rounded.ArrowDownward,
                                    null,
                                    tint = if (isDownloaded) VelarColors.LovedRed else VelarColors.AccentBlue
                                )
                            },
                            onClick = {
                                overflowOpen = false
                                scope.launch { offlineRepository.toggleDownload(song) }
                            }
                        )
                    }
                }
            }

            // Centerpiece: Balanced Artwork OR Apple-style Word-Sweep Lyrics
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
                    .padding(vertical = 14.dp),
                contentAlignment = Alignment.Center
            ) {
                AnimatedContent(
                    targetState = showLyrics,
                    transitionSpec = { fadeIn() togetherWith fadeOut() },
                    label = "ArtworkLyricsToggle"
                ) { lyricsMode ->
                    if (!lyricsMode) {
                        Box(
                            modifier = Modifier.fillMaxSize(),
                            contentAlignment = Alignment.Center
                        ) {
                            CoverArtwork(
                                url = song.resolvedCoverUrl,
                                contentDescription = song.title,
                                modifier = Modifier
                                    .fillMaxWidth(0.92f)
                                    .aspectRatio(1f),
                                cornerRadius = 22.dp,
                                iconSize = 64.dp
                            )
                        }
                    } else {
                        SyncedLyricsPanel(
                            lyricsState = lyricsState,
                            currentTime = displayedTime,
                            onSeekTo = { playerController.seekTo(it) }
                        )
                    }
                }
            }

            // Bottom Controls Section (Evenly spaced, no redundant bottom 3-button row)
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 8.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                // Title, Artist, Offline Icon & Red Like Heart
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(
                        modifier = Modifier.weight(1f),
                        verticalArrangement = Arrangement.spacedBy(3.dp)
                    ) {
                        Text(
                            text = song.title,
                            color = VelarColors.LunarWhite,
                            fontSize = 21.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = song.artistDisplayName,
                            color = VelarColors.Titanium.copy(alpha = 0.78f),
                            fontSize = 15.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }

                    IconButton(
                        onClick = { scope.launch { offlineRepository.toggleDownload(song) } }
                    ) {
                        if (isDownloading) {
                            CircularProgressIndicator(
                                color = VelarColors.AccentBlue,
                                strokeWidth = 2.dp,
                                modifier = Modifier.size(20.dp)
                            )
                        } else {
                            Icon(
                                imageVector = if (isDownloaded) Icons.Rounded.CheckCircle else Icons.Rounded.ArrowDownward,
                                contentDescription = "Offline Download",
                                tint = if (isDownloaded) VelarColors.AccentBlue else VelarColors.Titanium.copy(alpha = 0.75f),
                                modifier = Modifier.size(22.dp)
                            )
                        }
                    }

                    IconButton(
                        onClick = { scope.launch { catalogRepository.toggleFavourite(song.id) } }
                    ) {
                        Icon(
                            imageVector = if (isFavourite) Icons.Rounded.Favorite else Icons.Outlined.FavoriteBorder,
                            contentDescription = "Favourite",
                            tint = if (isFavourite) VelarColors.LovedRed else VelarColors.Titanium.copy(alpha = 0.75f),
                            modifier = Modifier.size(24.dp)
                        )
                    }
                }

                // Timeline Scrubber + Timestamps
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Slider(
                        value = displayedTime.toFloat().coerceIn(0f, safeDuration.toFloat()),
                        onValueChange = {
                            isScrubbing = true
                            scrubValue = it
                        },
                        onValueChangeFinished = {
                            isScrubbing = false
                            playerController.seekTo(scrubValue.toDouble())
                        },
                        valueRange = 0f..safeDuration.toFloat(),
                        colors = SliderDefaults.colors(
                            thumbColor = VelarColors.LunarWhite,
                            activeTrackColor = VelarColors.LunarWhite,
                            inactiveTrackColor = Color.White.copy(alpha = 0.22f)
                        ),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(28.dp)
                    )
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween
                    ) {
                        Text(
                            text = formatPlaybackTime(displayedTime),
                            color = VelarColors.Titanium.copy(alpha = 0.72f),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Medium
                        )
                        Text(
                            text = "-${formatPlaybackTime(remaining)}",
                            color = VelarColors.Titanium.copy(alpha = 0.72f),
                            fontSize = 11.sp,
                            fontWeight = FontWeight.Medium
                        )
                    }
                }

                // Transport Controls Row
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(onClick = { playerController.toggleShuffle() }) {
                        Icon(
                            imageVector = Icons.Rounded.Shuffle,
                            contentDescription = "Shuffle",
                            tint = if (isShuffled) VelarColors.AccentBlue else VelarColors.Titanium.copy(alpha = 0.7f),
                            modifier = Modifier.size(22.dp)
                        )
                    }

                    IconButton(
                        onClick = { playerController.previousTrack() },
                        modifier = Modifier.size(48.dp)
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.SkipPrevious,
                            contentDescription = "Previous",
                            tint = VelarColors.LunarWhite,
                            modifier = Modifier.size(34.dp)
                        )
                    }

                    Box(
                        modifier = Modifier
                            .size(68.dp)
                            .clip(CircleShape)
                            .background(VelarColors.LunarWhite)
                            .clickable { playerController.togglePlayPause() },
                        contentAlignment = Alignment.Center
                    ) {
                        if (isBuffering) {
                            CircularProgressIndicator(
                                color = VelarColors.Obsidian,
                                strokeWidth = 2.5.dp,
                                modifier = Modifier.size(26.dp)
                            )
                        } else {
                            Icon(
                                imageVector = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                contentDescription = if (isPlaying) "Pause" else "Play",
                                tint = VelarColors.Obsidian,
                                modifier = Modifier.size(34.dp)
                            )
                        }
                    }

                    IconButton(
                        onClick = { playerController.nextTrack() },
                        modifier = Modifier.size(48.dp)
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.SkipNext,
                            contentDescription = "Next",
                            tint = VelarColors.LunarWhite,
                            modifier = Modifier.size(34.dp)
                        )
                    }

                    IconButton(onClick = { playerController.cycleRepeat() }) {
                        Icon(
                            imageVector = if (repeatMode == RepeatMode.ONE) Icons.Rounded.RepeatOne else Icons.Rounded.Repeat,
                            contentDescription = "Repeat",
                            tint = if (repeatMode != RepeatMode.OFF) VelarColors.AccentBlue else VelarColors.Titanium.copy(alpha = 0.7f),
                            modifier = Modifier.size(22.dp)
                        )
                    }
                }

                // Hardware Volume Slider (icons cleanly centered horizontally & vertically on same baseline)
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.VolumeDown,
                        contentDescription = "Volume Low",
                        tint = VelarColors.Titanium.copy(alpha = 0.72f),
                        modifier = Modifier.size(18.dp)
                    )

                    Slider(
                        value = volumeFraction,
                        onValueChange = { frac ->
                            volumeFraction = frac.coerceIn(0f, 1f)
                            val target = (volumeFraction * maxVolume).toInt().coerceIn(0, maxVolume)
                            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
                        },
                        valueRange = 0f..1f,
                        colors = SliderDefaults.colors(
                            thumbColor = VelarColors.LunarWhite,
                            activeTrackColor = Color.White.copy(alpha = 0.85f),
                            inactiveTrackColor = Color.White.copy(alpha = 0.22f)
                        ),
                        modifier = Modifier
                            .weight(1f)
                            .height(26.dp)
                    )

                    Icon(
                        imageVector = Icons.Rounded.VolumeUp,
                        contentDescription = "Volume High",
                        tint = VelarColors.Titanium.copy(alpha = 0.72f),
                        modifier = Modifier.size(18.dp)
                    )
                }
            }
        }
    }

    if (showQueueSheet) {
        QueueBottomSheet(
            queue = queue,
            currentIndex = currentIndex,
            onDismiss = { showQueueSheet = false },
            onSelectIndex = { idx ->
                playerController.jumpToQueueIndex(idx)
            },
            onRemoveIndex = { idx ->
                playerController.removeFromQueue(idx)
            }
        )
    }
}

@Composable
private fun SyncedLyricsPanel(
    lyricsState: LyricsState,
    currentTime: Double,
    onSeekTo: (Double) -> Unit
) {
    when (lyricsState) {
        LyricsState.Idle, LyricsState.Loading -> {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = VelarColors.LunarWhite)
            }
        }
        LyricsState.NotFound -> {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(
                    text = "No lyrics found for this track.",
                    color = VelarColors.Titanium.copy(alpha = 0.7f),
                    fontSize = 15.sp,
                    textAlign = TextAlign.Center
                )
            }
        }
        is LyricsState.Plain -> {
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(vertical = 24.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                item {
                    Text(
                        text = lyricsState.text,
                        color = VelarColors.LunarWhite.copy(alpha = 0.88f),
                        fontSize = 19.sp,
                        fontWeight = FontWeight.SemiBold,
                        lineHeight = 28.sp
                    )
                }
            }
        }
        is LyricsState.Synced -> {
            val lines = lyricsState.lines
            val activeIdx = remember(currentTime, lines) {
                var match = -1
                for (i in lines.indices) {
                    if (lines[i].time <= currentTime + 0.08) match = i else break
                }
                match
            }
            val listState = rememberLazyListState()
            LaunchedEffect(activeIdx) {
                if (activeIdx >= 0) {
                    listState.animateScrollToItem((activeIdx - 1).coerceAtLeast(0))
                }
            }

            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(vertical = 48.dp),
                verticalArrangement = Arrangement.spacedBy(18.dp)
            ) {
                itemsIndexed(lines, key = { _, l -> l.id }) { idx, line ->
                    val isActive = idx == activeIdx
                    val isPast = idx < activeIdx
                    val progress = when {
                        isPast -> 1f
                        !isActive -> 0f
                        else -> ((currentTime - line.time) / line.duration.coerceAtLeast(0.4)).toFloat().coerceIn(0f, 1f)
                    }
                    AppleStyleLyricLine(
                        line = line,
                        isActive = isActive,
                        isPast = isPast,
                        sweepProgress = progress,
                        onClick = { onSeekTo(line.time) }
                    )
                }
            }
        }
    }
}

@Composable
private fun AppleStyleLyricLine(
    line: LyricLine,
    isActive: Boolean,
    isPast: Boolean,
    sweepProgress: Float,
    onClick: () -> Unit
) {
    val alpha = when {
        isActive -> 1f
        isPast -> 0.42f
        else -> 0.34f
    }

    // Left-to-right flowing Apple Music sweep gradient across the active lyric line
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(10.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 4.dp)
    ) {
        if (isActive) {
            Text(
                text = line.text,
                color = VelarColors.LunarWhite,
                fontSize = 23.sp,
                fontWeight = FontWeight.Bold,
                lineHeight = 30.sp,
                modifier = Modifier
                    .graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
                    .drawWithContent {
                        drawContent()
                        val cutoff = size.width * sweepProgress
                        drawRect(
                            brush = Brush.horizontalGradient(
                                colorStops = arrayOf(
                                    0f to Color.White,
                                    0.85f to Color.White,
                                    1f to Color.White.copy(alpha = 0.38f)
                                ),
                                startX = (cutoff - 28f).coerceAtLeast(0f),
                                endX = (cutoff + 28f).coerceAtLeast(1f)
                            ),
                            blendMode = BlendMode.DstIn
                        )
                    }
            )
        } else {
            Text(
                text = line.text,
                color = VelarColors.LunarWhite.copy(alpha = alpha),
                fontSize = 21.sp,
                fontWeight = FontWeight.SemiBold,
                lineHeight = 28.sp
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QueueBottomSheet(
    queue: List<Song>,
    currentIndex: Int,
    onDismiss: () -> Unit,
    onSelectIndex: (Int) -> Unit,
    onRemoveIndex: (Int) -> Unit
) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = VelarColors.Surface,
        contentColor = VelarColors.LunarWhite
    ) {
        // Tight/compact Queue UI matching iOS Queue update (no bloated padding/spacings)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp)
                .padding(bottom = 18.dp)
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 4.dp, vertical = 4.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "Playing Queue",
                    color = VelarColors.LunarWhite,
                    fontSize = 17.sp,
                    fontWeight = FontWeight.Bold
                )
                Text(
                    text = "${queue.size} tracks",
                    color = VelarColors.Muted,
                    fontSize = 12.sp
                )
            }

            Spacer(modifier = Modifier.height(6.dp))

            LazyColumn(
                verticalArrangement = Arrangement.spacedBy(2.dp),
                contentPadding = PaddingValues(bottom = 12.dp)
            ) {
                itemsIndexed(queue, key = { idx, item -> "${item.id}_$idx" }) { idx, item ->
                    val isCurrent = idx == currentIndex
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (isCurrent) Color.White.copy(alpha = 0.08f) else Color.Transparent)
                            .clickable { onSelectIndex(idx) }
                            .padding(horizontal = 8.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        CoverArtwork(
                            url = item.resolvedCoverUrl,
                            contentDescription = item.title,
                            modifier = Modifier.size(40.dp),
                            cornerRadius = 7.dp,
                            iconSize = 14.dp
                        )

                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = item.title,
                                color = if (isCurrent) VelarColors.AccentBlue else VelarColors.LunarWhite,
                                fontSize = 14.sp,
                                fontWeight = if (isCurrent) FontWeight.SemiBold else FontWeight.Medium,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Text(
                                text = item.artistDisplayName,
                                color = VelarColors.Muted,
                                fontSize = 11.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                        }

                        if (!isCurrent) {
                            IconButton(
                                onClick = { onRemoveIndex(idx) },
                                modifier = Modifier.size(28.dp)
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Close,
                                    contentDescription = "Remove from queue",
                                    tint = VelarColors.Muted,
                                    modifier = Modifier.size(16.dp)
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
