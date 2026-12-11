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
        ScrollView {
            VStack(spacing: 28) {
                // Brand Hero Header
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [VelarTheme.titanium.opacity(0.22), Color.clear],
                                    center: .center,
                                    startRadius: 4,
                                    endRadius: 56
                                )
                            )
                            .frame(width: 96, height: 96)

                        Image(systemName: "waveform.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(VelarTheme.titanium)
                    }

                    Text("VELAR")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .tracking(6)
                        .foregroundStyle(.white)

                    Text("24-Bit Lossless FLAC • Invite-Only Studio")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(VelarTheme.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(VelarTheme.elevated, in: Capsule())
                        .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                }
                .padding(.top, 28)

                // Mode Switcher
                Picker("Authentication Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                // Form Card
                VStack(spacing: 16) {
                    if mode == .signup {
                        formField(
                            title: "INVITE CODE",
                            placeholder: "e.g. VELAR-VIP",
                            text: $inviteCode,
                            icon: "ticket.fill",
                            autocapitalization: .characters
                        )

                        formField(
                            title: "DISPLAY NAME",
                            placeholder: "Your Name",
                            text: $displayName,
                            icon: "person.fill",
                            autocapitalization: .words
                        )
                    }

                    formField(
                        title: "EMAIL ADDRESS",
                        placeholder: "you@domain.com",
                        text: $email,
                        icon: "envelope.fill",
                        keyboardType: .emailAddress,
                        autocapitalization: .never
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        Text("PASSWORD")
                            .font(.caption2.weight(.bold))
                            .tracking(1.4)
                            .foregroundStyle(VelarTheme.muted)

                        HStack(spacing: 10) {
                            Image(systemName: "lock.fill")
                                .font(.subheadline)
                                .foregroundStyle(VelarTheme.muted)

                            Group {
                                if showPassword {
                                    TextField("••••••••", text: $password)
                                } else {
                                    SecureField("••••••••", text: $password)
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundStyle(.white)

                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                    .foregroundStyle(VelarTheme.muted)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(VelarTheme.inputBackground, in: Capsule())
                        .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
                    }

                    if let statusMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(isError ? Color.rose : Color.green)
                            Text(statusMessage)
                                .font(.caption)
                                .foregroundStyle(isError ? Color.rose : Color.green)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background((isError ? Color.red : Color.green).opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    }

                    Button {
                        Task { await submit() }
                    } label: {
                        HStack(spacing: 8) {
                            if isBusy {
                                ProgressView()
                                    .tint(VelarTheme.obsidian)
                            } else {
                                Text(mode == .login ? "Enter Listening Room" : "Verify Invite & Join")
                                    .font(.subheadline.weight(.bold))
                                Image(systemName: "arrow.right")
                                    .font(.subheadline.weight(.bold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(VelarTheme.titanium, in: Capsule())
                        .foregroundStyle(VelarTheme.obsidian)
                    }
                    .disabled(isBusy || email.isEmpty || password.isEmpty || (mode == .signup && inviteCode.isEmpty))
                    .opacity((isBusy || email.isEmpty || password.isEmpty) ? 0.6 : 1.0)
                    .padding(.top, 6)
                }
                .padding(22)
                .background(VelarTheme.surface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(VelarTheme.subtleBorder, lineWidth: 1)
                )

                Text("Bit-accurate FLAC streaming • Zero ads • Built natively for iOS")
                    .font(.caption2)
                    .foregroundStyle(VelarTheme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
        }
        .background(VelarTheme.obsidian.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder
    private func formField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        icon: String,
        keyboardType: UIKeyboardType = .default,
        autocapitalization: TextInputAutocapitalization = .sentences
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(VelarTheme.muted)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(VelarTheme.muted)

                TextField(placeholder, text: text)
                    .keyboardType(keyboardType)
                    .textInputAutocapitalization(autocapitalization)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(VelarTheme.inputBackground, in: Capsule())
            .overlay(Capsule().stroke(VelarTheme.subtleBorder, lineWidth: 1))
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

private extension Color {
    static let rose = Color(red: 0.98, green: 0.44, blue: 0.52)
}
