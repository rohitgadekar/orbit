import Foundation

public struct UserProfile: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var displayName: String?
    public var avatarUrl: String?
    public var role: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case avatarUrl = "avatar_url"
        case role
    }

    public init(id: String, displayName: String? = nil, avatarUrl: String? = nil, role: String? = nil) {
        self.id = id
        self.displayName = displayName
        self.avatarUrl = avatarUrl
        self.role = role
    }

    public var isAdmin: Bool {
        role?.lowercased() == "admin"
    }
}

public struct Artist: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public var imageUrl: String?
    public var bio: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case imageUrl = "image_url"
        case bio
    }

    public init(id: String, name: String, imageUrl: String? = nil, bio: String? = nil) {
        self.id = id
        self.name = name
        self.imageUrl = imageUrl
        self.bio = bio
    }
}

public struct Album: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public var artistId: String?
    public var coverUrl: String?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case artistId = "artist_id"
        case coverUrl = "cover_url"
    }

    public init(id: String, title: String, artistId: String? = nil, coverUrl: String? = nil) {
        self.id = id
        self.title = title
        self.artistId = artistId
        self.coverUrl = coverUrl
    }
}

public struct Song: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let artistId: String
    public var albumId: String?
    public let audioUrl: String
    public var coverUrl: String?
    public var durationSeconds: Double?
    public var playCount: Int
    public let createdAt: String
    public var artist: Artist?
    public var album: Album?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case artistId = "artist_id"
        case albumId = "album_id"
        case audioUrl = "audio_url"
        case coverUrl = "cover_url"
        case durationSeconds = "duration_seconds"
        case playCount = "play_count"
        case createdAt = "created_at"
        case artist
        case album
    }

    public init(
        id: String,
        title: String,
        artistId: String,
        albumId: String? = nil,
        audioUrl: String,
        coverUrl: String? = nil,
        durationSeconds: Double? = nil,
        playCount: Int = 0,
        createdAt: String = "",
        artist: Artist? = nil,
        album: Album? = nil
    ) {
        self.id = id
        self.title = title
        self.artistId = artistId
        self.albumId = albumId
        self.audioUrl = audioUrl
        self.coverUrl = coverUrl
        self.durationSeconds = durationSeconds
        self.playCount = playCount
        self.createdAt = createdAt
        self.artist = artist
        self.album = album
    }

    public var resolvedCoverURL: URL? {
        let candidate = coverUrl ?? album?.coverUrl ?? artist?.imageUrl
        guard let candidate, !candidate.isEmpty else { return nil }
        return URL(string: candidate)
    }

    public var artistDisplayName: String {
        artist?.name ?? "Unknown Artist"
    }

    public var albumDisplayTitle: String {
        album?.title ?? "Velar Studio Catalog"
    }

    public var audioFormatBadge: String {
        let lower = audioUrl.lowercased()
        if lower.contains(".flac") || lower.contains("/flac") { return "FLAC 24-BIT" }
        if lower.contains(".wav") { return "WAV 24-BIT" }
        if lower.contains(".alac") { return "ALAC LOSSLESS" }
        if lower.contains(".m4a") || lower.contains(".aac") { return "AAC 256KBPS" }
        return "MP3 320KBPS"
    }

    public var shortFormatBadge: String {
        let lower = audioUrl.lowercased()
        if lower.contains(".flac") || lower.contains("/flac") { return "FLAC" }
        if lower.contains(".wav") { return "WAV" }
        if lower.contains(".alac") { return "ALAC" }
        if lower.contains(".m4a") || lower.contains(".aac") { return "AAC" }
        return "MP3"
    }
}

public struct Playlist: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let userId: String
    public var name: String
    public var coverUrl: String?
    public let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case name
        case coverUrl = "cover_url"
        case createdAt = "created_at"
    }
}

public struct ParsedArtist: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public var imageUrl: String?
    public var bio: String?
    public var songs: [Song]
    public var totalPlays: Int

    public var trackCount: Int { songs.count }
}

public struct GroupedAlbum: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let artistName: String
    public var coverUrl: String?
    public var songs: [Song]
}

public struct SmartMix: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let accentHex: String
    public let songs: [Song]
}

public enum RepeatMode: String, Codable, CaseIterable, Sendable {
    case off
    case all
    case one
}

public struct LyricLine: Identifiable, Hashable, Sendable {
    public let id: Int
    public let time: TimeInterval
    public let duration: TimeInterval
    public let text: String
}

public enum LyricsState: Equatable, Sendable {
    case idle
    case loading
    case synced([LyricLine])
    case plain(String)
    case notFound
}

public struct WidgetTrackItem: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let album: String
    public let coverFileName: String?
    public let formatBadge: String
}

public struct WidgetPlaybackSnapshot: Codable, Equatable, Sendable {
    public var songId: String?
    public var title: String
    public var artist: String
    public var album: String
    public var isPlaying: Bool
    public var progress: Double
    public var duration: Double
    public var accentHex: String
    public var formatBadge: String
    public var coverFileName: String?
    public var updatedAt: Date
    public var upNext: [WidgetTrackItem]

    public var effectiveProgress: Double {
        guard isPlaying else { return progress }
        let elapsedSinceUpdate = max(0, Date().timeIntervalSince(updatedAt))
        let total = duration > 0 ? duration : progress
        return total > 0 ? min(total, progress + elapsedSinceUpdate) : progress + elapsedSinceUpdate
    }

    public var estimatedStartDate: Date {
        updatedAt.addingTimeInterval(-progress)
    }

    public var estimatedEndDate: Date {
        let total = max(progress + 1, duration)
        let remaining = max(1, total - progress)
        return updatedAt.addingTimeInterval(remaining)
    }

    public var timerInterval: ClosedRange<Date> {
        let start = estimatedStartDate
        let end = max(start.addingTimeInterval(1), estimatedEndDate)
        return start...end
    }

    public static let empty = WidgetPlaybackSnapshot(
        songId: nil,
        title: "Daily Rotation",
        artist: "Curated Studio Mix",
        album: "Velar",
        isPlaying: false,
        progress: 0,
        duration: 0,
        accentHex: "#E8E8EA",
        formatBadge: "FLAC 24-BIT",
        coverFileName: nil,
        updatedAt: Date(),
        upNext: []
    )
}
