package com.velar.music.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.LibraryMusic
import androidx.compose.material.icons.outlined.Person
import androidx.compose.material.icons.outlined.QueueMusic
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.QueueMusic
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velar.music.AppContainer
import com.velar.music.model.GroupedAlbum
import com.velar.music.model.ParsedArtist
import com.velar.music.model.Playlist
import com.velar.music.model.SmartMix
import com.velar.music.model.Song
import com.velar.music.ui.components.AddToPlaylistSheet
import com.velar.music.ui.components.MiniPlayerBar
import com.velar.music.ui.screens.AlbumDetailScreen
import com.velar.music.ui.screens.ArtistDetailScreen
import com.velar.music.ui.screens.AuthScreen
import com.velar.music.ui.screens.HomeScreen
import com.velar.music.ui.screens.LibraryScreen
import com.velar.music.ui.screens.LovedScreen
import com.velar.music.ui.screens.NowPlayingSheet
import com.velar.music.ui.screens.PlaylistDetailScreen
import com.velar.music.ui.screens.PlaylistsScreen
import com.velar.music.ui.screens.ProfileScreen
import com.velar.music.ui.screens.SmartMixDetailScreen
import com.velar.music.ui.theme.VelarColors
import kotlinx.coroutines.launch

enum class VelarTab(
    val title: String,
    val selectedIcon: ImageVector,
    val unselectedIcon: ImageVector
) {
    HOME("Home", Icons.Rounded.Home, Icons.Outlined.Home),
    LIBRARY("Library", Icons.Rounded.LibraryMusic, Icons.Outlined.LibraryMusic),
    PLAYLISTS("Playlists", Icons.Rounded.QueueMusic, Icons.Outlined.QueueMusic),
    LOVED("Loved", Icons.Rounded.Favorite, Icons.Outlined.FavoriteBorder),
    PROFILE("Profile", Icons.Rounded.Person, Icons.Outlined.Person)
}

private sealed interface DetailRoute {
    data class Album(val album: GroupedAlbum) : DetailRoute
    data class Artist(val artist: ParsedArtist) : DetailRoute
    data class Mix(val mix: SmartMix) : DetailRoute
    data class PlaylistDetail(val playlist: Playlist) : DetailRoute
}

