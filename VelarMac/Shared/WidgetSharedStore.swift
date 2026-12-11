import AppKit
import Foundation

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
    public static let appGroupId = "group.com.velar.music.mac"
    public static let darwinCommandNotificationName = "com.velar.music.mac.widgetCommand" as CFString

    private static let snapshotKey = "velar.mac.widget.playbackSnapshot.v1"
    private static let pendingCommandKey = "velar.mac.widget.pendingCommand.v1"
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

        if let fileURL = containerURL?.appendingPathComponent(snapshotFileName) {
            try? data.write(to: fileURL, options: .atomic)
        }
        defaults.set(data, forKey: snapshotKey)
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
    public static func saveCoverImage(_ image: NSImage, forKey key: String) -> String? {
        guard let dir = coversDirectoryURL else { return nil }
        let safeKey = key.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
        let fileName = "\(safeKey).jpg"
        let url = dir.appendingPathComponent(fileName)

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
        let scale = min(1.0, maxDimension / max(1, max(image.size.width, image.size.height)))
        let targetW = max(1, Int((image.size.width * scale).rounded()))
        let targetH = max(1, Int((image.size.height * scale).rounded()))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: targetW,
            pixelsHigh: targetH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ),
        let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        image.draw(in: NSRect(x: 0, y: 0, width: targetW, height: targetH))
        NSGraphicsContext.restoreGraphicsState()

        guard let jpegData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) else {
            return nil
        }
        try? jpegData.write(to: url, options: .atomic)
        return fileName
    }

    public static func loadCoverImage(fileName: String?) -> NSImage? {
        guard let fileName, let dir = coversDirectoryURL else { return nil }
        let url = dir.appendingPathComponent(fileName)
        return NSImage(contentsOf: url)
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
