package com.velar.music.ui.screens

import androidx.compose.foundation.background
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Shuffle
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.data.CatalogRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.model.Song
import com.velar.music.player.PlayerController
import com.velar.music.ui.components.SongRow
import com.velar.music.ui.theme.VelarColors
import kotlinx.coroutines.launch

@Composable
fun LovedScreen(
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onAddToPlaylist: (Song) -> Unit
) {
    val songs by catalogRepository.songs.collectAsState()
    val favouriteIds by catalogRepository.favouriteIds.collectAsState()
    val downloadedSongs by offlineRepository.downloadedSongs.collectAsState()
    val downloadingIds by offlineRepository.downloadingIds.collectAsState()
    val currentSong by playerController.currentSong.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()
    val scope = rememberCoroutineScope()

    val lovedSongs = remember(songs, favouriteIds) {
        songs.filter { favouriteIds.contains(it.id) }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
            .statusBarsPadding()
    ) {
        // Compact editorial header matching Home
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp)
        ) {
            Text(
                text = "${lovedSongs.size} FAVOURITES",
                color = VelarColors.Muted,
                fontSize = 11.sp,
                fontWeight = FontWeight.SemiBold,
                letterSpacing = 1.6.sp
            )
            Text(
                text = "Loved",
                color = VelarColors.LunarWhite,
                fontSize = 28.sp,
                fontWeight = FontWeight.Bold
            )
        }

        if (lovedSongs.isEmpty()) {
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
                        imageVector = Icons.Rounded.Favorite,
                        contentDescription = null,
                        tint = VelarColors.LovedRed,
                        modifier = Modifier.size(44.dp)
                    )
                    Text(
                        text = "No Loved Tracks Yet",
                        color = VelarColors.LunarWhite,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = "Tap the heart icon on any track to keep it right here.",
                        color = VelarColors.Muted,
                        fontSize = 13.sp
                    )
                }
            }
        } else {
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(top = 4.dp, bottom = bottomInset + 20.dp)
            ) {
                item {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 10.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        Button(
                            onClick = { playerController.playSong(lovedSongs.first(), lovedSongs) },
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.buttonColors(
                                containerColor = VelarColors.LunarWhite,
                                contentColor = VelarColors.Obsidian
                            ),
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(Icons.Rounded.PlayArrow, null, modifier = Modifier.size(18.dp))
                            Spacer(modifier = Modifier.width(6.dp))
                            Text("Play All", fontWeight = FontWeight.Bold)
                        }

                        OutlinedButton(
                            onClick = {
                                val shuffled = lovedSongs.shuffled()
                                playerController.playSong(shuffled.first(), shuffled)
                            },
                            shape = RoundedCornerShape(12.dp),
                            colors = ButtonDefaults.outlinedButtonColors(contentColor = VelarColors.LunarWhite),
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(Icons.Rounded.Shuffle, null, modifier = Modifier.size(18.dp))
                            Spacer(modifier = Modifier.width(6.dp))
                            Text("Shuffle", fontWeight = FontWeight.SemiBold)
                        }
                    }
                    Spacer(modifier = Modifier.height(6.dp))
                }

                items(lovedSongs, key = { it.id }) { song ->
                    SongRow(
                        song = song,
                        isPlaying = isPlaying && currentSong?.id == song.id,
                        isCurrentSong = currentSong?.id == song.id,
                        isFavourite = true,
                        isDownloaded = downloadedSongs.containsKey(song.id),
                        isDownloading = downloadingIds.contains(song.id),
                        onPlay = { playerController.playSong(song, lovedSongs) },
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
}
