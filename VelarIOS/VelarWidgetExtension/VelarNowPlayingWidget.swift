import AppIntents
import SwiftUI
import WidgetKit

struct VelarTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetPlaybackSnapshot
}

struct VelarTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> VelarTimelineEntry {
        VelarTimelineEntry(
            date: Date(),
            snapshot: WidgetPlaybackSnapshot(
                songId: "preview",
                title: "Midnight City",
                artist: "M83",
                album: "Hurry Up, We're Dreaming",
                isPlaying: true,
                progress: 82,
                duration: 243,
                accentHex: "#3B82F6",
                formatBadge: "24-BIT FLAC",
                coverFileName: nil,
                updatedAt: Date(),
                upNext: []
            )
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (VelarTimelineEntry) -> Void) {
        let snapshot = WidgetSharedStore.loadSnapshot()
        completion(VelarTimelineEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VelarTimelineEntry>) -> Void) {
        let snapshot = WidgetSharedStore.loadSnapshot()
        let now = Date()
        var entries: [VelarTimelineEntry] = [VelarTimelineEntry(date: now, snapshot: snapshot)]

        if snapshot.isPlaying && snapshot.duration > snapshot.progress {
            let endDate = snapshot.estimatedEndDate
            if endDate > now {
                var finishedSnapshot = snapshot
                finishedSnapshot.progress = snapshot.duration
                finishedSnapshot.isPlaying = false
                finishedSnapshot.updatedAt = endDate
                entries.append(VelarTimelineEntry(date: endDate, snapshot: finishedSnapshot))
            }
        }

        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: now) ?? now.addingTimeInterval(900)
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

struct VelarNowPlayingWidget: Widget {
    let kind: String = "VelarNowPlayingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VelarTimelineProvider()) { entry in
            VelarWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) {
                    WidgetBackdropView(snapshot: entry.snapshot)
                }
        }
        .configurationDisplayName("Velar Now Playing")
        .description("Live playback progress, track info, and controls right on your Home or Lock Screen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryRectangular,
            .accessoryCircular,
        ])
    }
}

private struct WidgetBackdropView: View {
    let snapshot: WidgetPlaybackSnapshot

    var body: some View {
        ZStack {
            VelarTheme.obsidian
            if let img = WidgetSharedStore.loadCoverImage(fileName: snapshot.coverFileName) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 34)
                    .saturation(1.4)
                    .opacity(0.45)
            }
            LinearGradient(
                colors: [
                    Color(hex: snapshot.accentHex).opacity(0.30),
                    Color.black.opacity(0.78),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

private struct VelarWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VelarTimelineEntry

    private var snapshot: WidgetPlaybackSnapshot { entry.snapshot }

    private var progressFraction: Double {
        guard snapshot.duration > 0 else { return 0 }
        return min(1.0, max(0.0, snapshot.effectiveProgress / snapshot.duration))
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .systemLarge:
                largeView
            case .accessoryRectangular:
                lockScreenRectangular
            case .accessoryCircular:
                lockScreenCircular
            default:
                mediumView
            }
        }
        .widgetURL(URL(string: "velar://now-playing"))
    }

    // MARK: - Small Home Screen Widget

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                WidgetCoverArt(fileName: snapshot.coverFileName, cornerRadius: 12)
                    .frame(width: 54, height: 54)

                Spacer()

