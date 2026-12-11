import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var authService: AuthService
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var editingName = false
    @State private var draftName = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ACCOUNT & STUDIO")
                        .font(.caption.weight(.bold))
                        .tracking(2.0)
                        .foregroundStyle(VelarTheme.muted)

                    Text("Settings")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 24)

                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(VelarTheme.elevated)
                            .frame(width: 62, height: 62)
                        Text(initials)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(VelarTheme.titanium)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(authService.profile?.displayName ?? "Velar Listener")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(authService.session?.email ?? "Private Studio Member")
                            .font(.caption)
                            .foregroundStyle(VelarTheme.muted)
                    }

                    Spacer()

                    Button("Edit Name") {
                        draftName = authService.profile?.displayName ?? ""
                        editingName = true
                    }
                    .buttonStyle(.bordered)
                }
                .padding(18)
                .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                .padding(.horizontal, 24)

                VStack(alignment: .leading, spacing: 10) {
                    Text("STUDIO OVERVIEW")
                        .font(.caption2.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(VelarTheme.muted)

                    VStack(spacing: 0) {
                        statRow("Catalog Tracks", value: "\(catalogService.songs.count)")
                        Divider().overlay(VelarTheme.subtleBorder)
                        statRow("Loved Tracks", value: "\(catalogService.favouriteIds.count)")
                        Divider().overlay(VelarTheme.subtleBorder)
                        statRow("Offline Downloads", value: "\(offlineManager.downloadedSongs.count) (\(offlineManager.formattedStorageUsed))")
                        Divider().overlay(VelarTheme.subtleBorder)
                        statRow("Audio Engine", value: "Native AVPlayer • CoreAudio FLAC / ALAC")
                    }
                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .padding(.horizontal, 24)

                VStack(alignment: .leading, spacing: 10) {
                    Text("SYSTEM & CACHE")
                        .font(.caption2.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(VelarTheme.muted)

                    VStack(spacing: 0) {
                        actionRow("Sync Cloud Catalog", icon: "arrow.clockwise") {
                            Task { await catalogService.refresh(force: true) }
                        }
                        Divider().overlay(VelarTheme.subtleBorder)
                        actionRow("Clear Artwork Cache", icon: "photo.stack") {
                            Task { await ArtworkLoader.shared.clearCache() }
                        }

                        if !offlineManager.downloadedSongs.isEmpty {
                            Divider().overlay(VelarTheme.subtleBorder)
                            actionRow("Remove All Offline Downloads", icon: "trash", isDestructive: true) {
                                offlineManager.clearAllDownloads()
                            }
                        }
                    }
                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .padding(.horizontal, 24)

                Button {
                    Task {
                        playerManager.stopAndReset()
                        catalogService.clearOnSignOut()
                        await authService.signOut()
                    }
                } label: {
                    Text("Sign Out")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(VelarTheme.lovedRed)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
            }
            .padding(.top, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian)
        .sheet(isPresented: $editingName) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit Display Name")
                    .font(.headline.weight(.bold))
                TextField("Display Name", text: $draftName)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Spacer()
                    Button("Cancel") { editingName = false }
                    Button("Save") {
                        Task { _ = await authService.updateDisplayName(draftName) }
                        editingName = false
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(20)
            .frame(width: 320)
        }
    }

    private func statRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.white)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(VelarTheme.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func actionRow(_ label: String, icon: String, isDestructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .foregroundStyle(isDestructive ? VelarTheme.lovedRed : VelarTheme.titanium)
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(isDestructive ? VelarTheme.lovedRed : .white)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var initials: String {
        let name = authService.profile?.displayName ?? authService.session?.email ?? "V"
        return String(name.prefix(2)).uppercased()
    }
}
