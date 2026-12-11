import Foundation
import UIKit

public enum WidgetCommandType: String, Codable, Sendable {
    case togglePlayPause
    case nextTrack
    case previousTrack
    case playSong
}

public struct WidgetCommand: Codable, Sendable {
    public let type: WidgetCommandType
    public let songId: String?
    public let timestamp: Date

    public init(type: WidgetCommandType, songId: String? = nil, timestamp: Date = Date()) {
        self.type = type
        self.songId = songId
        self.timestamp = timestamp
    }
}

public enum WidgetSharedStore {
    public static let appGroupId = "group.com.velar.music"
    public static let darwinCommandNotificationName = "com.velar.music.widgetCommand" as CFString

    private static let snapshotKey = "velar.widget.playbackSnapshot.v1"
    private static let pendingCommandKey = "velar.widget.pendingCommand.v1"
    private static let snapshotFileName = "playback_snapshot.json"
    private static let commandFileName = "pending_command.json"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupId) ?? .standard
    }

    public static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId)
    }

    public static var coversDirectoryURL: URL? {
        guard let base = containerURL else { return nil }
        let dir = base.appendingPathComponent("WidgetCovers", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    public static func saveSnapshot(_ snapshot: WidgetPlaybackSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        // Primary: File inside App Group container (avoids CFPrefs Simulator/cross-process caching issues)
        if let fileURL = containerURL?.appendingPathComponent(snapshotFileName) {
            try? data.write(to: fileURL, options: .atomic)
        }

        // Secondary fallback: UserDefaults suite
        defaults.set(data, forKey: snapshotKey)
        defaults.synchronize()
    }

    public static func loadSnapshot() -> WidgetPlaybackSnapshot {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let fileURL = containerURL?.appendingPathComponent(snapshotFileName),
           let data = try? Data(contentsOf: fileURL),
           let snapshot = try? decoder.decode(WidgetPlaybackSnapshot.self, from: data) {
            return snapshot
        }

        if let data = defaults.data(forKey: snapshotKey),
           let snapshot = try? decoder.decode(WidgetPlaybackSnapshot.self, from: data) {
            return snapshot
        }

        return .empty
    }

    @discardableResult
    public static func saveCoverImage(_ image: UIImage, forKey key: String) -> String? {
        guard let dir = coversDirectoryURL else { return nil }
        let safeKey = key.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
        let fileName = "\(safeKey).jpg"
        let url = dir.appendingPathComponent(fileName)

        // Keep WidgetCovers folder clean (retain most recent 6 images)
        if let existing = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ), existing.count > 6 {
            let sorted = existing.sorted { a, b in
                let d1 = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let d2 = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return d1 < d2
            }
            for oldURL in sorted.dropLast(5) {
                try? FileManager.default.removeItem(at: oldURL)
            }
        }

        let maxDimension: CGFloat = 300
        let scale = min(1.0, maxDimension / max(image.size.width, image.size.height))
        let targetSize = CGSize(
            width: max(1, image.size.width * scale),
            height: max(1, image.size.height * scale)
        )

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }

        guard let jpegData = resized.jpegData(compressionQuality: 0.85) else { return nil }
        try? jpegData.write(to: url, options: .atomic)
        return fileName
    }

    public static func loadCoverImage(fileName: String?) -> UIImage? {
        guard let fileName, let dir = coversDirectoryURL else { return nil }
        let url = dir.appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    public static func enqueueCommand(_ command: WidgetCommand) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(command) else { return }

        if let fileURL = containerURL?.appendingPathComponent(commandFileName) {
            try? data.write(to: fileURL, options: .atomic)
        }
        defaults.set(data, forKey: pendingCommandKey)
        postDarwinNotification()
    }

    public static func consumePendingCommand() -> WidgetCommand? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let fileURL = containerURL?.appendingPathComponent(commandFileName),
           let data = try? Data(contentsOf: fileURL),
           let cmd = try? decoder.decode(WidgetCommand.self, from: data) {
            try? FileManager.default.removeItem(at: fileURL)
            defaults.removeObject(forKey: pendingCommandKey)
            return cmd
        }

        if let data = defaults.data(forKey: pendingCommandKey),
           let cmd = try? decoder.decode(WidgetCommand.self, from: data) {
            defaults.removeObject(forKey: pendingCommandKey)
            return cmd
        }
        return nil
    }

    public static func postDarwinNotification() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            center,
            CFNotificationName(darwinCommandNotificationName),
            nil,
            nil,
            true
        )
    }
}
