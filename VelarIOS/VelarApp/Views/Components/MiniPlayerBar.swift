import SwiftUI

/// Native iOS 26 Liquid Glass TabView bottom accessory modeled cleanly after Tidal's mini player
@available(iOS 26.0, *)
struct MiniPlayerAccessoryBar: View {
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    private var isInline: Bool {
        placement == .inline
    }

    var body: some View {
        if let song = playerManager.currentSong {
            let isFav = catalogService.favouriteIds.contains(song.id)

            HStack(spacing: isInline ? 8 : 10) {
                CoverImageView(
                    url: song.resolvedCoverURL,
                    title: song.title,
                    cornerRadius: isInline ? 6 : 8,
                    maxPixelSize: 120
                )
                .frame(width: isInline ? 28 : 34, height: isInline ? 28 : 34)
                .overlay(
                    RoundedRectangle(cornerRadius: isInline ? 6 : 8, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.75)
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(song.title)
                        .font(.system(size: isInline ? 12 : 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(song.artistDisplayName)
                        .font(.system(size: isInline ? 10 : 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: isInline ? 4 : 6) {
                    if !isInline {
                        Button {
                            let impact = UIImpactFeedbackGenerator(style: .soft)
                            impact.impactOccurred()
                            Task { await catalogService.toggleFavourite(songId: song.id) }
                        } label: {
                            Image(systemName: isFav ? "heart.fill" : "heart")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(isFav ? VelarTheme.lovedRed : .white.opacity(0.75))
                                .frame(width: 30, height: 32)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        let impact = UIImpactFeedbackGenerator(style: .medium)
                        impact.impactOccurred()
                        playerManager.togglePlayPause()
                    } label: {
                        Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: isInline ? 14 : 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 32)
                    }
                    .buttonStyle(.plain)

                    if !isInline {
                        Button {
                            let impact = UIImpactFeedbackGenerator(style: .light)
                            impact.impactOccurred()
                            playerManager.nextTrack()
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.85))
                                .frame(width: 28, height: 32)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, isInline ? 10 : 14)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .onTapGesture {
                playerManager.isNowPlayingPresented = true
            }
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        if value.translation.width < -35 {
                            playerManager.nextTrack()
                        } else if value.translation.width > 35 {
                            playerManager.previousTrack()
                        } else if value.translation.height < -25 {
                            playerManager.isNowPlayingPresented = true
                        }
                    }
            )
        }
    }
}

/// iOS 17 / 18 Fallback Mini Player (Tidal rounded-square style)
struct MiniPlayerFallbackBar: View {
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        if let song = playerManager.currentSong {
            let isFav = catalogService.favouriteIds.contains(song.id)

            HStack(spacing: 11) {
                CoverImageView(
                    url: song.resolvedCoverURL,
                    title: song.title,
                    cornerRadius: 8,
                    maxPixelSize: 120
                )
                .frame(width: 38, height: 38)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.75)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(song.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(song.artistDisplayName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Button {
                        Task { await catalogService.toggleFavourite(songId: song.id) }
                    } label: {
                        Image(systemName: isFav ? "heart.fill" : "heart")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(isFav ? VelarTheme.lovedRed : .white.opacity(0.75))
                            .frame(width: 32, height: 34)
                    }
                    .buttonStyle(.plain)

                    Button {
                        playerManager.togglePlayPause()
                    } label: {
                        Image(systemName: playerManager.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 34)
                    }
                    .buttonStyle(.plain)

                    Button {
                        playerManager.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 30, height: 34)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
            .shadow(color: .black.opacity(0.42), radius: 16, y: 6)
            .padding(.horizontal, 14)
            .contentShape(Rectangle())
            .onTapGesture {
                playerManager.isNowPlayingPresented = true
            }
        }
    }
}
