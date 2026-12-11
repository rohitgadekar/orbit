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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material.icons.rounded.SwapVert
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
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

private enum class LibrarySegment(val label: String) {
    SONGS("Songs"),
    ALBUMS("Albums"),
    ARTISTS("Artists")
}

private enum class SongSortOption(val label: String) {
    LAST_ADDED("Last Added"),
    TITLE_ASC("Title (A–Z)"),
    TITLE_DESC("Title (Z–A)"),
    ARTIST_ASC("Artist (A–Z)"),
    MOST_PLAYED("Most Played")
}

private enum class AlbumSortOption(val label: String) {
    TITLE_ASC("Title (A–Z)"),
    TITLE_DESC("Title (Z–A)"),
    ARTIST_ASC("Artist (A–Z)"),
    MOST_TRACKS("Most Tracks")
}

private enum class ArtistSortOption(val label: String) {
    NAME_ASC("Name (A–Z)"),
    NAME_DESC("Name (Z–A)"),
    MOST_PLAYED("Most Played"),
    MOST_TRACKS("Most Tracks")
}

@Composable
fun LibraryScreen(
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onOpenAlbum: (GroupedAlbum) -> Unit,
    onOpenArtist: (ParsedArtist) -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    val songs by catalogRepository.songs.collectAsState()
    val favouriteIds by catalogRepository.favouriteIds.collectAsState()
    val downloadedSongs by offlineRepository.downloadedSongs.collectAsState()
    val downloadingIds by offlineRepository.downloadingIds.collectAsState()
    val currentSong by playerController.currentSong.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()
    val scope = rememberCoroutineScope()

    var selectedSegment by remember { mutableStateOf(LibrarySegment.SONGS) }
    var searchQuery by remember { mutableStateOf("") }
    var songSort by remember { mutableStateOf(SongSortOption.LAST_ADDED) }
    var albumSort by remember { mutableStateOf(AlbumSortOption.TITLE_ASC) }
    var artistSort by remember { mutableStateOf(ArtistSortOption.NAME_ASC) }
    var sortMenuOpen by remember { mutableStateOf(false) }

    val filteredSongs = remember(songs, searchQuery, songSort) {
        val base = if (searchQuery.isBlank()) {
            songs
        } else {
            val q = searchQuery.trim()
            songs.filter {
                it.title.contains(q, ignoreCase = true) ||
                    it.artistDisplayName.contains(q, ignoreCase = true) ||
                    it.albumDisplayTitle.contains(q, ignoreCase = true)
            }
        }
        when (songSort) {
            SongSortOption.LAST_ADDED -> base
            SongSortOption.TITLE_ASC -> base.sortedBy { it.title.lowercase() }
            SongSortOption.TITLE_DESC -> base.sortedByDescending { it.title.lowercase() }
            SongSortOption.ARTIST_ASC -> base.sortedBy { it.artistDisplayName.lowercase() }
            SongSortOption.MOST_PLAYED -> base.sortedByDescending { it.playCount }
        }
    }

    val filteredAlbums = remember(songs, searchQuery, albumSort) {
        val base = catalogRepository.groupedAlbums().let { list ->
            if (searchQuery.isBlank()) list else list.filter {
                it.title.contains(searchQuery.trim(), ignoreCase = true) ||
                    it.artistName.contains(searchQuery.trim(), ignoreCase = true)
            }
        }
        when (albumSort) {
            AlbumSortOption.TITLE_ASC -> base.sortedBy { it.title.lowercase() }
            AlbumSortOption.TITLE_DESC -> base.sortedByDescending { it.title.lowercase() }
            AlbumSortOption.ARTIST_ASC -> base.sortedBy { it.artistName.lowercase() }
            AlbumSortOption.MOST_TRACKS -> base.sortedByDescending { it.songs.size }
        }
    }

    val filteredArtists = remember(songs, searchQuery, artistSort) {
        val base = catalogRepository.parsedArtists().let { list ->
            if (searchQuery.isBlank()) list else list.filter {
                it.name.contains(searchQuery.trim(), ignoreCase = true)
            }
        }
        when (artistSort) {
            ArtistSortOption.NAME_ASC -> base.sortedBy { it.name.lowercase() }
            ArtistSortOption.NAME_DESC -> base.sortedByDescending { it.name.lowercase() }
            ArtistSortOption.MOST_PLAYED -> base.sortedByDescending { it.totalPlays }
            ArtistSortOption.MOST_TRACKS -> base.sortedByDescending { it.trackCount }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
            .statusBarsPadding()
    ) {
        // Compact editorial header matching Home (no unnecessary top space)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.Bottom
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    text = "YOUR COLLECTION",
                    color = VelarColors.Muted,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    letterSpacing = 1.6.sp
                )
                Text(
                    text = "Library",
                    color = VelarColors.LunarWhite,
                    fontSize = 28.sp,
                    fontWeight = FontWeight.Bold
                )
            }

            // Single Sort By button (no filter button, no A–Z index scroller)
            Box {
                val activeLabel = when (selectedSegment) {
                    LibrarySegment.SONGS -> songSort.label
                    LibrarySegment.ALBUMS -> albumSort.label
                    LibrarySegment.ARTISTS -> artistSort.label
                }
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(VelarColors.Surface)
                        .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(50))
                        .clickable { sortMenuOpen = true }
                        .padding(horizontal = 12.dp, vertical = 7.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.SwapVert,
                        contentDescription = "Sort By",
                        tint = VelarColors.Titanium,
                        modifier = Modifier.size(16.dp)
                    )
                    Text(
                        text = activeLabel,
                        color = VelarColors.Titanium,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium
                    )
                }

                DropdownMenu(
                    expanded = sortMenuOpen,
                    onDismissRequest = { sortMenuOpen = false },
                    modifier = Modifier.background(VelarColors.Elevated)
                ) {
                    when (selectedSegment) {
                        LibrarySegment.SONGS -> SongSortOption.entries.forEach { option ->
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        option.label,
                                        color = if (songSort == option) VelarColors.AccentBlue else VelarColors.LunarWhite
                                    )
                                },
                                onClick = {
                                    songSort = option
                                    sortMenuOpen = false
                                }
                            )
                        }
                        LibrarySegment.ALBUMS -> AlbumSortOption.entries.forEach { option ->
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        option.label,
                                        color = if (albumSort == option) VelarColors.AccentBlue else VelarColors.LunarWhite
                                    )
                                },
                                onClick = {
                                    albumSort = option
                                    sortMenuOpen = false
                                }
                            )
                        }
                        LibrarySegment.ARTISTS -> ArtistSortOption.entries.forEach { option ->
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        option.label,
                                        color = if (artistSort == option) VelarColors.AccentBlue else VelarColors.LunarWhite
                                    )
                                },
                                onClick = {
                                    artistSort = option
                                    sortMenuOpen = false
                                }
                            )
                        }
                    }
                }
            }
        }

        // Songs | Albums | Artists segmented bar
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp)
                .clip(RoundedCornerShape(12.dp))
                .background(VelarColors.Surface)
                .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(12.dp))
                .padding(4.dp)
        ) {
            LibrarySegment.entries.forEach { seg ->
                val active = selectedSegment == seg
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(9.dp))
                        .background(if (active) VelarColors.Elevated else Color.Transparent)
                        .clickable { selectedSegment = seg }
                        .padding(vertical = 8.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = seg.label,
                        color = if (active) VelarColors.LunarWhite else VelarColors.Muted,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                }
            }
        }

        Spacer(modifier = Modifier.height(10.dp))

        // Search bar
        OutlinedTextField(
            value = searchQuery,
            onValueChange = { searchQuery = it },
            placeholder = {
                Text(
                    text = "Search songs, albums, artists",
                    color = VelarColors.Muted,
                    fontSize = 14.sp
                )
            },
            leadingIcon = {
                Icon(Icons.Rounded.Search, contentDescription = null, tint = VelarColors.Muted)
            },
            singleLine = true,
            shape = RoundedCornerShape(12.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedTextColor = VelarColors.LunarWhite,
                unfocusedTextColor = VelarColors.LunarWhite,
                focusedContainerColor = VelarColors.Surface,
                unfocusedContainerColor = VelarColors.Surface,
                focusedBorderColor = VelarColors.Titanium.copy(alpha = 0.4f),
                unfocusedBorderColor = VelarColors.SubtleBorder
            ),
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp)
        )

        Spacer(modifier = Modifier.height(8.dp))

        when (selectedSegment) {
            LibrarySegment.SONGS -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(top = 4.dp, bottom = bottomInset + 20.dp)
                ) {
                    items(filteredSongs, key = { it.id }) { song ->
                        SongRow(
                            song = song,
                            isPlaying = isPlaying && currentSong?.id == song.id,
                            isCurrentSong = currentSong?.id == song.id,
                            isFavourite = favouriteIds.contains(song.id),
                            isDownloaded = downloadedSongs.containsKey(song.id),
                            isDownloading = downloadingIds.contains(song.id),
                            onPlay = { playerController.playSong(song, filteredSongs) },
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

            LibrarySegment.ALBUMS -> {
                val rows = filteredAlbums.chunked(2)
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(
                        start = 18.dp,
                        end = 18.dp,
                        top = 6.dp,
                        bottom = bottomInset + 20.dp
                    ),
                    verticalArrangement = Arrangement.spacedBy(16.dp)
                ) {
                    items(rows) { pair ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            pair.forEach { album ->
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clickable { onOpenAlbum(album) },
                                    verticalArrangement = Arrangement.spacedBy(6.dp)
                                ) {
                                    CoverArtwork(
                                        url = album.coverUrl,
                                        contentDescription = album.title,
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(162.dp),
                                        cornerRadius = 12.dp,
                                        iconSize = 28.dp
                                    )
                                    Text(
                                        text = album.title,
                                        color = VelarColors.LunarWhite,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                    Text(
                                        text = "${album.artistName} • ${album.songs.size} tracks",
                                        color = VelarColors.Muted,
                                        fontSize = 12.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis
                                    )
                                }
                            }
                            if (pair.size == 1) Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                }
            }

            LibrarySegment.ARTISTS -> {
                LazyColumn(
                    modifier = Modifier.fillMaxSize(),
                    contentPadding = PaddingValues(
                        start = 18.dp,
                        end = 18.dp,
                        top = 6.dp,
                        bottom = bottomInset + 20.dp
                    ),
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    items(filteredArtists, key = { it.id }) { artist ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(12.dp))
                                .background(VelarColors.Surface)
                                .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(12.dp))
                                .clickable { onOpenArtist(artist) }
                                .padding(10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp)
                        ) {
                            CoverArtwork(
                                url = artist.imageUrl,
                                contentDescription = artist.name,
                                modifier = Modifier.size(54.dp),
                                cornerRadius = 27.dp,
                                iconSize = 20.dp
                            )
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    text = artist.name,
                                    color = VelarColors.LunarWhite,
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    text = "${artist.trackCount} tracks • ${artist.totalPlays} plays",
                                    color = VelarColors.Muted,
                                    fontSize = 12.sp
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun AlbumDetailScreen(
    album: GroupedAlbum,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onBack: () -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    CollectionDetailScreen(
        title = album.title,
        subtitle = "${album.artistName} • ${album.songs.size} tracks",
        coverUrl = album.coverUrl,
        bio = null,
        circularArtwork = false,
        songs = album.songs,
        catalogRepository = catalogRepository,
        offlineRepository = offlineRepository,
        playerController = playerController,
        bottomInset = bottomInset,
        onBack = onBack,
        onAddToPlaylist = onAddToPlaylist
    )
}

@Composable
fun ArtistDetailScreen(
    artist: ParsedArtist,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onBack: () -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    CollectionDetailScreen(
        title = artist.name,
        subtitle = "${artist.trackCount} tracks • ${artist.totalPlays} plays",
        coverUrl = artist.imageUrl,
        bio = artist.bio,
        circularArtwork = true,
        songs = artist.songs,
        catalogRepository = catalogRepository,
        offlineRepository = offlineRepository,
        playerController = playerController,
        bottomInset = bottomInset,
        onBack = onBack,
        onAddToPlaylist = onAddToPlaylist
    )
}

@Composable
fun SmartMixDetailScreen(
    mix: SmartMix,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onBack: () -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    CollectionDetailScreen(
        title = mix.title,
        subtitle = "${mix.subtitle} • ${mix.songs.size} tracks",
        coverUrl = mix.songs.firstOrNull()?.resolvedCoverUrl,
        bio = null,
        circularArtwork = false,
        songs = mix.songs,
        catalogRepository = catalogRepository,
        offlineRepository = offlineRepository,
        playerController = playerController,
        bottomInset = bottomInset,
        onBack = onBack,
        onAddToPlaylist = onAddToPlaylist
    )
}

@Composable
fun CollectionDetailScreen(
    title: String,
    subtitle: String,
    coverUrl: String?,
    bio: String?,
    circularArtwork: Boolean,
    songs: List<Song>,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onBack: () -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    val favouriteIds by catalogRepository.favouriteIds.collectAsState()
    val downloadedSongs by offlineRepository.downloadedSongs.collectAsState()
    val downloadingIds by offlineRepository.downloadingIds.collectAsState()
    val currentSong by playerController.currentSong.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()
    val scope = rememberCoroutineScope()

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
            .statusBarsPadding(),
        contentPadding = PaddingValues(top = 8.dp, bottom = bottomInset + 24.dp)
    ) {
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                IconButton(onClick = onBack) {
                    Icon(
                        imageVector = Icons.Rounded.ArrowBack,
                        contentDescription = "Back",
                        tint = VelarColors.LunarWhite
                    )
                }
            }
        }

        item {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                CoverArtwork(
                    url = coverUrl,
                    contentDescription = title,
                    modifier = Modifier.size(188.dp),
                    cornerRadius = if (circularArtwork) 94.dp else 16.dp,
                    iconSize = 44.dp
                )

                Spacer(modifier = Modifier.height(16.dp))

                Text(
                    text = title,
                    color = VelarColors.LunarWhite,
                    fontSize = 23.sp,
                    fontWeight = FontWeight.Bold
                )
                Text(
                    text = subtitle,
                    color = VelarColors.Muted,
                    fontSize = 13.sp,
                    modifier = Modifier.padding(top = 4.dp)
                )

                if (!bio.isNullOrBlank()) {
                    Text(
                        text = bio,
                        color = VelarColors.Titanium.copy(alpha = 0.85f),
                        fontSize = 13.sp,
                        lineHeight = 19.sp,
                        modifier = Modifier.padding(top = 12.dp)
                    )
                }

                Spacer(modifier = Modifier.height(16.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Button(
                        onClick = { songs.firstOrNull()?.let { playerController.playSong(it, songs) } },
                        enabled = songs.isNotEmpty(),
                        shape = RoundedCornerShape(12.dp),
                        colors = ButtonDefaults.buttonColors(
                            containerColor = VelarColors.LunarWhite,
                            contentColor = VelarColors.Obsidian
                        ),
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Rounded.PlayArrow, null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("Play", fontWeight = FontWeight.Bold)
                    }

                    OutlinedButton(
                        onClick = {
                            if (songs.isNotEmpty()) {
                                val shuffled = songs.shuffled()
                                playerController.playSong(shuffled.first(), shuffled)
                            }
                        },
                        enabled = songs.isNotEmpty(),
                        shape = RoundedCornerShape(12.dp),
                        colors = ButtonDefaults.outlinedButtonColors(contentColor = VelarColors.LunarWhite),
                        modifier = Modifier.weight(1f)
                    ) {
                        Icon(Icons.Rounded.Shuffle, null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("Shuffle", fontWeight = FontWeight.SemiBold)
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))
            }
        }

        items(songs.indices.toList(), key = { idx -> "${songs[idx].id}_$idx" }) { idx ->
            val song = songs[idx]
            SongRow(
                song = song,
                isPlaying = isPlaying && currentSong?.id == song.id,
                isCurrentSong = currentSong?.id == song.id,
                isFavourite = favouriteIds.contains(song.id),
                isDownloaded = downloadedSongs.containsKey(song.id),
                isDownloading = downloadingIds.contains(song.id),
                onPlay = { playerController.playSong(song, songs) },
                onToggleFavourite = { scope.launch { catalogRepository.toggleFavourite(song.id) } },
                onPlayNext = { playerController.playNextInQueue(song) },
                onAddToQueue = { playerController.addToQueue(song) },
                onToggleDownload = { scope.launch { offlineRepository.toggleDownload(song) } },
                onAddToPlaylist = { onAddToPlaylist(song) },
                indexNumber = if (circularArtwork) null else idx + 1,
                modifier = Modifier.padding(horizontal = 6.dp)
            )
        }
    }
}