@Composable
fun VelarAppRoot(
    container: AppContainer,
    pendingDeepLinkUri: String?,
    onConsumeDeepLink: () -> Unit
) {
    val authRepository = container.authRepository
    val catalogRepository = container.catalogRepository
    val offlineRepository = container.offlineRepository
    val lyricsRepository = container.lyricsRepository
    val playerController = container.playerController

    val session by authRepository.session.collectAsState()
    val playlists by catalogRepository.playlists.collectAsState()
    val currentSong by playerController.currentSong.collectAsState()
    val isPlaying by playerController.isPlaying.collectAsState()
    val isBuffering by playerController.isBuffering.collectAsState()
    val currentTime by playerController.currentTime.collectAsState()
    val duration by playerController.duration.collectAsState()
    val palette by playerController.paletteColors.collectAsState()

    val scope = rememberCoroutineScope()

    var restoringSession by remember { mutableStateOf(true) }
    var activeTab by remember { mutableStateOf(VelarTab.HOME) }
    var detailRoute by remember { mutableStateOf<DetailRoute?>(null) }
    var showNowPlaying by remember { mutableStateOf(false) }
    var songForPlaylistPicker by remember { mutableStateOf<Song?>(null) }

    LaunchedEffect(Unit) {
        authRepository.restoreSession()
        restoringSession = false
    }

    LaunchedEffect(session?.accessToken) {
        if (session != null) {
            catalogRepository.refresh(force = true)
            playerController.syncWidgetSnapshot(force = true)
        }
    }

    LaunchedEffect(pendingDeepLinkUri, session) {
        val uri = pendingDeepLinkUri ?: return@LaunchedEffect
        if (session == null) return@LaunchedEffect
        when {
            uri.startsWith("velar://now-playing") -> {
                if (playerController.currentSong.value != null) {
                    showNowPlaying = true
                }
            }
            uri.startsWith("velar://play/") -> {
                val songId = uri.removePrefix("velar://play/").trim()
                if (songId.isNotEmpty()) {
                    playerController.playFromWidget(songId)
                    showNowPlaying = true
                }
            }
        }
        onConsumeDeepLink()
    }

    if (showNowPlaying) {
        BackHandler { showNowPlaying = false }
    } else if (detailRoute != null) {
        BackHandler { detailRoute = null }
    }

    if (restoringSession) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(VelarColors.Obsidian),
            contentAlignment = Alignment.Center
        ) {
            CircularProgressIndicator(color = VelarColors.LunarWhite)
        }
        return
    }

    if (session == null) {
        AuthScreen(
            authRepository = authRepository,
            onAuthenticated = {
                scope.launch { catalogRepository.refresh(force = true) }
            }
        )
        return
    }

    val bottomOverlayPadding = if (currentSong != null) 142.dp else 78.dp

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(VelarColors.Obsidian)
    ) {
        val currentDetail = detailRoute
        if (currentDetail != null) {
            when (currentDetail) {
                is DetailRoute.Album -> AlbumDetailScreen(
                    album = currentDetail.album,
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onBack = { detailRoute = null },
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
                is DetailRoute.Artist -> ArtistDetailScreen(
                    artist = currentDetail.artist,
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onBack = { detailRoute = null },
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
                is DetailRoute.Mix -> SmartMixDetailScreen(
                    mix = currentDetail.mix,
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onBack = { detailRoute = null },
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
                is DetailRoute.PlaylistDetail -> PlaylistDetailScreen(
                    playlist = currentDetail.playlist,
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onBack = { detailRoute = null },
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
            }
        } else {
            when (activeTab) {
                VelarTab.HOME -> HomeScreen(
                    authRepository = authRepository,
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onOpenAlbum = { detailRoute = DetailRoute.Album(it) },
                    onOpenArtist = { detailRoute = DetailRoute.Artist(it) },
                    onOpenMix = { detailRoute = DetailRoute.Mix(it) },
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
                VelarTab.LIBRARY -> LibraryScreen(
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onOpenAlbum = { detailRoute = DetailRoute.Album(it) },
                    onOpenArtist = { detailRoute = DetailRoute.Artist(it) },
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
                VelarTab.PLAYLISTS -> PlaylistsScreen(
                    catalogRepository = catalogRepository,
                    bottomInset = bottomOverlayPadding,
                    onOpenPlaylist = { detailRoute = DetailRoute.PlaylistDetail(it) }
                )
                VelarTab.LOVED -> LovedScreen(
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onAddToPlaylist = { songForPlaylistPicker = it }
                )
                VelarTab.PROFILE -> ProfileScreen(
                    authRepository = authRepository,
                    catalogRepository = catalogRepository,
                    offlineRepository = offlineRepository,
                    playerController = playerController,
                    bottomInset = bottomOverlayPadding,
                    onAddToPlaylist = { songForPlaylistPicker = it },
                    onSignedOut = {
                        detailRoute = null
                        activeTab = VelarTab.HOME
                    }
                )
            }
        }

        // Floating Mini-Player + Native Floating Bottom Tab Bar
        Column(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(bottom = 8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            val activeSong = currentSong
            if (activeSong != null) {
                val safeDur = maxOf(duration, activeSong.durationSeconds ?: 0.0, 1.0)
                val progress = (currentTime / safeDur).toFloat().coerceIn(0f, 1f)
                MiniPlayerBar(
                    song = activeSong,
                    isPlaying = isPlaying,
                    isBuffering = isBuffering,
                    progress = progress,
                    palette = palette,
                    onOpenNowPlaying = { showNowPlaying = true },
                    onTogglePlayPause = { playerController.togglePlayPause() },
                    onNext = { playerController.nextTrack() }
                )
            }

            VelarBottomBar(
                activeTab = activeTab,
                onSelectTab = { tab ->
                    activeTab = tab
                    detailRoute = null
                }
            )
        }

        // Fullscreen Now Playing Modal Sheet
        AnimatedVisibility(
            visible = showNowPlaying && currentSong != null,
            enter = slideInVertically(initialOffsetY = { it }) + fadeIn(),
            exit = slideOutVertically(targetOffsetY = { it }) + fadeOut()
        ) {
            NowPlayingSheet(
                catalogRepository = catalogRepository,
                offlineRepository = offlineRepository,
                lyricsRepository = lyricsRepository,
                playerController = playerController,
                onCollapse = { showNowPlaying = false },
                onAddToPlaylist = { songForPlaylistPicker = it }
            )
        }
    }

    val pickerSong = songForPlaylistPicker
    if (pickerSong != null) {
        AddToPlaylistSheet(
            song = pickerSong,
            playlists = playlists,
            onDismiss = { songForPlaylistPicker = null },
            onSelectPlaylist = { playlist ->
                val chosen = pickerSong
                songForPlaylistPicker = null
                scope.launch { catalogRepository.addSongToPlaylist(playlist.id, chosen) }
            },
            onCreateAndAdd = { name ->
                val chosen = pickerSong
                songForPlaylistPicker = null
                scope.launch {
                    val created = catalogRepository.createPlaylist(name)
                    if (created != null) {
                        catalogRepository.addSongToPlaylist(created.id, chosen)
                    }
                }
            }
        )
    }
}

@Composable
private fun VelarBottomBar(
    activeTab: VelarTab,
    onSelectTab: (VelarTab) -> Unit
) {
    val shape = RoundedCornerShape(24.dp)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 14.dp)
            .clip(shape)
            .background(Color(0xFF131317).copy(alpha = 0.94f))
            .border(0.75.dp, Color.White.copy(alpha = 0.12f), shape)
            .padding(horizontal = 6.dp, vertical = 6.dp),
        horizontalArrangement = Arrangement.SpaceEvenly,
        verticalAlignment = Alignment.CenterVertically
    ) {
        VelarTab.entries.forEach { tab ->
            val selected = activeTab == tab
            val tint = if (selected) VelarColors.LunarWhite else VelarColors.Muted
            Column(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(16.dp))
                    .clickable { onSelectTab(tab) }
                    .padding(vertical = 4.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(2.dp)
            ) {
                Icon(
                    imageVector = if (selected) tab.selectedIcon else tab.unselectedIcon,
                    contentDescription = tab.title,
                    tint = tint,
                    modifier = Modifier.size(21.dp)
                )
                Text(
                    text = tab.title,
                    color = tint,
                    fontSize = 10.sp,
                    fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium
                )
            }
        }
    }
}
