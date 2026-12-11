package com.velar.music.player

import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import androidx.core.content.ContextCompat
import androidx.glance.appwidget.updateAll
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import com.velar.music.data.ArtworkPaletteColors
import com.velar.music.data.ArtworkPaletteHelper
import com.velar.music.data.CatalogRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.model.RepeatMode
import com.velar.music.model.Song
import com.velar.music.widget.VelarGlanceWidget
import com.velar.music.widget.WidgetSnapshotStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.File
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

class PlayerController(
    private val context: Context,
    private val catalogRepository: CatalogRepository,
    private val offlineRepository: OfflineRepository,
    private val widgetSnapshotStore: WidgetSnapshotStore
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private var controllerFuture: ListenableFuture<MediaController>? = null
    private var mediaController: MediaController? = null

    private val _currentSong = MutableStateFlow<Song?>(null)
    val currentSong: StateFlow<Song?> = _currentSong.asStateFlow()

    private val _queue = MutableStateFlow<List<Song>>(emptyList())
    val queue: StateFlow<List<Song>> = _queue.asStateFlow()

    private val _originalQueue = MutableStateFlow<List<Song>>(emptyList())

    private val _currentIndex = MutableStateFlow(0)
    val currentIndex: StateFlow<Int> = _currentIndex.asStateFlow()

    private val _isPlaying = MutableStateFlow(false)
    val isPlaying: StateFlow<Boolean> = _isPlaying.asStateFlow()

    private val _isBuffering = MutableStateFlow(false)
    val isBuffering: StateFlow<Boolean> = _isBuffering.asStateFlow()

    private val _currentTime = MutableStateFlow(0.0)
    val currentTime: StateFlow<Double> = _currentTime.asStateFlow()

    private val _duration = MutableStateFlow(0.0)
    val duration: StateFlow<Double> = _duration.asStateFlow()

    private val _isShuffled = MutableStateFlow(false)
    val isShuffled: StateFlow<Boolean> = _isShuffled.asStateFlow()

    private val _repeatMode = MutableStateFlow(RepeatMode.OFF)
    val repeatMode: StateFlow<RepeatMode> = _repeatMode.asStateFlow()

    private val _paletteColors = MutableStateFlow(ArtworkPaletteColors())
    val paletteColors: StateFlow<ArtworkPaletteColors> = _paletteColors.asStateFlow()

    private val _artworkBitmap = MutableStateFlow<Bitmap?>(null)
    val artworkBitmap: StateFlow<Bitmap?> = _artworkBitmap.asStateFlow()

    private var currentCoverFilePath: String? = null
    private var progressJob: Job? = null
    private var paletteJob: Job? = null
    private var lastWidgetPushMillis: Long = 0L

    private val playerListener = object : Player.Listener {
        override fun onIsPlayingChanged(isPlaying: Boolean) {
            _isPlaying.value = isPlaying
            syncWidgetSnapshot(force = true)
        }

        override fun onPlaybackStateChanged(playbackState: Int) {
            _isBuffering.value = playbackState == Player.STATE_BUFFERING
            if (playbackState == Player.STATE_READY) {
                val controllerDuration = (mediaController?.duration ?: 0L).coerceAtLeast(0L) / 1000.0
                if (controllerDuration > 0.0) {
                    _duration.value = controllerDuration
                }
            }
            if (playbackState == Player.STATE_ENDED) {
                handleTrackEnded()
            }
        }
    }

    init {
        startProgressLoop()
    }

    private suspend fun ensureController(): MediaController {
        mediaController?.let { return it }
        return suspendCancellableCoroutine { cont ->
            val token = SessionToken(context, ComponentName(context, VelarPlaybackService::class.java))
            val future = controllerFuture ?: MediaController.Builder(context, token).buildAsync().also {
                controllerFuture = it
            }
            future.addListener({
                runCatching {
                    val controller = future.get()
                    mediaController = controller
                    controller.removeListener(playerListener)
                    controller.addListener(playerListener)
                    if (cont.isActive) cont.resume(controller)
                }.onFailure { err ->
                    controllerFuture = null
                    if (cont.isActive) cont.resumeWithException(err)
                }
            }, ContextCompat.getMainExecutor(context))
        }
    }

    fun playSong(song: Song, queue: List<Song>? = null) {
        scope.launch {
            val baseQueue = if (!queue.isNullOrEmpty()) queue else listOf(song)
            _originalQueue.value = baseQueue

            val effectiveQueue = if (_isShuffled.value && baseQueue.size > 1) {
                val rest = baseQueue.filter { it.id != song.id }.shuffled()
                listOf(song) + rest
            } else {
                baseQueue
            }

            _queue.value = effectiveQueue
            val idx = effectiveQueue.indexOfFirst { it.id == song.id }.coerceAtLeast(0)
            _currentIndex.value = idx
            startTrack(effectiveQueue[idx])
        }
    }

    fun playFromWidget(songId: String? = null) {
        scope.launch {
            val current = _currentSong.value
            if (songId == null || (current != null && current.id == songId)) {
                if (current != null) {
                    togglePlayPause()
                    return@launch
                }
            }

            if (catalogRepository.songs.value.isEmpty()) {
                catalogRepository.refresh()
            }

            val allSongs = catalogRepository.songs.value
            if (allSongs.isEmpty()) return@launch

            val targetId = songId ?: widgetSnapshotStore.readSnapshot()?.songId
            val target = allSongs.firstOrNull { it.id == targetId } ?: allSongs.first()
            playSong(target, allSongs)
        }
    }

    fun togglePlayPause() {
        scope.launch {
            val song = _currentSong.value
            if (song == null) {
                playFromWidget(null)
                return@launch
            }
            val controller = ensureController()
            if (controller.isPlaying) {
                controller.pause()
                _isPlaying.value = false
            } else {
                if (controller.mediaItemCount == 0) {
                    startTrack(song)
                } else {
                    controller.play()
                    _isPlaying.value = true
                }
            }
            syncWidgetSnapshot(force = true)
        }
    }

    fun nextTrack() {
        scope.launch {
            val list = _queue.value
            if (list.isEmpty()) {
                playFromWidget(null)
                return@launch
            }
            val nextIdx = _currentIndex.value + 1
            if (nextIdx < list.size) {
                _currentIndex.value = nextIdx
                startTrack(list[nextIdx])
            } else if (_repeatMode.value == RepeatMode.ALL) {
                _currentIndex.value = 0
                startTrack(list[0])
            }
        }
    }

    fun previousTrack() {
        scope.launch {
            val controller = mediaController
            if (controller != null && controller.currentPosition > 3_000L) {
                controller.seekTo(0L)
                _currentTime.value = 0.0
                syncWidgetSnapshot(force = true)
                return@launch
            }
            val list = _queue.value
            if (list.isEmpty()) return@launch
            val prevIdx = _currentIndex.value - 1
            if (prevIdx >= 0) {
                _currentIndex.value = prevIdx
                startTrack(list[prevIdx])
            } else if (_repeatMode.value == RepeatMode.ALL) {
                val wrap = list.lastIndex
                _currentIndex.value = wrap
                startTrack(list[wrap])
            } else {
                controller?.seekTo(0L)
                _currentTime.value = 0.0
            }
        }
    }

    fun seekTo(seconds: Double) {
        val clampedMs = (seconds.coerceAtLeast(0.0) * 1000.0).toLong()
        mediaController?.seekTo(clampedMs)
        _currentTime.value = seconds.coerceAtLeast(0.0)
        syncWidgetSnapshot(force = true)
    }

    fun toggleShuffle() {
        val next = !_isShuffled.value
        _isShuffled.value = next
        val current = _currentSong.value ?: return
        val base = _originalQueue.value.ifEmpty { _queue.value }
        if (next) {
            val rest = base.filter { it.id != current.id }.shuffled()
            _queue.value = listOf(current) + rest
            _currentIndex.value = 0
        } else {
            _queue.value = base
            _currentIndex.value = base.indexOfFirst { it.id == current.id }.coerceAtLeast(0)
        }
        syncWidgetSnapshot(force = true)
    }

    fun cycleRepeat() {
        _repeatMode.value = when (_repeatMode.value) {
            RepeatMode.OFF -> RepeatMode.ALL
            RepeatMode.ALL -> RepeatMode.ONE
            RepeatMode.ONE -> RepeatMode.OFF
        }
    }

    fun playNextInQueue(song: Song) {
        val list = _queue.value.toMutableList()
        if (list.isEmpty()) {
            playSong(song)
            return
        }
        val insertIdx = (_currentIndex.value + 1).coerceAtMost(list.size)
        val existingIdx = list.indexOfFirst { it.id == song.id }
        if (existingIdx != -1) {
            if (existingIdx == _currentIndex.value) return
            list.removeAt(existingIdx)
        }
        val safeIdx = (_currentIndex.value + 1).coerceAtMost(list.size)
        list.add(safeIdx, song)
        _queue.value = list
        syncWidgetSnapshot(force = true)
    }

    fun addToQueue(song: Song) {
        val list = _queue.value.toMutableList()
        if (list.isEmpty()) {
            playSong(song)
            return
        }
        if (list.none { it.id == song.id }) {
            list.add(song)
            _queue.value = list
            syncWidgetSnapshot(force = true)
        }
    }

    fun removeFromQueue(index: Int) {
        val list = _queue.value.toMutableList()
        if (index !in list.indices || index == _currentIndex.value) return
        list.removeAt(index)
        if (index < _currentIndex.value) {
            _currentIndex.value = (_currentIndex.value - 1).coerceAtLeast(0)
        }
        _queue.value = list
        syncWidgetSnapshot(force = true)
    }

    fun jumpToQueueIndex(index: Int) {
        val list = _queue.value
        if (index !in list.indices) return
        _currentIndex.value = index
        scope.launch {
            startTrack(list[index])
        }
    }

    fun stopAndClear() {
        mediaController?.stop()
        mediaController?.clearMediaItems()
        _currentSong.value = null
        _queue.value = emptyList()
        _originalQueue.value = emptyList()
        _currentIndex.value = 0
        _isPlaying.value = false
        _isBuffering.value = false
        _currentTime.value = 0.0
        _duration.value = 0.0
        _paletteColors.value = ArtworkPaletteColors()
        _artworkBitmap.value = null
        currentCoverFilePath = null
        widgetSnapshotStore.clear()
        refreshWidgets()
    }

    private suspend fun startTrack(song: Song) {
        _currentSong.value = song
        _currentTime.value = 0.0
        _duration.value = song.durationSeconds ?: 0.0
        _isBuffering.value = true

        val uri = offlineRepository.localAudioUri(song) ?: Uri.parse(song.audioUrl)
        val controller = ensureController()

        val metadata = MediaMetadata.Builder()
            .setTitle(song.title)
            .setArtist(song.artistDisplayName)
            .setAlbumTitle(song.albumDisplayTitle)
            .apply {
                song.resolvedCoverUrl?.let { setArtworkUri(Uri.parse(it)) }
            }
            .build()

        val mediaItem = MediaItem.Builder()
            .setMediaId(song.id)
            .setUri(uri)
            .setMediaMetadata(metadata)
            .build()

        controller.setMediaItem(mediaItem)
        controller.prepare()
        controller.play()
        _isPlaying.value = true

        extractArtworkAndPalette(song)
        syncWidgetSnapshot(force = true)

        scope.launch {
            catalogRepository.recordPlay(song)
        }
    }

    private fun extractArtworkAndPalette(song: Song) {
        paletteJob?.cancel()
        paletteJob = scope.launch {
            val url = song.resolvedCoverUrl
            if (url.isNullOrBlank()) {
                _artworkBitmap.value = null
                _paletteColors.value = ArtworkPaletteColors()
                currentCoverFilePath = null
                syncWidgetSnapshot(force = true)
                return@launch
            }
            val bitmap = ArtworkPaletteHelper.loadBitmap(context, url, 600)
            if (bitmap != null && _currentSong.value?.id == song.id) {
                _artworkBitmap.value = bitmap
                val colors = withContext(Dispatchers.Default) {
                    ArtworkPaletteHelper.extractPalette(bitmap)
                }
                _paletteColors.value = colors
                currentCoverFilePath = withContext(Dispatchers.IO) {
                    ArtworkPaletteHelper.saveWidgetCover(context, bitmap, song.id)
                }
                syncWidgetSnapshot(force = true)
            }
        }
    }

    private fun handleTrackEnded() {
        scope.launch {
            if (_repeatMode.value == RepeatMode.ONE) {
                mediaController?.seekTo(0L)
                mediaController?.play()
                return@launch
            }
            val list = _queue.value
            val nextIdx = _currentIndex.value + 1
            if (nextIdx < list.size) {
                _currentIndex.value = nextIdx
                startTrack(list[nextIdx])
            } else if (_repeatMode.value == RepeatMode.ALL && list.isNotEmpty()) {
                _currentIndex.value = 0
                startTrack(list[0])
            } else {
                _isPlaying.value = false
                _currentTime.value = 0.0
                syncWidgetSnapshot(force = true)
            }
        }
    }

    private fun startProgressLoop() {
        progressJob?.cancel()
        progressJob = scope.launch {
            while (isActive) {
                val controller = mediaController
                if (controller != null && _currentSong.value != null) {
                    val posSeconds = controller.currentPosition.coerceAtLeast(0L) / 1000.0
                    val durSeconds = controller.duration.coerceAtLeast(0L) / 1000.0
                    _currentTime.value = posSeconds
                    if (durSeconds > 0.0) {
                        _duration.value = durSeconds
                    }
                    if (controller.isPlaying && System.currentTimeMillis() - lastWidgetPushMillis > 12_000L) {
                        syncWidgetSnapshot(force = false)
                    }
                }
                delay(250L)
            }
        }
    }

    fun syncWidgetSnapshot(force: Boolean = false) {
        val now = System.currentTimeMillis()
        if (!force && now - lastWidgetPushMillis < 10_000L) return
        lastWidgetPushMillis = now

        val song = _currentSong.value
        val upNext = if (song != null && _queue.value.size > _currentIndex.value + 1) {
            _queue.value.drop(_currentIndex.value + 1)
        } else {
            emptyList()
        }
        val suggested = catalogRepository.songs.value.take(5)
        val validCover = currentCoverFilePath?.takeIf { File(it).exists() }

        widgetSnapshotStore.writeSnapshot(
            currentSong = song,
            isPlaying = _isPlaying.value,
            progressSeconds = _currentTime.value,
            durationSeconds = _duration.value,
            accentHex = _paletteColors.value.primaryHex,
            coverFilePath = validCover,
            upNextSongs = upNext,
            suggestedSongs = suggested
        )
        refreshWidgets()
    }

    private fun refreshWidgets() {
        scope.launch {
            runCatching {
                VelarGlanceWidget().updateAll(context)
            }
        }
    }
}
