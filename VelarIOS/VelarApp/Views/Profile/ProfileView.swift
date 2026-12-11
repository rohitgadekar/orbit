import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var authService: AuthService
    @EnvironmentObject private var catalogService: CatalogService
    @EnvironmentObject private var offlineManager: OfflineManager
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var editingName = false
    @State private var draftName = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                // Header matching HomeView
                VStack(alignment: .leading, spacing: 6) {
                    Text("ACCOUNT & STUDIO")
                        .font(.caption.weight(.bold))
                        .tracking(2.0)
                        .foregroundStyle(VelarTheme.muted)

                    HStack(alignment: .firstTextBaseline) {
                        Text("Profile")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(.white)

                        Spacer()

                        Text(authService.profile?.isAdmin == true ? "ADMIN" : "VIP")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(VelarTheme.elevated, in: Capsule())
                            .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                            .foregroundStyle(VelarTheme.titanium)
                    }
                }
                .padding(.horizontal, 16)

                // Identity Card
                VStack(spacing: 0) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(VelarTheme.elevated)
                                .frame(width: 58, height: 58)
                            Text(initials)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(VelarTheme.titanium)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(authService.profile?.displayName ?? "Velar Listener")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                            Text(authService.session?.email ?? "Private Studio Member")
                                .font(.caption)
                                .foregroundStyle(VelarTheme.muted)
                        }

                        Spacer()

                        Button {
                            draftName = authService.profile?.displayName ?? ""
                            editingName = true
                        } label: {
                            Image(systemName: "pencil")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(VelarTheme.titanium)
                                .frame(width: 34, height: 34)
                                .background(VelarTheme.elevated, in: Circle())
                        }
                    }
                    .padding(16)
                }
                .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                .padding(.horizontal, 16)

                // Studio Overview
                VStack(alignment: .leading, spacing: 10) {
                    Text("STUDIO OVERVIEW")
                        .font(.caption2.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(VelarTheme.muted)
                        .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        statRow("Catalog Tracks", value: "\(catalogService.songs.count)")
                        Divider().overlay(VelarTheme.subtleBorder)
                        statRow("Loved Tracks", value: "\(catalogService.favouriteIds.count)")
                        Divider().overlay(VelarTheme.subtleBorder)
                        statRow("Offline Downloads", value: "\(offlineManager.downloadedSongs.count) (\(offlineManager.formattedStorageUsed))")
                        Divider().overlay(VelarTheme.subtleBorder)
                        statRow("Audio Engine", value: "Native AVPlayer • FLAC")
                    }
                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .padding(.horizontal, 16)

                // System & Storage
                VStack(alignment: .leading, spacing: 10) {
                    Text("SYSTEM & STORAGE")
                        .font(.caption2.weight(.bold))
                        .tracking(1.6)
                        .foregroundStyle(VelarTheme.muted)
                        .padding(.horizontal, 4)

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
                    .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .padding(.horizontal, 16)

                // Sign Out
                Button {
                    Task {
                        playerManager.stopAndReset()
                        catalogService.clearOnSignOut()
                        await authService.signOut()
                    }
                } label: {
                    Text("Sign Out")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(red: 0.98, green: 0.44, blue: 0.52))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .padding(.horizontal, 16)
            }
            .padding(.top, 12)
            .padding(.bottom, playerManager.currentSong == nil ? 24 : 96)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .alert("Display Name", isPresented: $editingName) {
            TextField("Name", text: $draftName)
            Button("Save") {
                Task { _ = await authService.updateDisplayName(draftName) }
            }
            Button("Cancel", role: .cancel) {}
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
        .padding(.vertical, 13)
    }

    private func actionRow(_ label: String, icon: String, isDestructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(isDestructive ? Color(red: 0.98, green: 0.44, blue: 0.52) : VelarTheme.titanium)
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(isDestructive ? Color(red: 0.98, green: 0.44, blue: 0.52) : .white)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var initials: String {
        let name = authService.profile?.displayName ?? authService.session?.email ?? "V"
        return String(name.prefix(2)).uppercased()
    }
}
