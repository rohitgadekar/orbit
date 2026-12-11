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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.QueueMusic
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.data.CatalogRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.model.Playlist
import com.velar.music.model.Song
import com.velar.music.player.PlayerController
import com.velar.music.ui.components.CoverArtwork
import com.velar.music.ui.components.CreatePlaylistDialog
import com.velar.music.ui.theme.VelarColors
import kotlinx.coroutines.launch

@Composable
fun PlaylistsScreen(
    catalogRepository: CatalogRepository,
    bottomInset: Dp,
    onOpenPlaylist: (Playlist) -> Unit
) {
    val playlists by catalogRepository.playlists.collectAsState()
    val playlistSongsMap by catalogRepository.playlistSongsMap.collectAsState()
    val scope = rememberCoroutineScope()
    var showCreateDialog by remember { mutableStateOf(false) }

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
                    text = "CURATED",
                    color = VelarColors.Muted,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    letterSpacing = 1.6.sp
                )
                Text(
                    text = "Playlists",
                    color = VelarColors.LunarWhite,
                    fontSize = 28.sp,
                    fontWeight = FontWeight.Bold
                )
            }

            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(VelarColors.LunarWhite)
                    .clickable { showCreateDialog = true }
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Icon(
                    imageVector = Icons.Rounded.Add,
                    contentDescription = null,
                    tint = VelarColors.Obsidian,
                    modifier = Modifier.size(16.dp)
                )
                Text(
                    text = "New",
                    color = VelarColors.Obsidian,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold
                )
            }
        }

        if (playlists.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(bottom = bottomInset),
                contentAlignment = Alignment.Center
            ) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.padding(horizontal = 32.dp)
                ) {
                    Icon(
                        imageVector = Icons.Rounded.QueueMusic,
                        contentDescription = null,
                        tint = VelarColors.Muted,
                        modifier = Modifier.size(44.dp)
                    )
                    Text(
                        text = "No Playlists Yet",
                        color = VelarColors.LunarWhite,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = "Create collections for your favorite lossless albums and mixes.",
                        color = VelarColors.Muted,
                        fontSize = 13.sp
                    )
                }
            }
        } else {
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
                items(playlists, key = { it.id }) { playlist ->
                    val cachedSongs = playlistSongsMap[playlist.id]
                    val cover = playlist.coverUrl ?: cachedSongs?.firstOrNull()?.resolvedCoverUrl
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(VelarColors.Surface)
                            .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(14.dp))
                            .clickable { onOpenPlaylist(playlist) }
                            .padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        CoverArtwork(
                            url = cover,
                            contentDescription = playlist.name,
                            modifier = Modifier.size(58.dp),
                            cornerRadius = 10.dp,
                            iconSize = 22.dp
                        )
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = playlist.name,
                                color = VelarColors.LunarWhite,
                                fontSize = 16.sp,
                                fontWeight = FontWeight.SemiBold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis
                            )
                            Text(
                                text = cachedSongs?.let { "${it.size} tracks" } ?: "Tap to view tracks",
                                color = VelarColors.Muted,
                                fontSize = 12.sp
                            )
                        }
                        IconButton(
                            onClick = { scope.launch { catalogRepository.deletePlaylist(playlist.id) } }
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.DeleteOutline,
                                contentDescription = "Delete playlist",
                                tint = VelarColors.Muted,
                                modifier = Modifier.size(20.dp)
                            )
                        }
                    }
                }
            }
        }
    }

    if (showCreateDialog) {
        CreatePlaylistDialog(
            onDismiss = { showCreateDialog = false },
            onConfirm = { name ->
                showCreateDialog = false
                scope.launch { catalogRepository.createPlaylist(name) }
            }
        )
    }
}

@Composable
fun PlaylistDetailScreen(
    playlist: Playlist,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onBack: () -> Unit,
    onAddToPlaylist: (Song) -> Unit
) {
    val playlistSongsMap by catalogRepository.playlistSongsMap.collectAsState()

    LaunchedEffect(playlist.id) {
        catalogRepository.fetchSongsInPlaylist(playlist.id)
    }

    val songs = playlistSongsMap[playlist.id].orEmpty()

    CollectionDetailScreen(
        title = playlist.name,
        subtitle = "${songs.size} tracks",
        coverUrl = playlist.coverUrl ?: songs.firstOrNull()?.resolvedCoverUrl,
        bio = null,
        circularArtwork = false,
        songs = songs,
        catalogRepository = catalogRepository,
        offlineRepository = offlineRepository,
        playerController = playerController,
        bottomInset = bottomInset,
        onBack = onBack,
        onAddToPlaylist = onAddToPlaylist
    )
}
