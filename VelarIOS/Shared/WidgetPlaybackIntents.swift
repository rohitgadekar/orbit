import AppIntents
import Foundation
import WidgetKit

@available(iOS 17.0, *)
public struct TogglePlaybackIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Play or Pause"
    public static var description = IntentDescription("Toggle playback of the current track in Velar.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        var snapshot = WidgetSharedStore.loadSnapshot()
        snapshot.progress = snapshot.effectiveProgress
        snapshot.isPlaying.toggle()
        snapshot.updatedAt = Date()
        WidgetSharedStore.saveSnapshot(snapshot)

        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .togglePlayPause, songId: snapshot.songId))
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarNowPlayingWidget")
        return .result()
    }
}

@available(iOS 17.0, *)
public struct NextTrackIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Next Track"
    public static var description = IntentDescription("Skip to the next song in Velar.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .nextTrack))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

@available(iOS 17.0, *)
public struct PreviousTrackIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Previous Track"
    public static var description = IntentDescription("Go back to the previous song in Velar.")

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .previousTrack))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

@available(iOS 17.0, *)
public struct PlaySpecificSongIntent: AudioPlaybackIntent {
    public static var title: LocalizedStringResource = "Play Track"
    public static var description = IntentDescription("Play a specific track from your Velar widget.")

    @Parameter(title: "Song ID")
    public var songId: String

    public init() {}

    public init(songId: String) {
        self.songId = songId
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .playSong, songId: songId))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
