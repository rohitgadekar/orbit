package com.velar.music.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import kotlinx.coroutines.launch
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.data.AuthRepository
import com.velar.music.data.CatalogRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.model.GroupedAlbum
import com.velar.music.model.ParsedArtist
import com.velar.music.model.SmartMix
import com.velar.music.model.Song
import com.velar.music.player.PlayerController
import com.velar.music.ui.components.CoverArtwork
import com.velar.music.ui.components.SongRow
import com.velar.music.ui.theme.VelarColors
import com.velar.music.ui.theme.parseHexColor
import java.util.Calendar

private enum class HomeFilter(val label: String) {
    ALL("All"),
    MIXES("Mixes"),
    RELEASES("Releases"),
    ON_REPEAT("On Repeat")
}

@Composable
fun HomeScreen(
    authRepository: AuthRepository,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onOpenAlbum: (GroupedAlbum) -> Unit,
    onOpenArtist: (ParsedArtist) -> Unit,
    onOpenMix: (SmartMix) -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    val profile by authRepository.profile.collectAsState()
    val songs by catalogRepository.songs.collectAsState()
    val favouriteIds by catalogRepository.favouriteIds.collectAsState()
    val recentlyPlayed by catalogRepository.recentlyPlayed.collectAsState()
    val downloadedSongs by offlineRepository.downloadedSongs.collectAsState()
    val downloadingIds by offlineRepository.downloadingIds.collectAsState()
    val currentSong by playerController.currentSong.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()
    val scope = rememberCoroutineScope()

    var selectedFilter by remember { mutableStateOf(HomeFilter.ALL) }

    val greeting = remember {
        when (Calendar.getInstance().get(Calendar.HOUR_OF_DAY)) {
            in 5..11 -> "GOOD MORNING"
            in 12..16 -> "GOOD AFTERNOON"
            else -> "GOOD EVENING"
        }
    }

    val mixes = remember(songs, recentlyPlayed, favouriteIds) { catalogRepository.smartMixes() }
    val albums = remember(songs) { catalogRepository.groupedAlbums() }
    val parsedArtists = remember(songs) { catalogRepository.parsedArtists() }

    val jumpBackInSongs = remember(recentlyPlayed, songs) {
        (recentlyPlayed.ifEmpty { songs }).distinctBy { it.id }.take(6)
    }
    val suggestedSongs = remember(songs, recentlyPlayed, favouriteIds) {
        // Stable deduplicated discovery pool (avoiding duplicate entries)
        val seen = HashSet<String>()
        val result = ArrayList<Song>()
        val topPlayed = songs.sortedByDescending { it.playCount }
        for (item in (songs.take(12) + topPlayed.take(8))) {
            if (seen.add(item.id)) result.add(item)
        }
        result.take(16)
    }
    val onRepeatSongs = remember(songs) {
        songs.sortedByDescending { it.playCount }.take(20)
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
            .statusBarsPadding(),
        contentPadding = PaddingValues(top = 12.dp, bottom = bottomInset + 20.dp),
        verticalArrangement = Arrangement.spacedBy(22.dp)
    ) {
        // Editorial two-line header matching HomeView
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.Bottom
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        text = greeting,
                        color = VelarColors.Muted,
                        fontSize = 11.sp,
                        fontWeight = FontWeight.SemiBold,
                        letterSpacing = 1.6.sp
                    )
                    Text(
                        text = profile?.displayName ?: "Velar",
                        color = VelarColors.LunarWhite,
                        fontSize = 28.sp,
                        fontWeight = FontWeight.Bold
                    )
                }

                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(Color.White.copy(alpha = 0.06f))
                        .border(0.75.dp, Color.White.copy(alpha = 0.1f), RoundedCornerShape(50))
                        .padding(horizontal = 10.dp, vertical = 5.dp)
                ) {
                    Text(
                        text = "24-BIT FLAC",
                        color = VelarColors.Titanium.copy(alpha = 0.85f),
                        fontSize = 10.sp,
                        fontWeight = FontWeight.SemiBold,
                        letterSpacing = 1.sp
                    )
                }
            }
        }

        // Filter chips
        item {
            LazyRow(
                contentPadding = PaddingValues(horizontal = 18.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                items(HomeFilter.entries) { filter ->
                    val active = selectedFilter == filter
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(if (active) VelarColors.LunarWhite else VelarColors.Surface)
                            .border(
                                0.75.dp,
                                if (active) VelarColors.LunarWhite else VelarColors.SubtleBorder,
                                RoundedCornerShape(50)
                            )
                            .clickable { selectedFilter = filter }
                            .padding(horizontal = 16.dp, vertical = 8.dp)
                    ) {
                        Text(
                            text = filter.label,
                            color = if (active) VelarColors.Obsidian else VelarColors.Titanium,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    }
                }
            }
        }

        // Jump Back In 2-column grid (All filter)
        if (selectedFilter == HomeFilter.ALL && jumpBackInSongs.isNotEmpty()) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    SectionHeader(title = "Jump Back In")
                    val rows = jumpBackInSongs.chunked(2)
                    Column(
                        modifier = Modifier.padding(horizontal = 18.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        rows.forEach { pair ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                pair.forEach { song ->
                                    JumpBackCard(
                                        song = song,
                                        isActive = currentSong?.id == song.id,
                                        onClick = { playerController.playSong(song, songs) },
                                        modifier = Modifier.weight(1f)
                                    )
                                }
                                if (pair.size == 1) {
                                    Spacer(modifier = Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }
            }
        }

        // Made For You Smart Mixes (All & Mixes)
        if ((selectedFilter == HomeFilter.ALL || selectedFilter == HomeFilter.MIXES) && mixes.isNotEmpty()) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    SectionHeader(title = "Made For You")
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 18.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        items(mixes, key = { it.id }) { mix ->
                            SmartMixCard(mix = mix, onClick = { onOpenMix(mix) })
                        }
                    }
                }
            }
        }

        // Latest Arrivals Albums (All & Releases)
        if ((selectedFilter == HomeFilter.ALL || selectedFilter == HomeFilter.RELEASES) && albums.isNotEmpty()) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    SectionHeader(title = if (selectedFilter == HomeFilter.RELEASES) "Latest Albums" else "Latest Arrivals")
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 18.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        items(albums.take(12), key = { it.id }) { album ->
                            AlbumCarouselCard(album = album, onClick = { onOpenAlbum(album) })
                        }
                    }
                }
            }
        }

        // Albums For You on Mixes filter so Mixes tab is rich & complete
        if (selectedFilter == HomeFilter.MIXES && albums.isNotEmpty()) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    SectionHeader(title = "Albums For You")
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 18.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        items(albums.take(10), key = { it.id }) { album ->
                            AlbumCarouselCard(album = album, onClick = { onOpenAlbum(album) })
                        }
                    }
                }
            }
        }

        // Artists Carousel on All
        if (selectedFilter == HomeFilter.ALL && parsedArtists.isNotEmpty()) {
            item {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    SectionHeader(title = "Artists")
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 18.dp),
                        horizontalArrangement = Arrangement.spacedBy(14.dp)
                    ) {
                        items(parsedArtists.take(14), key = { it.id }) { artist ->
                            Column(
                                modifier = Modifier
                                    .width(86.dp)
                                    .clickable { onOpenArtist(artist) },
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                CoverArtwork(
                                    url = artist.imageUrl,
                                    contentDescription = artist.name,
                                    modifier = Modifier.size(78.dp),
                                    cornerRadius = 39.dp,
                                    iconSize = 24.dp
                                )
                                Text(
                                    text = artist.name,
                                    color = VelarColors.LunarWhite,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Medium,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                    }
                }
            }
        }

        // Track list section tailored to selected chip
        val trackListTitle = when (selectedFilter) {
            HomeFilter.ON_REPEAT -> "Your Heavy Rotation"
            HomeFilter.RELEASES -> "Latest Release Tracks"
            HomeFilter.MIXES -> "Suggested Mix Tracks"
            HomeFilter.ALL -> "Suggested For You"
        }
        val displayedTracks = if (selectedFilter == HomeFilter.ON_REPEAT) onRepeatSongs else suggestedSongs

        if (displayedTracks.isNotEmpty()) {
            item {
                SectionHeader(title = trackListTitle)
            }
            items(displayedTracks, key = { "${selectedFilter.name}_${it.id}" }) { song ->
                SongRow(
                    song = song,
                    isPlaying = isPlaying && currentSong?.id == song.id,
                    isCurrentSong = currentSong?.id == song.id,
                    isFavourite = favouriteIds.contains(song.id),
                    isDownloaded = downloadedSongs.containsKey(song.id),
                    isDownloading = downloadingIds.contains(song.id),
                    onPlay = { playerController.playSong(song, displayedTracks) },
                    onToggleFavourite = { scope.launch { catalogRepository.toggleFavourite(song.id) } },
                    onPlayNext = { playerController.playNextInQueue(song) },
                    onAddToQueue = { playerController.addToQueue(song) },
                    onToggleDownload = { scope.launch { offlineRepository.toggleDownload(song) } },
                    onAddToPlaylist = { onAddToPlaylist(song) },
                    modifier = Modifier.padding(horizontal = 6.dp)
                )
            }
        }
    }
}

