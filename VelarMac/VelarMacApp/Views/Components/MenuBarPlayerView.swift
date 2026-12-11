import SwiftUI

struct MenuBarPlayerView: View {
    @EnvironmentObject private var authService: AuthService
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager
    @EnvironmentObject private var clock: PlaybackClock
    @Environment(\.openWindow) private var openWindow

    private var activeSong: Song? {
        playerManager.currentSong ?? catalogService.recentlyPlayed.first ?? catalogService.songs.first
    }

    private var totalDuration: Double {
        let d = playerManager.duration > 0 ? playerManager.duration : (activeSong?.durationSeconds ?? 0)
        return max(1, d)
    }

    var body: some View {
        VStack(spacing: 14) {
            if let song = activeSong {
                HStack(spacing: 12) {
                    CoverImageView(url: song.resolvedCoverURL, title: song.title, cornerRadius: 10, maxPixelSize: 160)
                        .frame(width: 56, height: 56)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(song.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(song.artistDisplayName)
                            .font(.caption)
                            .foregroundStyle(VelarTheme.muted)
                            .lineLimit(1)
                        Text(playerManager.currentSong != nil
                             ? (playerManager.currentAudioFormatLabel.isEmpty ? song.audioFormatBadge : playerManager.currentAudioFormatLabel)
                             : "Last Played")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(VelarTheme.titanium.opacity(0.75))
                    }

                    Spacer()
                }

                if playerManager.currentSong != nil {
                    MacScrubberBar(totalDuration: totalDuration) { target in
                        playerManager.seek(to: target)
                    }
                }

                HStack(spacing: 24) {
                    Button {
                        playerManager.previousTrack()
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.body)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        if playerManager.currentSong == nil {
                            playerManager.play(song: song, queue: catalogService.songs)
                        } else {
                            playerManager.togglePlayPause()
                        }
                    } label: {
                        Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(VelarTheme.obsidian)
                            .frame(width: 38, height: 38)
                            .background(VelarTheme.titanium, in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        playerManager.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.body)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text(authService.isAuthenticated ? "No tracks loaded yet" : "Sign in inside Velar to play")
                    .font(.caption)
                    .foregroundStyle(VelarTheme.muted)
                    .padding(.vertical, 12)
            }

            Divider().overlay(VelarTheme.subtleBorder)

            Button {
                NSApplication.shared.activate(ignoringOtherApps: true)
            } label: {
                HStack {
                    Text("Open Velar Window")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    Image(systemName: "macwindow")
                        .font(.caption)
                }
                .foregroundStyle(.white.opacity(0.9))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(width: 290)
        .background(VelarTheme.surface)
    }
}
