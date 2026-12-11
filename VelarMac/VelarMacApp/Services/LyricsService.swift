import Foundation

@MainActor
final class LyricsService: ObservableObject {
    @Published private(set) var state: LyricsState = .idle

    private var memoryCache: [String: LyricsState] = [:]
    private var activeTask: Task<Void, Never>?
    private var currentKey: String = ""

    private let diskDirectory: URL? = {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = caches.appendingPathComponent("VelarMacLyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func loadLyrics(title: String?, artist: String?, duration: Double?) {
        guard let rawTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawTitle.isEmpty else {
            currentKey = ""
            state = .idle
            return
        }

        let cleanArtist = artist?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let key = "\(rawTitle)::\(cleanArtist)"
        if key == currentKey { return }
        currentKey = key

        if let cached = memoryCache[key] {
            state = cached
            return
        }

        if let entry = loadFromDisk(key: key) {
            let parsed = resolveState(from: entry, trackDuration: duration)
            memoryCache[key] = parsed
            state = parsed
            return
        }

        activeTask?.cancel()
        state = .loading

        activeTask = Task {
            let entry = await fetchEntryFromLRCLib(title: rawTitle, artist: cleanArtist, duration: duration)
            guard !Task.isCancelled else { return }
            if let entry {
                saveToDisk(entry: entry, key: key)
                let resolved = resolveState(from: entry, trackDuration: duration)
                memoryCache[key] = resolved
                state = resolved
            } else {
                memoryCache[key] = .notFound
                state = .notFound
            }
        }
    }

    private func resolveState(from entry: LRCLibEntry, trackDuration: Double?) -> LyricsState {
        if let synced = entry.syncedLyrics, !synced.isEmpty {
            let lines = parseLRC(synced, trackDuration: trackDuration)
            if !lines.isEmpty {
                return .synced(lines)
            }
        }
        if let plain = entry.plainLyrics?.trimmingCharacters(in: .whitespacesAndNewlines), !plain.isEmpty {
            return .plain(plain)
        }
        return .notFound
    }

    private func cleanTitle(_ title: String) -> String {
        let pattern = #"\s*[\(\[](feat\.|ft\.|with|official|audio|video|lyrics|remastered|version|deluxe|bonus|edit|mix)[^\)\]]*[\)\]]|\.[a-zA-Z0-9]{2,4}$"#
        return title.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func fetchEntryFromLRCLib(title: String, artist: String, duration: Double?) async -> LRCLibEntry? {
        let cleaned = cleanTitle(title)

        var components = URLComponents(string: "https://lrclib.net/api/get")
        var queryItems = [URLQueryItem(name: "track_name", value: cleaned)]
        if !artist.isEmpty {
            queryItems.append(URLQueryItem(name: "artist_name", value: artist))
        }
        if let duration, duration > 0 {
            queryItems.append(URLQueryItem(name: "duration", value: String(Int(duration.rounded()))))
        }
        components?.queryItems = queryItems

        var synced: String?
        var plain: String?

        if let url = components?.url {
            var req = URLRequest(url: url, timeoutInterval: 4.0)
            req.setValue("Velar-macOS/1.0", forHTTPHeaderField: "Lrclib-Client")
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200...299).contains(http.statusCode),
               let decoded = try? JSONDecoder().decode(LRCLibEntry.self, from: data) {
                synced = decoded.syncedLyrics
                plain = decoded.plainLyrics
            }
        }

        if synced == nil || synced?.isEmpty == true {
            let searchQuery = "\(cleaned) \(artist)".trimmingCharacters(in: .whitespacesAndNewlines)
            if let encoded = searchQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
               let url = URL(string: "https://lrclib.net/api/search?q=\(encoded)") {
                var req = URLRequest(url: url, timeoutInterval: 4.0)
                req.setValue("Velar-macOS/1.0", forHTTPHeaderField: "Lrclib-Client")
                if let (data, resp) = try? await URLSession.shared.data(for: req),
                   let http = resp as? HTTPURLResponse,
                   (200...299).contains(http.statusCode),
                   let results = try? JSONDecoder().decode([LRCLibEntry].self, from: data) {
                    if let bestSynced = results.first(where: { !($0.syncedLyrics ?? "").isEmpty }) {
                        synced = bestSynced.syncedLyrics
                    } else if plain == nil, let bestPlain = results.first(where: { !($0.plainLyrics ?? "").isEmpty }) {
                        plain = bestPlain.plainLyrics
                    }
                }
            }
        }

        if (synced ?? "").isEmpty && (plain ?? "").isEmpty {
            return nil
        }
        return LRCLibEntry(syncedLyrics: synced, plainLyrics: plain)
    }

    private func parseLRC(_ lrc: String, trackDuration: Double?) -> [LyricLine] {
        struct RawLine {
            let time: TimeInterval
            let text: String
        }

        let regex = try? NSRegularExpression(pattern: #"\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]"#)
        let metadataRegex = try? NSRegularExpression(pattern: #"^\[(ti|ar|al|by|offset|length|re|ve):"#, options: .caseInsensitive)

        var rawLines: [RawLine] = []

        for line in lrc.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let nsLine = trimmed as NSString
            let fullRange = NSRange(location: 0, length: nsLine.length)
            if let metadataRegex, metadataRegex.firstMatch(in: trimmed, range: fullRange) != nil {
                continue
            }

            guard let matches = regex?.matches(in: trimmed, range: fullRange), !matches.isEmpty else {
                continue
            }

            let text = regex?.stringByReplacingMatches(in: trimmed, range: fullRange, withTemplate: "")
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { continue }

            for match in matches {
                let mins = Double(nsLine.substring(with: match.range(at: 1))) ?? 0
                let secs = Double(nsLine.substring(with: match.range(at: 2))) ?? 0
                var millis = 0.0
                if match.range(at: 3).location != NSNotFound {
                    let frac = nsLine.substring(with: match.range(at: 3))
                    let val = Double(frac) ?? 0
                    switch frac.count {
                    case 1: millis = val * 100
                    case 2: millis = val * 10
                    default: millis = Double(String(frac.prefix(3))) ?? 0
                    }
                }
                let time = mins * 60.0 + secs + millis / 1000.0
                rawLines.append(RawLine(time: time, text: text))
            }
        }

        rawLines.sort { $0.time < $1.time }

        return rawLines.enumerated().map { idx, item in
            let nextTime = idx + 1 < rawLines.count ? rawLines[idx + 1].time : nil
            let rawGap: Double
            if let nextTime {
                rawGap = max(0.4, nextTime - item.time)
            } else if let trackDuration, trackDuration > item.time {
                rawGap = max(0.8, trackDuration - item.time)
            } else {
                rawGap = 5.0
            }

            let sweepDuration: Double
            if nextTime != nil && rawGap <= 9.0 {
                sweepDuration = rawGap * 0.94
            } else {
                sweepDuration = min(rawGap * 0.85, max(3.0, Double(item.text.count) * 0.095))
            }

            return LyricLine(id: idx, time: item.time, duration: sweepDuration, text: item.text)
        }
    }

    private func diskFileURL(for key: String) -> URL? {
        guard let dir = diskDirectory else { return nil }
        let safe = Data(key.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .prefix(80)
        return dir.appendingPathComponent("\(safe).json")
    }

    private func saveToDisk(entry: LRCLibEntry, key: String) {
        guard let url = diskFileURL(for: key),
              let data = try? JSONEncoder().encode(entry) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func loadFromDisk(key: String) -> LRCLibEntry? {
        guard let url = diskFileURL(for: key),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(LRCLibEntry.self, from: data)
    }
}

private struct LRCLibEntry: Codable {
    let syncedLyrics: String?
    let plainLyrics: String?
}
