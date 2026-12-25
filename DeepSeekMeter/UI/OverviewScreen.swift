import SwiftUI

struct OverviewScreen: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let onRecharge: () -> Void
    let onOpenStatus: () -> Void

    var body: some View {
        let state = appState.state
        ScrollView {
            VStack(spacing: 14) {
                if state.serviceStatus?.isAbnormal == true && !state.statusBannerDismissed {
                    StatusAlertBanner(
                        statusLabel: statusLabel(state),
                        onViewStatus: onOpenStatus,
                        onDismiss: { appState.dismissStatusBanner() }
                    )
                }
                if let error = state.errorMessage {
                    ErrorCard(
                        message: error,
                        retryLabel: state.isLoggedIn ? s[S.retry] : s[S.login],
                        onRetry: {
                            if state.isLoggedIn {
                                appState.refresh()
                            } else {
                                appState.openLogin()
                            }
                        },
                        onDismiss: { appState.clearError() }
                    )
                }

                if let snapshot = state.dashboard {
                    BalanceHeroCard(snapshot: snapshot, onRecharge: onRecharge)
                    StatsCard(title: s[S.todayStats], stats: snapshot.today, currency: snapshot.primaryCurrency)
                    StatsCard(title: s[S.monthStats], stats: snapshot.month, currency: snapshot.primaryCurrency)
                    SurfaceCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(s[S.tokenTrend])
                                .appFont(.titleMedium, weight: .semibold)
                                .foregroundColor(colors.onSurface)
                            Text(s[S.tokenTrendDesc])
                                .appFont(.bodySmall)
                                .foregroundColor(colors.onSurfaceVariant)
                            TokenTrendChart(points: snapshot.trend)
                        }
                        .padding(16)
                    }
                    SurfaceCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(s[S.costTrend])
                                .appFont(.titleMedium, weight: .semibold)
                                .foregroundColor(colors.onSurface)
                            Text(s[S.costTrendDesc])
                                .appFont(.bodySmall)
                                .foregroundColor(colors.onSurfaceVariant)
                            CostTrendChart(points: snapshot.costTrend, currency: snapshot.primaryCurrency)
                        }
                        .padding(16)
                    }
                    HStack {
                        Spacer()
                        Text(s.format(S.lastUpdated, ["0": state.lastUpdated.map(formatTime) ?? "--"]))
                            .appFont(.labelMedium)
                            .foregroundColor(colors.onSurfaceVariant)
                    }
                    Spacer().frame(height: 4)
                } else if state.isLoggedIn {
                    LoadingCard()
                } else {
                    LoginRequiredCard()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }

    private func statusLabel(_ state: MainUiState) -> String {
        switch state.serviceStatus?.overall {
        case .degraded: return s[S.degraded]
        case .partialOutage: return s[S.partialOutage]
        case .fullOutage: return s[S.fullOutage]
        case .maintenance: return s[S.maintenance]
        default: return s[S.statusUnknown]
        }
    }
}

// MARK: - Banners and cards

private struct StatusAlertBanner: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let statusLabel: String
    let onViewStatus: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        SurfaceCard(color: colors.errorContainer) {
            VStack(alignment: .leading, spacing: 8) {
                Text(s[S.statusBannerTitle])
                    .appFont(.titleSmall, weight: .semibold)
                    .foregroundColor(colors.onErrorContainer)
                Text(s.format(S.statusBannerText, ["0": statusLabel]))
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onErrorContainer)
                HStack(spacing: 8) {
                    LinkButton(title: s[S.viewStatus], action: onViewStatus)
                    LinkButton(title: s[S.dismiss], action: onDismiss)
                }
            }
            .padding(14)
        }
    }
}

private struct ErrorCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let message: String
    let retryLabel: String
    let onRetry: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        SurfaceCard(color: colors.errorContainer) {
            VStack(alignment: .leading, spacing: 8) {
                Text(message)
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onErrorContainer)
                HStack(spacing: 8) {
                    LinkButton(title: retryLabel, action: onRetry)
                    LinkButton(title: s[S.close], action: onDismiss)
                }
            }
            .padding(14)
        }
    }
}

private struct LoginRequiredCard: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s

    var body: some View {
        SurfaceCard {
            VStack(spacing: 12) {
                Text(s[S.notLoggedIn])
                    .appFont(.titleLarge, weight: .semibold)
                    .foregroundColor(colors.onSurface)
                Text(s[S.loginDesc])
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                PrimaryButton(title: s[S.loginDeepSeek]) {
                    appState.openLogin()
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(24)
            .frame(minHeight: 300)
        }
    }
}

private struct LoadingCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s

    var body: some View {
        SurfaceCard {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(colors.primary)
                Text(s[S.loadingData])
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurface)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .frame(minHeight: 220)
        }
    }
}