                Button(intent: TogglePlaybackIntent()) {
                    Image(systemName: snapshot.isPlaying ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(VelarTheme.obsidian)
                        .frame(width: 34, height: 34)
                        .background(VelarTheme.titanium, in: Circle())
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(snapshot.artist)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)

                if snapshot.songId != nil && snapshot.duration > 0 {
                    widgetProgressTrack(showTimestamps: false)
                        .padding(.top, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Medium Home Screen Widget

    private var mediumView: some View {
        HStack(alignment: .center, spacing: 14) {
            WidgetCoverArt(fileName: snapshot.coverFileName, cornerRadius: 16)
                .frame(width: 112, height: 112)

            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(snapshot.artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.74))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if snapshot.songId != nil && snapshot.duration > 0 {
                    widgetProgressTrack(showTimestamps: true)
                }

                Spacer(minLength: 6)

                HStack(alignment: .center, spacing: 0) {
                    Button(intent: PreviousTrackIntent()) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(intent: TogglePlaybackIntent()) {
                        Image(systemName: snapshot.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(VelarTheme.obsidian)
                            .frame(width: 38, height: 38)
                            .background(VelarTheme.titanium, in: Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(intent: NextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white.opacity(0.92))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 6)
            }
            .frame(height: 112)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Large Home Screen Widget (Now Playing + Up Next)

    private var largeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            mediumView

            Divider()
                .overlay(Color.white.opacity(0.14))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(snapshot.isPlaying ? "UP NEXT" : "SUGGESTED FOR YOU")
                        .font(.system(size: 10, weight: .black))
                        .tracking(1.6)
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                }

                if snapshot.upNext.isEmpty {
                    Text("Open Velar to play curated 24-bit studio mixes and recent tracks.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                        .padding(.top, 8)
                } else {
                    VStack(spacing: 6) {
                        ForEach(Array(snapshot.upNext.prefix(4).enumerated()), id: \.element.id) { idx, item in
                            Button(intent: PlaySpecificSongIntent(songId: item.id)) {
                                HStack(alignment: .center, spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(Color.white.opacity(0.08))
                                            .frame(width: 28, height: 28)
                                        Text("\(idx + 1)")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.75))
                                    }

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(item.title)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Text(item.artist)
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.65))
                                            .lineLimit(1)
                                    }

                                    Spacer(minLength: 8)

                                    Image(systemName: "play.fill")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.5))
                                        .frame(width: 22, height: 22)
                                }
                                .padding(.vertical, 3)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Lock Screen Widgets

    private var lockScreenRectangular: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: snapshot.isPlaying ? "waveform" : "pause.fill")
                    .font(.caption2.weight(.bold))
                Text(snapshot.title)
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
            }
            Text(snapshot.artist)
                .font(.caption2)
                .opacity(0.8)
                .lineLimit(1)

            if snapshot.isPlaying && snapshot.duration > 0 {
                ProgressView(
                    timerInterval: snapshot.timerInterval,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .tint(.white)
            } else {
                ProgressView(value: progressFraction)
                    .tint(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var lockScreenCircular: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: snapshot.isPlaying ? "waveform" : "play.fill")
                .font(.title3.weight(.bold))
        }
    }

    // MARK: - Live Widget Timeline Progress

    @ViewBuilder
    private func widgetProgressTrack(showTimestamps: Bool) -> some View {
        VStack(spacing: 3) {
            if snapshot.isPlaying {
                ProgressView(
                    timerInterval: snapshot.timerInterval,
                    countsDown: false,
                    label: { EmptyView() },
                    currentValueLabel: { EmptyView() }
                )
                .labelsHidden()
                .progressViewStyle(.linear)
                .tint(VelarTheme.titanium)
            } else {
                ProgressView(value: progressFraction)
                    .progressViewStyle(.linear)
                    .tint(VelarTheme.titanium.opacity(0.7))
            }

            if showTimestamps {
                HStack {
                    if snapshot.isPlaying {
                        Text(snapshot.estimatedStartDate, style: .timer)
                            .monospacedDigit()
                    } else {
                        Text(formatPlaybackTime(snapshot.effectiveProgress))
                    }
                    Spacer()
                    Text(formatPlaybackTime(snapshot.duration))
                }
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.65))
            }
        }
    }
}

private struct WidgetCoverArt: View {
    let fileName: String?
    var cornerRadius: CGFloat = 12

    var body: some View {
        Color.clear
            .overlay {
                if let img = WidgetSharedStore.loadCoverImage(fileName: fileName) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [Color(hex: "#27272A"), Color(hex: "#121214")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "waveform.circle.fill")
                            .font(.title2)
                            .foregroundStyle(VelarTheme.titanium.opacity(0.75))
                    }
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 1)
            )
    }
}
