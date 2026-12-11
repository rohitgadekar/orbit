package com.velar.music.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Logout
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.data.AuthRepository
import com.velar.music.data.CatalogRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.model.Song
import com.velar.music.player.PlayerController
import com.velar.music.ui.components.SongRow
import com.velar.music.ui.theme.VelarColors
import kotlinx.coroutines.launch

@Composable
fun ProfileScreen(
    authRepository: AuthRepository,
    catalogRepository: CatalogRepository,
    offlineRepository: OfflineRepository,
    playerController: PlayerController,
    bottomInset: Dp,
    onAddToPlaylist: (Song) -> Unit,
    onSignedOut: () -> Unit
) {
    val profile by authRepository.profile.collectAsState()
    val session by authRepository.session.collectAsState()
    val songs by catalogRepository.songs.collectAsState()
    val playlists by catalogRepository.playlists.collectAsState()
    val favouriteIds by catalogRepository.favouriteIds.collectAsState()
    val downloadedSongs by offlineRepository.downloadedSongs.collectAsState()
    val downloadingIds by offlineRepository.downloadingIds.collectAsState()
    val totalBytes by offlineRepository.totalBytesUsed.collectAsState()
    val currentSong by playerController.currentSong.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()

    val scope = rememberCoroutineScope()
    var showEditNameDialog by remember { mutableStateOf(false) }

    val offlineList = remember(downloadedSongs) { downloadedSongs.values.toList() }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
            .statusBarsPadding(),
        contentPadding = PaddingValues(top = 12.dp, bottom = bottomInset + 24.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp)
    ) {
        // Compact editorial header matching Home
        item {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp),
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Text(
                    text = "LISTENER PROFILE",
                    color = VelarColors.Muted,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    letterSpacing = 1.6.sp
                )
                Text(
                    text = "Profile",
                    color = VelarColors.LunarWhite,
                    fontSize = 28.sp,
                    fontWeight = FontWeight.Bold
                )
            }
        }

        // User Card
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(VelarColors.Surface)
                    .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(16.dp))
                    .padding(16.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(56.dp)
                        .clip(CircleShape)
                        .background(VelarColors.Elevated)
                        .border(0.75.dp, VelarColors.SubtleBorder, CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Person,
                        contentDescription = null,
                        tint = VelarColors.Titanium,
                        modifier = Modifier.size(28.dp)
                    )
                }

                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = profile?.displayName ?: "Velar Listener",
                        color = VelarColors.LunarWhite,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = session?.email ?: "",
                        color = VelarColors.Muted,
                        fontSize = 12.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }

                IconButton(onClick = { showEditNameDialog = true }) {
                    Icon(
                        imageVector = Icons.Rounded.Edit,
                        contentDescription = "Edit Name",
                        tint = VelarColors.Titanium,
                        modifier = Modifier.size(19.dp)
                    )
                }
            }
        }

        // Stats Row
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                StatTile("Tracks", songs.size.toString(), Modifier.weight(1f))
                StatTile("Loved", favouriteIds.size.toString(), Modifier.weight(1f))
                StatTile("Playlists", playlists.size.toString(), Modifier.weight(1f))
            }
        }

        // Audio Engine info card
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(VelarColors.Surface)
                    .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(14.dp))
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Icon(
                    imageVector = Icons.Rounded.GraphicEq,
                    contentDescription = null,
                    tint = VelarColors.AccentBlue,
                    modifier = Modifier.size(22.dp)
                )
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Velar Lossless Engine",
                        color = VelarColors.LunarWhite,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                    Text(
                        text = "Media3 ExoPlayer • Bit-accurate local & cloud playback",
                        color = VelarColors.Muted,
                        fontSize = 12.sp
                    )
                }
            }
        }

        // Offline Storage header
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column {
                    Text(
                        text = "Offline Downloads",
                        color = VelarColors.LunarWhite,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold
                    )
                    Text(
                        text = "${offlineList.size} tracks • ${if (totalBytes >= 0) offlineRepository.formattedStorageUsed else ""}",
                        color = VelarColors.Muted,
                        fontSize = 12.sp
                    )
                }
                if (offlineList.isNotEmpty()) {
                    TextButton(onClick = { offlineRepository.clearAllDownloads() }) {
                        Icon(
                            Icons.Rounded.DeleteOutline,
                            contentDescription = null,
                            tint = VelarColors.LovedRed,
                            modifier = Modifier.size(16.dp)
                        )
                        Text(" Clear", color = VelarColors.LovedRed, fontSize = 13.sp)
                    }
                }
            }
        }

        if (offlineList.isEmpty()) {
            item {
                Text(
                    text = "Download songs from the player or track menu for instant offline playback.",
                    color = VelarColors.Muted,
                    fontSize = 13.sp,
                    modifier = Modifier.padding(horizontal = 18.dp)
                )
            }
        } else {
            items(offlineList, key = { it.id }) { song ->
                SongRow(
                    song = song,
                    isPlaying = isPlaying && currentSong?.id == song.id,
                    isCurrentSong = currentSong?.id == song.id,
                    isFavourite = favouriteIds.contains(song.id),
                    isDownloaded = true,
                    isDownloading = downloadingIds.contains(song.id),
                    onPlay = { playerController.playSong(song, offlineList) },
                    onToggleFavourite = { scope.launch { catalogRepository.toggleFavourite(song.id) } },
                    onPlayNext = { playerController.playNextInQueue(song) },
                    onAddToQueue = { playerController.addToQueue(song) },
                    onToggleDownload = { scope.launch { offlineRepository.toggleDownload(song) } },
                    onAddToPlaylist = { onAddToPlaylist(song) },
                    modifier = Modifier.padding(horizontal = 6.dp)
                )
            }
        }

        // Sign Out CTA (stops playback immediately!)
        item {
            Spacer(modifier = Modifier.height(6.dp))
            OutlinedButton(
                onClick = {
                    scope.launch {
                        playerController.stopAndClear()
                        catalogRepository.clearOnSignOut()
                        authRepository.signOut()
                        onSignedOut()
                    }
                },
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = VelarColors.LovedRed),
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp)
                    .height(50.dp)
            ) {
                Icon(Icons.Rounded.Logout, null, modifier = Modifier.size(18.dp))
                Text(
                    text = "  Sign Out",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.SemiBold
                )
            }
        }
    }

    if (showEditNameDialog) {
        var newName by remember { mutableStateOf(profile?.displayName ?: "") }
        AlertDialog(
            onDismissRequest = { showEditNameDialog = false },
            containerColor = VelarColors.Elevated,
            title = { Text("Update Display Name", color = VelarColors.LunarWhite) },
            text = {
                OutlinedTextField(
                    value = newName,
                    onValueChange = { newName = it },
                    singleLine = true,
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedTextColor = VelarColors.LunarWhite,
                        unfocusedTextColor = VelarColors.LunarWhite,
                        focusedBorderColor = VelarColors.Titanium,
                        unfocusedBorderColor = VelarColors.SubtleBorder
                    )
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        val trimmed = newName.trim()
                        showEditNameDialog = false
                        if (trimmed.isNotEmpty()) {
                            scope.launch { authRepository.updateDisplayName(trimmed) }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = VelarColors.LunarWhite,
                        contentColor = VelarColors.Obsidian
                    )
                ) {
                    Text("Save", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showEditNameDialog = false }) {
                    Text("Cancel", color = VelarColors.Muted)
                }
            }
        )
    }
}

@Composable
private fun StatTile(label: String, value: String, modifier: Modifier = Modifier) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(VelarColors.Surface)
            .border(0.75.dp, VelarColors.SubtleBorder, RoundedCornerShape(14.dp))
            .padding(vertical = 14.dp, horizontal = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        Text(
            text = value,
            color = VelarColors.LunarWhite,
            fontSize = 20.sp,
            fontWeight = FontWeight.Bold
        )
        Text(
            text = label,
            color = VelarColors.Muted,
            fontSize = 11.sp,
            fontWeight = FontWeight.Medium
        )
    }
}