// MARK: - Balance hero card

private struct BalanceHeroCard: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let snapshot: DashboardSnapshot
    let onRecharge: () -> Void
    @State private var contentWidth: CGFloat = 0

    private var balance: CurrencyBalance {
        snapshot.primaryBalance ?? CurrencyBalance(
            currency: snapshot.primaryCurrency,
            rechargeRemaining: 0,
            bonusRemaining: 0,
            used: 0,
            total: 0,
            todayCost: 0,
            monthCost: 0
        )
    }

    var body: some View {
        let settings = appState.state.settings
        let ring = BalanceRing(
            rechargeRemaining: balance.rechargeRemaining,
            bonusRemaining: balance.bonusRemaining,
            used: balance.used,
            today: balance.todayCost,
            currency: balance.currency,
            rechargeColor: Color(hex: settings.ringRechargeColor),
            bonusColor: Color(hex: settings.ringBonusColor),
            usedColor: Color(hex: settings.ringUsedColor),
            todayColor: Color(hex: settings.ringTodayColor)
        )
        let legend = BalanceLegend(
            rechargeRemaining: balance.rechargeRemaining,
            bonusRemaining: balance.bonusRemaining,
            used: balance.used,
            today: balance.todayCost,
            currency: balance.currency,
            rechargeColor: Color(hex: settings.ringRechargeColor),
            bonusColor: Color(hex: settings.ringBonusColor),
            usedColor: Color(hex: settings.ringUsedColor),
            todayColor: Color(hex: settings.ringTodayColor)
        )

        SurfaceCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s[S.accountBalance])
                            .appFont(.titleLarge, weight: .bold)
                            .foregroundColor(colors.onSurface)
                        Text(s[S.quotaFormula])
                            .appFont(.bodySmall)
                            .foregroundColor(colors.onSurfaceVariant)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Text(snapshot.primaryCurrency)
                        .appFont(.labelLarge, weight: .semibold)
                        .foregroundColor(colors.onSurface)
                }

                Group {
                    if contentWidth >= 560 {
                        HStack(alignment: .center, spacing: 26) {
                            ring
                            legend.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        VStack(spacing: 16) {
                            ring
                            legend.frame(maxWidth: .infinity)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .readWidth { width in
                    if abs(contentWidth - width) > 0.5 {
                        contentWidth = width
                    }
                }

                if snapshot.balances.count > 1 {
                    FlatDivider()
                    ForEach(snapshot.balances.filter { $0.currency != snapshot.primaryCurrency }, id: \.currency) { other in
                        Text(s.format(S.otherCurrencySummary, [
                            "currency": other.currency,
                            "remaining": formatMoney(other.remaining, currency: other.currency),
                            "recharge": formatMoney(other.rechargeRemaining, currency: other.currency),
                            "bonus": formatMoney(other.bonusRemaining, currency: other.currency),
                            "used": formatMoney(other.used, currency: other.currency),
                        ]))
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: 10) {
                    PrimaryButton(title: s[S.officialRecharge], action: onRecharge)
                    SecondaryButton(
                        title: appState.state.refreshing ? s[S.refreshing] : s[S.refresh],
                        systemImage: "arrow.clockwise",
                        enabled: !appState.state.refreshing
                    ) {
                        appState.refresh()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(18)
        }
    }
}

// MARK: - Stats card

private struct StatsCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let title: String
    let stats: TokenStats
    let currency: String

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .appFont(.titleMedium, weight: .semibold)
                    .foregroundColor(colors.onSurface)
                HStack(alignment: .top, spacing: 12) {
                    MetricItem(label: s[S.cost], value: formatMoney(stats.cost, currency: currency))
                    MetricItem(label: s[S.requests], value: formatCount(stats.requests))
                }
                HStack(alignment: .top, spacing: 12) {
                    MetricItem(label: s[S.input], value: formatToken(stats.inputTokens))
                    MetricItem(label: s[S.output], value: formatToken(stats.outputTokens))
                }
                HStack(alignment: .top, spacing: 12) {
                    MetricItem(label: s[S.cacheHit], value: formatToken(stats.cacheHitTokens))
                    MetricItem(label: s[S.totalTokens], value: formatToken(stats.totalTokens))
                }
            }
            .padding(16)
        }
    }
}
