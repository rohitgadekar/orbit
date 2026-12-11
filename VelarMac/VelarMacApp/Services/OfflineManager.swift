import Foundation

@MainActor
final class OfflineManager: ObservableObject {
    @Published private(set) var downloadedSongs: [String: Song] = [:]
    @Published private(set) var downloadProgress: [String: Double] = [:]
    @Published private(set) var totalBytesUsed: Int64 = 0

    private let manifestURL: URL?
    private let tracksDirectory: URL?

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("VelarMac", isDirectory: true)
        let dir = appSupport?.appendingPathComponent("OfflineTracks", isDirectory: true)
        if let dir {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        tracksDirectory = dir
        manifestURL = appSupport?.appendingPathComponent("offline_manifest.json")
        loadManifest()
        recalculateStorage()
    }

    func isDownloaded(_ songId: String) -> Bool {
        guard downloadedSongs[songId] != nil,
              let fileURL = fileURL(for: songId) else {
            return false
        }
        return FileManager.default.fileExists(atPath: fileURL.path)
    }

    func isDownloading(_ songId: String) -> Bool {
        downloadProgress[songId] != nil
    }

    func localAudioURL(for song: Song) -> URL? {
        guard isDownloaded(song.id) else { return nil }
        return fileURL(for: song.id)
    }

    func toggleDownload(song: Song) async {
        if isDownloaded(song.id) {
            removeDownload(songId: song.id)
        } else {
            await download(song: song)
        }
    }

    func download(song: Song) async {
        guard !isDownloading(song.id),
              let remoteURL = URL(string: song.audioUrl),
              let destURL = fileURL(for: song.id, audioUrl: song.audioUrl) else {
            return
        }

        downloadProgress[song.id] = 0.05

        do {
            var req = URLRequest(url: remoteURL)
            req.setValue("Velar-macOS/1.0", forHTTPHeaderField: "User-Agent")
            let (tempURL, response) = try await URLSession.shared.download(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                downloadProgress.removeValue(forKey: song.id)
                return
            }

            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.moveItem(at: tempURL, to: destURL)

            downloadedSongs[song.id] = song
            downloadProgress.removeValue(forKey: song.id)
            saveManifest()
            recalculateStorage()
        } catch {
            downloadProgress.removeValue(forKey: song.id)
        }
    }

    func removeDownload(songId: String) {
        if let url = fileURL(for: songId) {
            try? FileManager.default.removeItem(at: url)
        }
        downloadedSongs.removeValue(forKey: songId)
        saveManifest()
        recalculateStorage()
    }

    func clearAllDownloads() {
        if let dir = tracksDirectory {
            try? FileManager.default.removeItem(at: dir)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        downloadedSongs.removeAll()
        saveManifest()
        recalculateStorage()
    }

    var formattedStorageUsed: String {
        ByteCountFormatter.string(fromByteCount: totalBytesUsed, countStyle: .file)
    }

    private func fileExtension(for audioUrl: String) -> String {
        let lower = audioUrl.lowercased()
        if lower.contains(".flac") { return "flac" }
        if lower.contains(".wav") { return "wav" }
        if lower.contains(".m4a") { return "m4a" }
        if lower.contains(".aac") { return "aac" }
        return "mp3"
    }

    private func fileURL(for songId: String, audioUrl: String? = nil) -> URL? {
        guard let dir = tracksDirectory else { return nil }
        let ext = fileExtension(for: audioUrl ?? downloadedSongs[songId]?.audioUrl ?? "")
        return dir.appendingPathComponent("\(songId).\(ext)")
    }

    private func recalculateStorage() {
        guard let dir = tracksDirectory,
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey]) else {
            totalBytesUsed = 0
            return
        }
        var total: Int64 = 0
        for file in files {
            if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        totalBytesUsed = total
    }

    private func saveManifest() {
        guard let url = manifestURL,
              let data = try? JSONEncoder().encode(downloadedSongs) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func loadManifest() {
        guard let url = manifestURL,
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: Song].self, from: data) else {
            return
        }
        downloadedSongs = decoded.filter { id, song in
            guard let fURL = fileURL(for: id, audioUrl: song.audioUrl) else { return false }
            return FileManager.default.fileExists(atPath: fURL.path)
        }
    }
}
