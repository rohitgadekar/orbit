import SwiftUI

enum VelarTab: Hashable {
    case home
    case library
    case playlists
    case loved
    case profile
}

struct RootView: View {
    @EnvironmentObject private var authService: AuthService
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var selectedTab: VelarTab = .home

    var body: some View {
        ZStack {
            VelarTheme.obsidian.ignoresSafeArea()

            if authService.isLoading && !authService.isAuthenticated {
                VStack(spacing: 16) {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(VelarTheme.titanium)
                    Text("VELAR")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .tracking(5)
                        .foregroundStyle(.white)
                    ProgressView()
                        .tint(VelarTheme.titanium)
                }
            } else if authService.isAuthenticated {
                mainTabExperience
                    .onAppear {
                        playerManager.syncIdleWidgetSuggestionIfNeeded()
                    }
                    .task(id: authService.userId) {
                        await catalogService.refresh()
                        playerManager.syncIdleWidgetSuggestionIfNeeded()
                    }
            } else {
                AuthView()
            }
        }
    }

    @ViewBuilder
    private var mainTabExperience: some View {
        if #available(iOS 26.1, *) {
            baseTabView
                .tabViewBottomAccessory(isEnabled: playerManager.currentSong != nil) {
                    MiniPlayerAccessoryBar()
                }
                .tabBarMinimizeBehavior(.onScrollDown)
                .fullScreenCover(isPresented: $playerManager.isNowPlayingPresented) {
                    NowPlayingView()
                }
        } else if #available(iOS 26.0, *) {
            baseTabView
                .tabViewBottomAccessory {
                    if playerManager.currentSong != nil {
                        MiniPlayerAccessoryBar()
                    }
                }
                .tabBarMinimizeBehavior(.onScrollDown)
                .fullScreenCover(isPresented: $playerManager.isNowPlayingPresented) {
                    NowPlayingView()
                }
        } else {
            baseTabView
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if playerManager.currentSong != nil {
                        MiniPlayerFallbackBar()
                            .padding(.bottom, 54)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .fullScreenCover(isPresented: $playerManager.isNowPlayingPresented) {
                    NowPlayingView()
                }
        }
    }

    private var baseTabView: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Home", systemImage: "house.fill")
            }
            .tag(VelarTab.home)

            NavigationStack {
                LibraryView()
            }
            .tabItem {
                Label("Library", systemImage: "square.grid.2x2.fill")
            }
            .tag(VelarTab.library)

            NavigationStack {
                PlaylistsView()
            }
            .tabItem {
                Label("Playlists", systemImage: "music.note.list")
            }
            .tag(VelarTab.playlists)

            NavigationStack {
                LovedView()
            }
            .tabItem {
                Label("Loved", systemImage: "heart.fill")
            }
            .tag(VelarTab.loved)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person.crop.circle.fill")
            }
            .tag(VelarTab.profile)
        }
    }
}
