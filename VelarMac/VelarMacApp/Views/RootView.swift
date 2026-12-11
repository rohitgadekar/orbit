import AppKit
import SwiftUI

enum SidebarDestination: Hashable {
    case home
    case songs
    case albums
    case artists
    case playlists
    case loved
    case offline
    case settings
    case playlist(Playlist)
}

struct RootView: View {
    @EnvironmentObject private var authService: AuthService
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var selection: SidebarDestination? = .home

    var body: some View {
        ZStack {
            if authService.isLoading && !authService.isAuthenticated {
                ZStack {
                    VelarTheme.obsidian.ignoresSafeArea()
                    VStack(spacing: 14) {
                        Image(systemName: "waveform.circle.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(VelarTheme.titanium)
                        Text("VELAR")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .tracking(5)
                            .foregroundStyle(.white)
                        ProgressView()
                            .controlSize(.small)
                            .tint(VelarTheme.titanium)
                    }
                }
            } else if authService.isAuthenticated {
                authenticatedWorkspace
                    .onAppear {
                        playerManager.syncIdleWidgetSuggestionIfNeeded()
                    }
                    .task(id: authService.userId) {
                        await catalogService.refresh()
                        playerManager.syncIdleWidgetSuggestionIfNeeded()
                    }
            } else {
                AuthView()
                    .background(VelarTheme.obsidian.ignoresSafeArea())
            }
        }
        .background(MacWindowChromeConfigurator())
    }

    private var authenticatedWorkspace: some View {
        ZStack {
            VStack(spacing: 0) {
                NavigationSplitView {
                    sidebarContent
                        .navigationSplitViewColumnWidth(min: 205, ideal: 230, max: 270)
                } detail: {
                    NavigationStack {
                        detailView
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(VelarTheme.obsidian.ignoresSafeArea())
                    }
                    .toolbarBackground(.hidden, for: .windowToolbar)
                }
                .toolbarBackground(.hidden, for: .windowToolbar)
                .toolbar(playerManager.isExpandedPlayerPresented ? .hidden : .automatic, for: .windowToolbar)
                .inspector(isPresented: $playerManager.isQueueDrawerPresented) {
                    QueueInspectorView()
                        .inspectorColumnWidth(min: 270, ideal: 310, max: 360)
                }

                if playerManager.currentSong != nil {
                    MacPlayerBar()
                }
            }

            if playerManager.isExpandedPlayerPresented {
                NowPlayingOverlayView()
                    .ignoresSafeArea(.all)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(50)
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.88), value: playerManager.isExpandedPlayerPresented)
    }

    private var sidebarContent: some View {
        List(selection: $selection) {
            Section("Discover") {
                Label("Home", systemImage: "house.fill")
                    .tag(SidebarDestination.home)
            }

            Section("Library") {
                Label("Songs", systemImage: "music.note")
                    .tag(SidebarDestination.songs)
                Label("Albums", systemImage: "square.stack.fill")
                    .tag(SidebarDestination.albums)
                Label("Artists", systemImage: "person.2.fill")
                    .tag(SidebarDestination.artists)
            }

            Section("Collection") {
                Label("Playlists", systemImage: "music.note.list")
                    .tag(SidebarDestination.playlists)
                Label("Loved", systemImage: "heart.fill")
                    .tag(SidebarDestination.loved)
                Label("Offline", systemImage: "arrow.down.circle.fill")
                    .tag(SidebarDestination.offline)
            }

            if !catalogService.playlists.isEmpty {
                Section("Your Playlists") {
                    ForEach(catalogService.playlists) { playlist in
                        Label(playlist.name, systemImage: "list.bullet")
                            .tag(SidebarDestination.playlist(playlist))
                    }
                }
            }

            Section("Account") {
                Label("Settings", systemImage: "gearshape.fill")
                    .tag(SidebarDestination.settings)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(
            MacSidebarVibrancy()
                .ignoresSafeArea()
        )
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection ?? .home {
        case .home:
            HomeView()
        case .songs:
            LibraryView(initialSection: .songs)
        case .albums:
            LibraryView(initialSection: .albums)
        case .artists:
            LibraryView(initialSection: .artists)
        case .playlists:
            PlaylistsView()
        case .loved:
            LovedView(initialFilter: .loved)
        case .offline:
            LovedView(initialFilter: .offline)
        case .settings:
            SettingsView()
        case .playlist(let playlist):
            PlaylistDetailView(playlist: playlist)
        }
    }
}

/// Native macOS desktop-wallpaper vibrancy behind the sidebar (matching Apple Music).
private struct MacSidebarVibrancy: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .sidebar
        nsView.blendingMode = .behindWindow
    }
}

/// Keeps the hidden titlebar transparent across normal, maximized, and full-bleed states
/// and clears the NSWindow fill so behind-window sidebar vibrancy samples the desktop.
private struct MacWindowChromeConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            apply(to: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            apply(to: nsView.window)
        }
    }

    private func apply(to window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.toolbar?.showsBaselineSeparator = false
    }
}
