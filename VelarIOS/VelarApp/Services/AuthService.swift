import Foundation

@MainActor
final class AuthService: ObservableObject {
    @Published private(set) var session: StoredSession?
    @Published private(set) var profile: UserProfile?
    @Published private(set) var isLoading: Bool = true
    @Published var errorMessage: String?

    var isAuthenticated: Bool { session != nil }
    var accessToken: String? { session?.accessToken }
    var userId: String? { session?.userId }

    private let masterInviteCodes: Set<String> = [
        "VELAR-VIP", "VELAR-2026", "VELAR-FLAC", "VELAR-PASSKEY",
        "HI-RES-24BIT", "ORBIT-VIP", "ORBIT-2026", "ORBIT-PASSKEY",
        "AUDIOPHILE", "PRIVATE-ACCESS", "SOUND-STUDIO",
    ]
    private var activeRefreshTask: Task<Bool, Never>?

    init() {
        Task {
            await restoreSession()
        }
    }

    func restoreSession() async {
        isLoading = true
        defer { isLoading = false }

        guard let stored = KeychainStore.loadSession() else {
            session = nil
            profile = nil
            return
        }

        if stored.expiresAt == nil || (stored.expiresAt?.timeIntervalSinceNow ?? 0) < 120 {
            _ = await refreshSession()
        }
        session = self.session ?? stored
        await fetchProfile()
    }

    func validAccessToken() async -> String? {
        guard let current = session else { return nil }
        let needsRefresh = current.expiresAt.map { $0.timeIntervalSinceNow < 60 } ?? true
        if needsRefresh {
            _ = await refreshSession()
        }
        return session?.accessToken
    }

