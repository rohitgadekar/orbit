import AppKit
import ImageIO
import SwiftUI

struct ExtractedArtworkPalette: Equatable {
    var primary: Color
    var secondary: Color
    var tertiary: Color
    var primaryHex: String

    static let fallback = ExtractedArtworkPalette(
        primary: Color(hex: "#3B82F6"),
        secondary: Color(hex: "#8B5CF6"),
        tertiary: Color(hex: "#EC4899"),
        primaryHex: "#3B82F6"
    )
}

actor ArtworkLoader {
    static let shared = ArtworkLoader()

    private let memoryCache = NSCache<NSString, NSImage>()
    private let diskDirectory: URL?
    private var inFlightTasks: [String: Task<NSImage?, Never>] = [:]

    init() {
        memoryCache.countLimit = 300
        if let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let dir = caches.appendingPathComponent("VelarMacArtwork", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            diskDirectory = dir
        } else {
            diskDirectory = nil
        }
    }

    func image(for url: URL, maxPixelSize: CGFloat = 240) async -> NSImage? {
        let cacheKey = "\(url.absoluteString)#\(Int(maxPixelSize))"
        if let mem = memoryCache.object(forKey: cacheKey as NSString) {
            return mem
        }

        if let existingTask = inFlightTasks[cacheKey] {
            return await existingTask.value
        }

        let task = Task<NSImage?, Never> { [diskDirectory] in
            let fileURL = Self.diskFileURL(for: url, in: diskDirectory)
            if let fileURL,
               let diskData = try? Data(contentsOf: fileURL),
               let downsampled = Self.downsample(data: diskData, maxPixelSize: maxPixelSize) {
                return downsampled
            }

            do {
                var req = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 15)
                req.setValue("Velar-macOS/1.0", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: req)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      let downsampled = Self.downsample(data: data, maxPixelSize: maxPixelSize) else {
                    return nil
                }
                if let fileURL {
                    try? data.write(to: fileURL, options: .atomic)
                }
                return downsampled
            } catch {
                return nil
            }
        }

        inFlightTasks[cacheKey] = task
        let result = await task.value
        inFlightTasks.removeValue(forKey: cacheKey)

        if let result {
            memoryCache.setObject(result, forKey: cacheKey as NSString)
        }
        return result
    }

    func extractPalette(from image: NSImage) -> ExtractedArtworkPalette {
        var proposed = NSRect(origin: .zero, size: image.size)
        guard let cgImage = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil) else {
            return .fallback
        }

        let size = 16
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return .fallback
        }

        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: size, height: size))

        struct Bucket {
            var r: Double = 0
            var g: Double = 0
            var b: Double = 0
            var score: Double = 0
            var count: Int = 0
        }

        var buckets = Array(repeating: Bucket(), count: 12)

        for y in 0..<size {
            for x in 0..<size {
                let idx = (y * size + x) * 4
                let r = Double(pixels[idx]) / 255.0
                let g = Double(pixels[idx + 1]) / 255.0
                let b = Double(pixels[idx + 2]) / 255.0

                let maxC = max(r, g, b)
                let minC = min(r, g, b)
                let delta = maxC - minC
                let lum = (maxC + minC) / 2.0
                let sat = delta == 0 ? 0 : delta / (1.0 - abs(2.0 * lum - 1.0))

                if lum < 0.12 || lum > 0.90 { continue }

                var hue: Double = 0
                if delta > 0 {
                    if maxC == r { hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6) }
                    else if maxC == g { hue = (b - r) / delta + 2 }
                    else { hue = (r - g) / delta + 4 }
                    hue /= 6.0
                    if hue < 0 { hue += 1 }
                }

                let bucketIndex = min(11, Int(hue * 12.0))
                let weight = 0.4 + sat * 1.6
                buckets[bucketIndex].r += r * weight
                buckets[bucketIndex].g += g * weight
                buckets[bucketIndex].b += b * weight
                buckets[bucketIndex].score += weight
                buckets[bucketIndex].count += 1
            }
        }

        let sorted = buckets
            .filter { $0.count > 0 && $0.score > 0 }
            .sorted { $0.score > $1.score }

        guard let top = sorted.first else { return .fallback }

        func color(from bucket: Bucket) -> (Color, String) {
            let r = min(1, max(0, bucket.r / bucket.score))
            let g = min(1, max(0, bucket.g / bucket.score))
            let b = min(1, max(0, bucket.b / bucket.score))
            let hex = String(
                format: "#%02X%02X%02X",
                Int((r * 255).rounded()),
                Int((g * 255).rounded()),
                Int((b * 255).rounded())
            )
            return (Color(red: r, green: g, blue: b), hex)
        }

        let (c1, hex1) = color(from: top)
        let (c2, _) = sorted.count > 1 ? color(from: sorted[1]) : (c1.opacity(0.8), hex1)
        let (c3, _) = sorted.count > 2 ? color(from: sorted[2]) : (Color(hex: "#18181B"), hex1)

        return ExtractedArtworkPalette(primary: c1, secondary: c2, tertiary: c3, primaryHex: hex1)
    }

    func clearCache() {
        memoryCache.removeAllObjects()
        if let dir = diskDirectory {
            try? FileManager.default.removeItem(at: dir)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    private static func downsample(data: Data, maxPixelSize: CGFloat) -> NSImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return NSImage(data: data)
        }
        let downsampleOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions as CFDictionary) else {
            return NSImage(data: data)
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private static func diskFileURL(for url: URL, in dir: URL?) -> URL? {
        guard let dir else { return nil }
        let safe = Data(url.absoluteString.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .prefix(80)
        return dir.appendingPathComponent("\(safe).img")
    }
}
