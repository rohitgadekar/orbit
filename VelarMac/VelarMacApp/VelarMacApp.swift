import SwiftUI

@main
struct VelarMacApp: App {
    @StateObject private var authService: AuthService
    @StateObject private var catalogService: CatalogService
    @StateObject private var offlineManager: OfflineManager
    @StateObject private var lyricsService: LyricsService
    @StateObject private var playerManager: AudioPlayerManager

    @Environment(\.scenePhase) private var scenePhase

    init() {
        let auth = AuthService()
        let catalog = CatalogService(authService: auth)
        let offline = OfflineManager()
        let lyrics = LyricsService()
        let player = AudioPlayerManager(catalogService: catalog, offlineManager: offline)

        _authService = StateObject(wrappedValue: auth)
        _catalogService = StateObject(wrappedValue: catalog)
        _offlineManager = StateObject(wrappedValue: offline)
        _lyricsService = StateObject(wrappedValue: lyrics)
        _playerManager = StateObject(wrappedValue: player)
    }

    var body: some Scene {
        WindowGroup("Velar") {
            RootView()
                .environmentObject(authService)
                .environmentObject(catalogService)
                .environmentObject(offlineManager)
                .environmentObject(lyricsService)
                .environmentObject(playerManager)
                .environmentObject(playerManager.clock)
                .preferredColorScheme(.dark)
                .tint(VelarTheme.titanium)
                .frame(minWidth: 880, minHeight: 600)
                .onOpenURL { url in
                    playerManager.handleDeepLink(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        playerManager.processPendingWidgetCommands()
                    } else if newPhase == .background || newPhase == .inactive {
                        playerManager.syncWidgetSnapshot(reloadTimeline: true)
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1180, height: 780)
        .commands {
            CommandMenu("Playback") {
                Button(playerManager.isPlaying ? "Pause" : "Play") {
                    playerManager.togglePlayPause()
                }
                .keyboardShortcut("p", modifiers: .command)

                Button("Next Track") {
                    playerManager.nextTrack()
                }
                .keyboardShortcut(.rightArrow, modifiers: .command)

                Button("Previous Track") {
                    playerManager.previousTrack()
                }
                .keyboardShortcut(.leftArrow, modifiers: .command)

                Divider()

                Button(playerManager.showLyricsInExpanded ? "Hide Lyrics" : "Show Lyrics") {
                    if !playerManager.isExpandedPlayerPresented {
                        playerManager.isExpandedPlayerPresented = true
                    }
                    playerManager.showLyricsInExpanded.toggle()
                }
                .keyboardShortcut("l", modifiers: .command)

                Button(playerManager.isQueueDrawerPresented ? "Hide Playing Queue" : "Show Playing Queue") {
                    playerManager.isQueueDrawerPresented.toggle()
                }
                .keyboardShortcut("u", modifiers: .command)

                Divider()

                Button("Increase Volume") {
                    playerManager.adjustVolume(by: 0.1)
                }
                .keyboardShortcut(.upArrow, modifiers: .command)

                Button("Decrease Volume") {
                    playerManager.adjustVolume(by: -0.1)
                }
                .keyboardShortcut(.downArrow, modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarPlayerView()
                .environmentObject(authService)
                .environmentObject(catalogService)
                .environmentObject(playerManager)
                .environmentObject(playerManager.clock)
                .preferredColorScheme(.dark)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: playerManager.isPlaying ? "waveform" : "play.circle.fill")
                if let song = playerManager.currentSong, playerManager.isPlaying {
                    Text(song.title)
                        .lineLimit(1)
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
