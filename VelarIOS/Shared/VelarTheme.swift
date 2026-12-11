import SwiftUI

public enum VelarTheme {
    // Matches src/config/theme.css — Liquid Titanium & Deep Obsidian
    public static let obsidian = Color(hex: "#080808")
    public static let surface = Color(hex: "#121214")
    public static let elevated = Color(hex: "#1A1A1D")
    public static let surfaceHover = Color(hex: "#222226")
    public static let playerBar = Color(hex: "#0C0C0E")
    public static let inputBackground = Color(hex: "#161619")
    public static let titanium = Color(hex: "#E8E8EA")
    public static let lunarWhite = Color(hex: "#FFFFFF")
    public static let lovedRed = Color(red: 0.96, green: 0.25, blue: 0.37)
    public static let muted = Color(hex: "#A1A1AA")
    public static let subtleBorder = Color.white.opacity(0.08)

    public static let cornerCard: CGFloat = 22
    public static let cornerPill: CGFloat = 999
}

public extension Color {
    init(hex: String) {
        let cleaned = hex
            .trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 232, 232, 234)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }
}

public func formatPlaybackTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let total = Int(seconds.rounded(.down))
    let mins = total / 60
    let secs = total % 60
    return String(format: "%d:%02d", mins, secs)
}
