import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let state = appState.state
        let colors = AppColors.scheme(colorScheme)
        let font = AppFontTheme(
            scale: CGFloat(state.settings.fontScale),
            customFontName: state.customFontName
        )
        let strings = stringsFor(state.settings.languageCode)

        ZStack {
            colors.background.ignoresSafeArea()
            if state.checkingSession {
                ProgressView()
                    .tint(colors.primary)
            } else if state.showLogin {
                LoginScreen()
            } else {
                MainScaffold()
            }
        }
        .environment(\.appColors, colors)
        .environment(\.appFont, font)
        .environment(\.appStrings, strings)
    }
}

struct MainScaffold: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    @Environment(\.colorScheme) private var colorScheme
    @State private var section: AppSection = .overview
    @State private var showRecharge = false

    var body: some View {
        let state = appState.state
        ZStack {
            VStack(spacing: 0) {
                topBar(state: state)
                Group {
                    switch section {
                    case .overview:
                        OverviewScreen(
                            onRecharge: { showRecharge = true },
                            onOpenStatus: { section = .status }
                        )
                    case .models:
                        ModelsScreen()
                    case .status:
                        StatusScreen()
                    case .settings:
                        SettingsScreen()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                bottomBar
            }
            if let update = state.updateInfo {
                UpdateDialogOverlay(update: update)
            }
        }
        .fullScreenCover(isPresented: $showRecharge) {
            RechargeOverlay()
                .environment(\.appColors, AppColors.scheme(colorScheme))
                .environment(
                    \.appFont,
                    AppFontTheme(
                        scale: CGFloat(appState.state.settings.fontScale),
                        customFontName: appState.state.customFontName
                    )
                )
                .environment(\.appStrings, stringsFor(appState.state.settings.languageCode))
                .environmentObject(appState)
        }
    }

    // MARK: - Top bar

    private func topBar(state: MainUiState) -> some View {
        HStack(spacing: 2) {
            Text(s[S.appName])
                .appFont(.titleLarge, weight: .semibold)
                .foregroundColor(colors.onSurface)
            Spacer(minLength: 8)
            if !state.isLoggedIn {
                LinkButton(title: s[S.login]) {
                    appState.openLogin()
                }
            }
            if state.refreshing {
                ProgressView()
                    .tint(colors.primary)
                    .frame(width: 44, height: 44)
            } else if state.isLoggedIn {
                iconButton(systemName: "arrow.clockwise", label: s[S.refresh]) {
                    appState.refresh()
                }
            }
            iconButton(systemName: "gearshape", label: s[S.settings]) {
                section = .settings
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(height: 56)
        .background(colors.background)
    }

    private func iconButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(colors.onSurfaceVariant)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Bottom navigation

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(colors.outlineVariant.opacity(0.6))
                .frame(height: 0.5)
            HStack(spacing: 0) {
                tabButton(.overview, icon: "square.grid.2x2", label: s[S.overview])
                tabButton(.models, icon: "chart.bar", label: s[S.models])
                tabButton(.status, icon: "cloud", label: s[S.statusNav])
                tabButton(.settings, icon: "gearshape", label: s[S.settings])
            }
            .padding(.top, 6)
            .padding(.bottom, 2)
        }
        .background(colors.surface)
    }

    private func tabButton(_ tab: AppSection, icon: String, label: String) -> some View {
        let selected = section == tab
        return Button {
            section = tab
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    if selected {
                        Capsule()
                            .fill(colors.secondaryContainer)
                            .frame(width: 64, height: 32)
                    }
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: selected ? .semibold : .regular))
                        .foregroundColor(selected ? colors.onSecondaryContainer : colors.onSurfaceVariant)
                }
                .frame(width: 64, height: 32)
                Text(label)
                    .appFont(.labelMedium, weight: .medium)
                    .foregroundColor(selected ? colors.onSurface : colors.onSurfaceVariant)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: - Update dialog

private struct UpdateDialogOverlay: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    @Environment(\.openURL) private var openURL
    let update: AppUpdateInfo

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture {
                    appState.dismissUpdatePrompt()
                }
            VStack(alignment: .leading, spacing: 16) {
                Text(s[S.updateAvailableTitle])
                    .appFont(.headlineSmall)
                    .foregroundColor(colors.onSurface)
                Text(s.format(S.updateAvailableText, [
                    "0": update.latestVersion,
                    "1": AppInfo.version,
                ]))
                .appFont(.bodyMedium)
                .foregroundColor(colors.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    Spacer()
                    LinkButton(title: s[S.later]) {
                        appState.dismissUpdatePrompt()
                    }
                    LinkButton(title: s[S.updateNow]) {
                        appState.dismissUpdatePrompt()
                        let target = update.releaseUrl.isEmpty ? AppLinks.githubRepo : update.releaseUrl
                        if let url = URL(string: target) {
                            openURL(url)
                        }
                    }
                }
            }
            .padding(24)
            .background(colors.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .circular)
                    .stroke(colors.outlineVariant, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .circular))
            .shadow(color: Color.black.opacity(0.18), radius: 12, x: 0, y: 4)
            .padding(.horizontal, 40)
        }
    }
}

// MARK: - Recharge overlay

private struct RechargeOverlay: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            colors.background.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s[S.officialRecharge])
                            .appFont(.titleMedium, weight: .semibold)
                            .foregroundColor(colors.onSurface)
                        Text(s[S.sameSession])
                            .appFont(.labelSmall)
                            .foregroundColor(colors.onSurfaceVariant)
                    }
                    Spacer()
                    SecondaryButton(title: s[S.close]) {
                        dismiss()
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                WebView(
                    url: URL(string: AppLinks.topUpURL) ?? URL(string: "https://platform.deepseek.com")!,
                    mode: .plain
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
