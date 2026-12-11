import Foundation

enum AppConfig {
    static let supabaseURL: String = {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String) ?? ""
        return raw.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
    }()

    static let supabaseAnonKey: String = {
        (Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }()

    static var isConfigured: Bool {
        !supabaseURL.isEmpty &&
        !supabaseURL.contains("$(") &&
        !supabaseURL.contains("your-project") &&
        !supabaseAnonKey.isEmpty &&
        !supabaseAnonKey.contains("$(") &&
        !supabaseAnonKey.contains("your-anon-key")
    }
}
