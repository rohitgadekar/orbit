package com.velar.music

import android.app.Application
import com.velar.music.data.AuthRepository
import com.velar.music.data.CatalogRepository
import com.velar.music.data.LyricsRepository
import com.velar.music.data.OfflineRepository
import com.velar.music.player.PlayerController
import com.velar.music.widget.WidgetSnapshotStore

class AppContainer(application: Application) {
    val authRepository = AuthRepository(application)
    val catalogRepository = CatalogRepository(application, authRepository)
    val offlineRepository = OfflineRepository(application)
    val lyricsRepository = LyricsRepository(application)
    val widgetSnapshotStore = WidgetSnapshotStore(application)
    val playerController = PlayerController(
        context = application,
        catalogRepository = catalogRepository,
        offlineRepository = offlineRepository,
        widgetSnapshotStore = widgetSnapshotStore
    )
}

class VelarApplication : Application() {
    lateinit var container: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        container = AppContainer(this)
    }
}
