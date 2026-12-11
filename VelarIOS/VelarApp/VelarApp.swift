import SwiftUI

@main
struct VelarApp: App {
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

        configureGlobalAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(authService)
                .environmentObject(catalogService)
                .environmentObject(offlineManager)
                .environmentObject(lyricsService)
                .environmentObject(playerManager)
                .environmentObject(playerManager.clock)
                .preferredColorScheme(.dark)
                .tint(VelarTheme.titanium)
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
    }

    private func configureGlobalAppearance() {
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithDefaultBackground()
        tabAppearance.backgroundColor = UIColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 0.92)
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithDefaultBackground()
        navAppearance.backgroundColor = UIColor(red: 0.03, green: 0.03, blue: 0.03, alpha: 0.88)
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
    }
}
