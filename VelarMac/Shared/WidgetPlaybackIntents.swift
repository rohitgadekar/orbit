import AppIntents
import Foundation
import WidgetKit

@available(macOS 14.0, *)
public struct TogglePlaybackIntent: AppIntent {
    public static var title: LocalizedStringResource = "Play or Pause"
    public static var description = IntentDescription("Toggle playback of the current track in Velar.")
    public static var openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        var snapshot = WidgetSharedStore.loadSnapshot()
        snapshot.progress = snapshot.effectiveProgress
        snapshot.isPlaying.toggle()
        snapshot.updatedAt = Date()
        WidgetSharedStore.saveSnapshot(snapshot)

        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .togglePlayPause, songId: snapshot.songId))
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarMacNowPlayingWidget")
        return .result()
    }
}

@available(macOS 14.0, *)
public struct NextTrackIntent: AppIntent {
    public static var title: LocalizedStringResource = "Next Track"
    public static var description = IntentDescription("Skip to the next song in Velar.")
    public static var openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .nextTrack))
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarMacNowPlayingWidget")
        return .result()
    }
}

@available(macOS 14.0, *)
public struct PreviousTrackIntent: AppIntent {
    public static var title: LocalizedStringResource = "Previous Track"
    public static var description = IntentDescription("Go back to the previous song in Velar.")
    public static var openAppWhenRun: Bool = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .previousTrack))
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarMacNowPlayingWidget")
        return .result()
    }
}

@available(macOS 14.0, *)
public struct PlaySpecificSongIntent: AppIntent {
    public static var title: LocalizedStringResource = "Play Track"
    public static var description = IntentDescription("Play a specific track from your Velar widget.")
    public static var openAppWhenRun: Bool = false

    @Parameter(title: "Song ID")
    public var songId: String

    public init() {}

    public init(songId: String) {
        self.songId = songId
    }

    @MainActor
    public func perform() async throws -> some IntentResult {
        WidgetSharedStore.enqueueCommand(WidgetCommand(type: .playSong, songId: songId))
        WidgetCenter.shared.reloadTimelines(ofKind: "VelarMacNowPlayingWidget")
        return .result()
    }
}