    func signIn(email: String, password: String) async -> Bool {
        errorMessage = nil
        guard AppConfig.isConfigured else {
            errorMessage = "Supabase credentials missing in Config/Secrets.xcconfig."
            return false
        }

        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let url = URL(string: "\(AppConfig.supabaseURL)/auth/v1/token?grant_type=password") else {
            errorMessage = "Invalid Supabase URL."
            return false
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "email": cleanEmail,
            "password": password,
        ])

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                errorMessage = "Invalid server response."
                return false
            }

            if !(200...299).contains(http.statusCode) {
                errorMessage = parseSupabaseError(data) ?? "Invalid email or password."
                return false
            }

            let decoded = try JSONDecoder().decode(SupabaseAuthResponse.self, from: data)
            let stored = StoredSession(
                accessToken: decoded.accessToken,
                refreshToken: decoded.refreshToken,
                userId: decoded.user.id,
                email: decoded.user.email,
                expiresAt: decoded.expiresIn.map { Date().addingTimeInterval(TimeInterval($0)) }
            )
            KeychainStore.saveSession(stored)
            session = stored
            await fetchProfile()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func verifyInviteCode(_ rawCode: String) async -> (valid: Bool, tier: String?) {
        let code = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !code.isEmpty else { return (false, nil) }

        if masterInviteCodes.contains(code) {
            return (true, "VIP Member")
        }

        guard AppConfig.isConfigured,
              let encodedCode = code.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/invites?code=eq.\(encodedCode)&select=code,is_active,uses_remaining,tier&limit=1") else {
            return (false, nil)
        }

        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(AppConfig.supabaseAnonKey)", forHTTPHeaderField: "Authorization")

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            let rows = try JSONDecoder().decode([InviteRow].self, from: data)
            if let row = rows.first,
               row.isActive == true,
               (row.usesRemaining == nil || (row.usesRemaining ?? 0) > 0) {
                return (true, row.tier ?? "VIP Member")
            }
        } catch {
            return (false, nil)
        }
        return (false, nil)
    }

    func signUp(displayName: String, email: String, password: String, inviteCode: String) async -> (success: Bool, message: String) {
        errorMessage = nil
        let inviteResult = await verifyInviteCode(inviteCode)
        guard inviteResult.valid else {
            let msg = "Invalid or expired invitation code."
            errorMessage = msg
            return (false, msg)
        }

        guard AppConfig.isConfigured,
              let url = URL(string: "\(AppConfig.supabaseURL)/auth/v1/signup") else {
            return (false, "Supabase configuration missing.")
        }

        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "email": cleanEmail,
            "password": password,
            "data": [
                "display_name": cleanName.isEmpty ? (cleanEmail.components(separatedBy: "@").first ?? "Listener") : cleanName,
                "invite_code": inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(),
            ],
        ])

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return (false, "Invalid server response.")
            }

            if !(200...299).contains(http.statusCode) {
                let msg = parseSupabaseError(data) ?? "Could not create account."
                errorMessage = msg
                return (false, msg)
            }

            // If email confirmation is disabled, Supabase returns a session immediately
            if let decoded = try? JSONDecoder().decode(SupabaseAuthResponse.self, from: data) {
                let stored = StoredSession(
                    accessToken: decoded.accessToken,
                    refreshToken: decoded.refreshToken,
                    userId: decoded.user.id,
                    email: decoded.user.email,
                    expiresAt: decoded.expiresIn.map { Date().addingTimeInterval(TimeInterval($0)) }
                )
                KeychainStore.saveSession(stored)
                session = stored
                await fetchProfile()
                return (true, "Welcome to Velar!")
            }

            return (true, "Account created! Check your inbox to confirm your email, then sign in.")
        } catch {
            errorMessage = error.localizedDescription
            return (false, error.localizedDescription)
        }
    }

    @discardableResult
    func refreshSession(force: Bool = false) async -> Bool {
        if let existing = activeRefreshTask {
            return await existing.value
        }
        let task = Task<Bool, Never> {
            defer { activeRefreshTask = nil }
            guard let current = session,
                  AppConfig.isConfigured,
                  let url = URL(string: "\(AppConfig.supabaseURL)/auth/v1/token?grant_type=refresh_token") else {
                return false
            }

            if !force, let exp = current.expiresAt, exp.timeIntervalSinceNow >= 120 {
                return true
            }

            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
            req.httpBody = try? JSONSerialization.data(withJSONObject: [
                "refresh_token": current.refreshToken,
            ])

            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                guard let http = response as? HTTPURLResponse else {
                    return false
                }
                if (400...401).contains(http.statusCode) {
                    // Refresh token revoked/expired: clear stale session so user can sign back in cleanly
                    KeychainStore.clearSession()
                    session = nil
                    profile = nil
                    errorMessage = "Session expired. Please sign in again."
                    return false
                }
                guard (200...299).contains(http.statusCode) else {
                    return false
                }
                let decoded = try JSONDecoder().decode(SupabaseAuthResponse.self, from: data)
                let updated = StoredSession(
                    accessToken: decoded.accessToken,
                    refreshToken: decoded.refreshToken,
                    userId: decoded.user.id,
                    email: decoded.user.email,
                    expiresAt: decoded.expiresIn.map { Date().addingTimeInterval(TimeInterval($0)) }
                )
                KeychainStore.saveSession(updated)
                session = updated
                return true
            } catch {
                // Retain existing session if offline
                return false
            }
        }
        activeRefreshTask = task
        return await task.value
    }

    func fetchProfile() async {
        guard let uid = session?.userId,
              let token = session?.accessToken,
              AppConfig.isConfigured,
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/profiles?id=eq.\(uid)&select=id,display_name,avatar_url,role&limit=1") else {
            return
        }

        var req = URLRequest(url: url)
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            let profiles = try JSONDecoder().decode([UserProfile].self, from: data)
            if let found = profiles.first {
                profile = found
            } else {
                profile = UserProfile(
                    id: uid,
                    displayName: session?.email?.components(separatedBy: "@").first,
                    avatarUrl: nil,
                    role: "user"
                )
            }
        } catch {
            // Keep existing profile when offline
        }
    }

    func updateDisplayName(_ name: String) async -> Bool {
        guard let uid = session?.userId,
              let token = await validAccessToken(),
              let url = URL(string: "\(AppConfig.supabaseURL)/rest/v1/profiles?id=eq.\(uid)") else {
            return false
        }

        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }

        var req = URLRequest(url: url)
        req.httpMethod = "PATCH"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["display_name": clean])

        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                profile?.displayName = clean
                return true
            }
        } catch {}
        return false
    }

    func signOut() async {
        if let token = session?.accessToken,
           let url = URL(string: "\(AppConfig.supabaseURL)/auth/v1/logout") {
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            _ = try? await URLSession.shared.data(for: req)
        }

        KeychainStore.clearSession()
        session = nil
        profile = nil
        errorMessage = nil
    }

    private func parseSupabaseError(_ data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return (json["msg"] as? String)
            ?? (json["error_description"] as? String)
            ?? (json["message"] as? String)
            ?? (json["error"] as? String)
    }
}

private struct SupabaseAuthResponse: Codable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int?
    let user: SupabaseUser

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
        case user
    }
}

private struct SupabaseUser: Codable {
    let id: String
    let email: String?
}

private struct InviteRow: Codable {
    let code: String
    let isActive: Bool?
    let usesRemaining: Int?
    let tier: String?

    enum CodingKeys: String, CodingKey {
        case code
        case isActive = "is_active"
        case usesRemaining = "uses_remaining"
        case tier
    }
}
