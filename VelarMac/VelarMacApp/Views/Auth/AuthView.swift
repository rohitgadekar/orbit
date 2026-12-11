import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var authService: AuthService

    enum Mode: String, CaseIterable {
        case login = "Sign In"
        case signup = "Invite Access"
    }

    @State private var mode: Mode = .login
    @State private var displayName: String = ""
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var inviteCode: String = ""
    @State private var showPassword: Bool = false
    @State private var isBusy: Bool = false
    @State private var statusMessage: String?
    @State private var isError: Bool = false

    var body: some View {
        ZStack {
            VelarTheme.obsidian.ignoresSafeArea()

            Circle()
                .fill(VelarTheme.titanium.opacity(0.08))
                .frame(width: 480, height: 480)
                .blur(radius: 120)
                .offset(y: -180)

            VStack(spacing: 24) {
                VStack(spacing: 10) {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(VelarTheme.titanium)

                    Text("VELAR")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .tracking(6)
                        .foregroundStyle(.white)

                    Text("24-Bit Lossless FLAC • macOS Desktop Player")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VelarTheme.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background(VelarTheme.elevated, in: Capsule())
                        .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }

                VStack(spacing: 16) {
                    Picker("Mode", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if mode == .signup {
                        inputRow(title: "INVITE CODE", placeholder: "e.g. VELAR-VIP", text: $inviteCode, icon: "ticket.fill")
                        inputRow(title: "DISPLAY NAME", placeholder: "Your Name", text: $displayName, icon: "person.fill")
                    }

                    inputRow(title: "EMAIL ADDRESS", placeholder: "you@domain.com", text: $email, icon: "envelope.fill")

                    VStack(alignment: .leading, spacing: 6) {
                        Text("PASSWORD")
                            .font(.caption2.weight(.bold))
                            .tracking(1.4)
                            .foregroundStyle(VelarTheme.muted)

                        HStack(spacing: 10) {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(VelarTheme.muted)

                            Group {
                                if showPassword {
                                    TextField("••••••••", text: $password)
                                } else {
                                    SecureField("••••••••", text: $password)
                                }
                            }
                            .textFieldStyle(.plain)
                            .foregroundStyle(.white)
                            .onSubmit { Task { await submit() } }

                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                    .foregroundStyle(VelarTheme.muted)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(VelarTheme.inputBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
                    }

                    if let statusMessage {
                        HStack(spacing: 8) {
                            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            Text(statusMessage)
                                .font(.caption)
                        }
                        .foregroundStyle(isError ? VelarTheme.lovedRed : Color.green)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background((isError ? VelarTheme.lovedRed : Color.green).opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                    }

                    Button {
                        Task { await submit() }
                    } label: {
                        HStack(spacing: 8) {
                            if isBusy {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Text(mode == .login ? "Enter Listening Room" : "Verify Invite & Join")
                                    .font(.subheadline.weight(.bold))
                                Image(systemName: "arrow.right")
                                    .font(.subheadline.weight(.bold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(VelarTheme.titanium, in: Capsule())
                        .foregroundStyle(VelarTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy || email.isEmpty || password.isEmpty || (mode == .signup && inviteCode.isEmpty))
                }
                .padding(24)
                .frame(width: 400)
                .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
            }
            .padding(32)
        }
    }

    private func inputRow(title: String, placeholder: String, text: Binding<String>, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(VelarTheme.muted)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(VelarTheme.muted)
                TextField(placeholder, text: text)
                    .textFieldStyle(.plain)
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(VelarTheme.inputBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(VelarTheme.subtleBorder, lineWidth: 1))
        }
    }

    private func submit() async {
        isBusy = true
        statusMessage = nil
        isError = false
        defer { isBusy = false }

        if mode == .login {
            let ok = await authService.signIn(email: email, password: password)
            if !ok {
                isError = true
                statusMessage = authService.errorMessage ?? "Unable to sign in."
            }
        } else {
            let res = await authService.signUp(
                displayName: displayName,
                email: email,
                password: password,
                inviteCode: inviteCode
            )
            isError = !res.success
            statusMessage = res.message
        }
    }
}