@Composable
fun SectionHeader(title: String) {
    Text(
        text = title,
        color = VelarColors.LunarWhite,
        fontSize = 19.sp,
        fontWeight = FontWeight.Bold,
        modifier = Modifier.padding(horizontal = 18.dp)
    )
}

@Composable
private fun JumpBackCard(
    song: Song,
    isActive: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .background(if (isActive) Color.White.copy(alpha = 0.11f) else VelarColors.Surface)
            .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(10.dp))
            .clickable(onClick = onClick)
            .padding(6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        CoverArtwork(
            url = song.resolvedCoverUrl,
            contentDescription = song.title,
            modifier = Modifier.size(44.dp),
            cornerRadius = 7.dp,
            iconSize = 16.dp
        )
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = song.title,
                color = if (isActive) VelarColors.AccentBlue else VelarColors.LunarWhite,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Text(
                text = song.artistDisplayName,
                color = VelarColors.Muted,
                fontSize = 11.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
    }
}

@Composable
private fun SmartMixCard(
    mix: SmartMix,
    onClick: () -> Unit
) {
    val accent = parseHexColor(mix.accentHex, VelarColors.AccentBlue)
    val cover = mix.songs.firstOrNull()?.resolvedCoverUrl

    Column(
        modifier = Modifier
            .width(156.dp)
            .clickable(onClick = onClick),
        verticalArrangement = Arrangement.spacedBy(7.dp)
    ) {
        Box(
            modifier = Modifier
                .size(156.dp)
                .clip(RoundedCornerShape(14.dp))
                .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(14.dp))
        ) {
            CoverArtwork(
                url = cover,
                contentDescription = mix.title,
                modifier = Modifier.fillMaxSize(),
                cornerRadius = 14.dp,
                showBorder = false
            )
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(
                        Brush.verticalGradient(
                            listOf(
                                accent.copy(alpha = 0.15f),
                                Color.Black.copy(alpha = 0.72f)
                            )
                        )
                    )
            )
            Column(
                modifier = Modifier
                    .align(Alignment.BottomStart)
                    .padding(12.dp)
            ) {
                Text(
                    text = mix.title,
                    color = VelarColors.LunarWhite,
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
        Text(
            text = mix.subtitle,
            color = VelarColors.Muted,
            fontSize = 12.sp,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
fun AlbumCarouselCard(
    album: GroupedAlbum,
    onClick: () -> Unit
) {
    Column(
        modifier = Modifier
            .width(142.dp)
            .clickable(onClick = onClick),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        CoverArtwork(
            url = album.coverUrl,
            contentDescription = album.title,
            modifier = Modifier.size(142.dp),
            cornerRadius = 12.dp,
            iconSize = 28.dp
        )
        Text(
            text = album.title,
            color = VelarColors.LunarWhite,
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        Text(
            text = album.artistName,
            color = VelarColors.Muted,
            fontSize = 11.sp,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}
