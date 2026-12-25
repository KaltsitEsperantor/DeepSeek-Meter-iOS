import SwiftUI

struct LoginScreen: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    @State private var showWebView = false

    var body: some View {
        let state = appState.state
        ZStack {
            colors.background.ignoresSafeArea()
            VStack(spacing: 12) {
                SurfaceCard(color: colors.surfaceVariant) {
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(s[S.loginTitle])
                                .appFont(.titleLarge, weight: .semibold)
                                .foregroundColor(colors.onSurface)
                            Text(s[S.loginInstruction])
                                .appFont(.bodyMedium)
                                .foregroundColor(colors.onSurfaceVariant)
                            if let error = state.errorMessage {
                                Text(error)
                                    .appFont(.bodyMedium)
                                    .foregroundColor(colors.error)
                                    .padding(.top, 2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        LinkButton(title: s[S.back]) {
                            appState.cancelLogin()
                        }
                    }
                    .padding(16)
                }

                if state.authenticating {
                    VStack(spacing: 10) {
                        HStack(spacing: 12) {
                            ProgressView()
                                .tint(colors.primary)
                                .frame(height: 22)
                            Text(s[S.validating])
                                .appFont(.bodyMedium)
                                .foregroundColor(colors.onSurface)
                            Spacer()
                        }
                        ProgressView()
                            .progressViewStyle(.linear)
                            .tint(colors.primary)
                    }
                }

                ZStack {
                    if showWebView {
                        WebView(
                            url: URL(string: AppLinks.loginURL) ?? URL(string: "https://platform.deepseek.com")!,
                            mode: .login(onToken: { token in
                                appState.onWebSessionToken(token)
                            })
                        )
                    } else {
                        VStack(spacing: 10) {
                            ProgressView()
                                .tint(colors.primary)
                            Text(s[S.preparing])
                                .appFont(.bodyMedium)
                                .foregroundColor(colors.onSurface)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(16)
        }
        .onAppear {
            showWebView = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                showWebView = true
            }
        }
    }
}
