import SwiftUI
import UniformTypeIdentifiers

private enum SettingsPage: String {
    case language
    case autoRefresh
    case fontScale
    case customFont
    case ringColors
    case todayAlert
    case lowBalanceAlert
    case notificationPermission
    case security
    case updates
    case github
    case aboutApp
}

struct SettingsScreen: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openURL) private var openURL
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    @State private var page: SettingsPage? = nil
    @State private var showFontImporter = false

    var body: some View {
        if let page = page {
            detailPage(page)
        } else {
            listPage
        }
    }

    // MARK: - List

    private var listPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(s[S.settings])
                    .appFont(.titleLarge, weight: .bold)
                    .foregroundColor(colors.onSurface)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)

                SettingsGroup(
                    title: s[S.settingsGroupBasics],
                    items: [
                        (s[S.language], .language),
                        (s[S.autoRefresh], .autoRefresh),
                        (s[S.fontScale], .fontScale),
                    ],
                    onOpen: { page = $0 }
                )
                SettingsGroup(
                    title: s[S.settingsGroupDisplayAlerts],
                    items: [
                        (s[S.customFont], .customFont),
                        (s[S.ringColors], .ringColors),
                        (s[S.todayAlert], .todayAlert),
                        (s[S.lowBalanceAlert], .lowBalanceAlert),
                        (s[S.notificationPermissionItem], .notificationPermission),
                    ],
                    onOpen: { page = $0 }
                )
                SettingsGroup(
                    title: s[S.settingsGroupAccountAbout],
                    items: [
                        (s[S.security], .security),
                        (s[S.checkUpdates], .updates),
                        (s[S.githubRepository], .github),
                        (s[S.aboutApp], .aboutApp),
                    ],
                    onOpen: { page = $0 }
                )
            }
            .padding(.bottom, 28)
        }
    }

    // MARK: - Detail

    private func detailPage(_ page: SettingsPage) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                LinkButton(title: "← \(s[S.back])") {
                    self.page = nil
                }
                Text(pageTitle(page))
                    .appFont(.titleMedium, weight: .semibold)
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            ScrollView {
                VStack(spacing: 14) {
                    pageContent(page)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .fileImporter(
            isPresented: $showFontImporter,
            allowedContentTypes: [UTType.data, UTType.font],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                appState.importCustomFont(from: url)
            }
        }
    }

    @ViewBuilder
    private func pageContent(_ page: SettingsPage) -> some View {
        let state = appState.state
        let settings = state.settings
        let currency = state.dashboard?.primaryCurrency ?? "CNY"

        switch page {
        case .language:
            SettingsCard {
                Text(s[S.languageDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                DropdownSelector(
                    selectedId: settings.languageCode,
                    options: L10n.supportedLanguages.map { DropdownOption(id: $0.code, label: $0.nativeName) },
                    onSelect: { appState.setLanguageCode($0) }
                )
            }

        case .autoRefresh:
            SettingsCard {
                Text(s[S.autoRefreshDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                DropdownSelector(
                    selectedId: String(settings.refreshIntervalSeconds),
                    options: AppSettings.refreshOptions.map {
                        DropdownOption(id: String($0), label: refreshLabel($0))
                    },
                    onSelect: { id in
                        if let seconds = Int(id) { appState.setRefreshInterval(seconds) }
                    }
                )
            }

        case .fontScale:
            SettingsCard {
                Text(s[S.fontScaleDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AppSettings.fontScaleOptions, id: \.self) { scale in
                            FilterChipView(
                                title: "\(Int((scale * 100).rounded()))%",
                                selected: abs(settings.fontScale - scale) < 0.01
                            ) {
                                appState.setFontScale(scale)
                            }
                        }
                    }
                }
            }

        case .customFont:
            SettingsCard {
                Text(s[S.customFontDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                Text(s.format(S.customFontActive, ["0": settings.customFontFileName ?? s[S.defaultFont]]))
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                PrimaryButton(
                    title: state.fontImporting ? s[S.fontImporting] : s[S.pickFontFile],
                    enabled: !state.fontImporting,
                    fullWidth: true
                ) {
                    showFontImporter = true
                }
                SecondaryButton(
                    title: s[S.resetCustomFont],
                    enabled: settings.customFontFileName != nil && !state.fontImporting,
                    fullWidth: true
                ) {
                    appState.resetCustomFont()
                }
                if let message = state.fontMessage {
                    Text(message)
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
            }

        case .ringColors:
            SettingsCard {
                Text(s[S.ringColorsDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                RingColorSetting(label: s[S.rechargeBalance], color: settings.ringRechargeColor) {
                    appState.setRingRechargeColor($0)
                }
                RingColorSetting(label: s[S.bonusBalance], color: settings.ringBonusColor) {
                    appState.setRingBonusColor($0)
                }
                RingColorSetting(label: s[S.used], color: settings.ringUsedColor) {
                    appState.setRingUsedColor($0)
                }
                RingColorSetting(label: s[S.todayUsage], color: settings.ringTodayColor) {
                    appState.setRingTodayColor($0)
                }
                LinkButton(title: s[S.resetColors]) {
                    appState.resetRingColors()
                }
            }

        case .todayAlert:
            SettingsCard {
                SwitchRow(label: s[S.enableTodayAlert], isOn: settings.todayAlertEnabled) {
                    appState.setTodayAlertEnabled($0)
                }
                ThresholdInput(
                    label: s.format(S.todayThreshold, ["0": currency]),
                    value: settings.todayAlertThreshold
                ) {
                    appState.setTodayAlertThreshold($0)
                }
                if !state.notificationPermissionGranted {
                    Text(s[S.notificationPermission])
                        .appFont(.bodySmall)
                        .foregroundColor(colors.error)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(s[S.oncePerDay])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
            }

        case .lowBalanceAlert:
            SettingsCard {
                SwitchRow(label: s[S.enableLowBalance], isOn: settings.lowBalanceAlertEnabled) {
                    appState.setLowBalanceAlertEnabled($0)
                }
                ThresholdInput(
                    label: s.format(S.lowThreshold, ["0": currency]),
                    value: settings.lowBalanceThreshold
                ) {
                    appState.setLowBalanceThreshold($0)
                }
                Text(s[S.lowBalanceDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }

        case .notificationPermission:
            SettingsCard {
                Text("\(s[S.notificationPermissionItem]): \(state.notificationPermissionGranted ? s[S.permissionGranted] : s[S.permissionNotGranted])")
                    .appFont(.bodyLarge)
                    .foregroundColor(colors.onSurface)
                Text(s[S.notificationPermission])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                PrimaryButton(title: s[S.openNotificationSettings], fullWidth: true) {
                    appState.openNotificationSettings()
                }
            }

        case .security:
            SettingsCard {
                Text(state.isLoggedIn ? s[S.sessionLoggedIn] : s[S.sessionLoggedOut])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                FlatDivider()
                if state.isLoggedIn {
                    PrimaryButton(title: s[S.logout], fullWidth: true) {
                        appState.logout()
                    }
                } else {
                    PrimaryButton(title: s[S.loginDeepSeek], fullWidth: true) {
                        appState.openLogin()
                    }
                }
            }

        case .updates:
            SettingsCard {
                Text(s.format(S.versionLabel, ["0": AppInfo.version]))
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurfaceVariant)
                PrimaryButton(
                    title: state.updateChecking ? s[S.checkingUpdate] : s[S.checkUpdates],
                    enabled: !state.updateChecking
                ) {
                    appState.checkForUpdates(manual: true)
                }
                if let message = state.updateMessage {
                    Text(message)
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
            }

        case .github:
            SettingsCard {
                Text(s[S.githubRepositoryDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                Text(AppLinks.githubRepo)
                    .appFont(.labelSmall)
                    .foregroundColor(colors.onSurfaceVariant)
                PrimaryButton(title: s[S.openGitHub], fullWidth: true) {
                    if let url = URL(string: AppLinks.githubRepo) {
                        openURL(url)
                    }
                }
            }

        case .aboutApp:
            SettingsCard {
                Text(s[S.appName])
                    .appFont(.titleLarge, weight: .bold)
                    .foregroundColor(colors.onSurface)
                Text(s.format(S.versionLabel, ["0": AppInfo.version]))
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurfaceVariant)
                Text(s[S.aboutAppDescription])
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func pageTitle(_ page: SettingsPage) -> String {
        switch page {
        case .language: return s[S.language]
        case .autoRefresh: return s[S.autoRefresh]
        case .fontScale: return s[S.fontScale]
        case .customFont: return s[S.customFont]
        case .ringColors: return s[S.ringColors]
        case .todayAlert: return s[S.todayAlert]
        case .lowBalanceAlert: return s[S.lowBalanceAlert]
        case .notificationPermission: return s[S.notificationPermissionItem]
        case .security: return s[S.security]
        case .updates: return s[S.checkUpdates]
        case .github: return s[S.githubRepository]
        case .aboutApp: return s[S.aboutApp]
        }
    }

    private func refreshLabel(_ seconds: Int) -> String {
        switch seconds {
        case 0: return s[S.intervalOff]
        case 15, 30: return s.format(S.secondsShort, ["0": "\(seconds)"])
        case 60, 300, 600: return s.format(S.minutesShort, ["0": "\(seconds / 60)"])
        default: return s.format(S.secondsShort, ["0": "\(seconds)"])
        }
    }
}

// MARK: - Building blocks

private struct SettingsGroup: View {
    @Environment(\.appColors) private var colors
    let title: String
    let items: [(String, SettingsPage)]
    let onOpen: (SettingsPage) -> Void

    var body: some View {
        Text(title)
            .appFont(.labelMedium, weight: .semibold)
            .foregroundColor(colors.onSurfaceVariant)
            .lineLimit(1)
            .padding(.leading, 18)
            .padding(.trailing, 18)
            .padding(.top, 12)
            .padding(.bottom, 8)

        SurfaceCard {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    if index > 0 {
                        FlatDivider().padding(.leading, 16)
                    }
                    Button {
                        onOpen(item.1)
                    } label: {
                        HStack(spacing: 12) {
                            Text(item.0)
                                .appFont(.bodyLarge)
                                .foregroundColor(colors.onSurface)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(">")
                                .appFont(.titleMedium)
                                .foregroundColor(colors.onSurfaceVariant)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 16)
    }
}

private struct SettingsCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(16)
        }
    }
}

private struct ThresholdInput: View {
    let label: String
    let value: Double
    let onValueChange: (Double) -> Void
    @State private var text: String

    init(label: String, value: Double, onValueChange: @escaping (Double) -> Void) {
        self.label = label
        self.value = value
        self.onValueChange = onValueChange
        _text = State(initialValue: formatAmount(value))
    }

    var body: some View {
        BorderedTextField(label: label, text: $text, keyboardType: .decimalPad)
            .onChange(of: text) { updated in
                let normalized = updated.replacingOccurrences(of: ",", with: ".")
                if let parsed = Double(normalized) {
                    onValueChange(parsed)
                }
            }
    }
}

private struct RingColorSetting: View {
    @Environment(\.appColors) private var colors
    let label: String
    let color: UInt32
    let onColorChange: (UInt32) -> Void
    @State private var hexText: String

    private static let presets: [UInt32] = [
        0xFF0F766E, 0xFF2563EB, 0xFF7C3AED, 0xFFB45309,
        0xFFC2410C, 0xFFB91C1C, 0xFF4D7C0F, 0xFF334155,
    ]

    init(label: String, color: UInt32, onColorChange: @escaping (UInt32) -> Void) {
        self.label = label
        self.color = color
        self.onColorChange = onColorChange
        _hexText = State(initialValue: colorToHex(color))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Circle()
                    .fill(Color(hex: color))
                    .frame(width: 28, height: 28)
                    .overlay(Circle().stroke(colors.outline, lineWidth: 1))
                Text(label)
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
                BorderedTextField(label: "HEX", text: $hexText, uppercase: true)
                    .frame(width: 128)
                    .onChange(of: hexText) { updated in
                        if let parsed = parseHexColor(updated) {
                            onColorChange(parsed)
                        }
                    }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Self.presets, id: \.self) { preset in
                        Button {
                            onColorChange(preset)
                        } label: {
                            Circle()
                                .fill(Color(hex: preset))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle().stroke(
                                        preset == color ? colors.onSurface : colors.outline,
                                        lineWidth: preset == color ? 2 : 1
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .onChange(of: color) { newColor in
            if parseHexColor(hexText) != newColor {
                hexText = colorToHex(newColor)
            }
        }
    }
}
