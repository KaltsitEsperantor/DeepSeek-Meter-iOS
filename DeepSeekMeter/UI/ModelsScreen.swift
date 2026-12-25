import SwiftUI

struct ModelsScreen: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s

    var body: some View {
        let state = appState.state
        if let snapshot = state.dashboard {
            modelsList(state: state, snapshot: snapshot)
        } else if state.isLoggedIn {
            ZStack {
                colors.background
                Text(s[S.noModelData])
                    .appFont(.bodyMedium)
                    .foregroundColor(colors.onSurface)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ZStack {
                colors.background
                SurfaceCard {
                    VStack(spacing: 12) {
                        Text(s[S.loginForModels])
                            .appFont(.titleMedium, weight: .semibold)
                            .foregroundColor(colors.onSurface)
                        Text(s[S.modelsLoginDesc])
                            .appFont(.bodyMedium)
                            .foregroundColor(colors.onSurfaceVariant)
                            .multilineTextAlignment(.center)
                        PrimaryButton(title: s[S.loginDeepSeek]) {
                            appState.openLogin()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(24)
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func modelsList(state: MainUiState, snapshot: DashboardSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(s[S.modelCost])
                        .appFont(.titleLarge, weight: .bold)
                        .foregroundColor(colors.onSurface)
                    Text(s.format(S.modelsDesc, ["0": snapshot.primaryCurrency]))
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
                ConsumptionLineCard(breakdown: snapshot.consumptionBreakdown)
                AnnualHeatmapCard(state: state) { force in
                    appState.loadAnnualHeatmap(force: force)
                }
                if snapshot.models.isEmpty {
                    SurfaceCard {
                        Text(s[S.noModelRecords])
                            .appFont(.bodyMedium)
                            .foregroundColor(colors.onSurface)
                            .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
                    }
                } else {
                    ForEach(snapshot.models) { model in
                        ModelCard(model: model, primaryCurrency: snapshot.primaryCurrency)
                    }
                }
            }
            .padding(16)
        }
        .onAppear { loadHeatmapIfNeeded() }
        .onChange(of: state.isLoggedIn) { _ in loadHeatmapIfNeeded() }
        .onChange(of: snapshot.primaryCurrency) { _ in loadHeatmapIfNeeded() }
        .onChange(of: state.annualHeatmap?.year) { _ in loadHeatmapIfNeeded() }
    }

    private func loadHeatmapIfNeeded() {
        let state = appState.state
        if state.isLoggedIn && state.annualHeatmap == nil && !state.annualHeatmapLoading {
            appState.loadAnnualHeatmap(force: false)
        }
    }
}

private struct ModelCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let model: ModelUsage
    let primaryCurrency: String

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 8) {
                    Text(model.model)
                        .appFont(.titleMedium, weight: .semibold)
                        .foregroundColor(colors.onSurface)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(formatMoney(model.costFor(primaryCurrency), currency: primaryCurrency))
                        .appFont(.titleMedium, weight: .bold)
                        .foregroundColor(colors.onSurface)
                }
                if model.costs.count > 1 {
                    Text(model.costs.map { formatMoney($0.amount, currency: $0.currency) }.joined(separator: "  ·  "))
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
                FlatDivider()
                HStack(alignment: .top, spacing: 12) {
                    MetricItem(
                        label: s[S.requests],
                        value: formatCount(model.requests),
                        valueStyle: .bodyLarge,
                        valueWeight: .medium
                    )
                    MetricItem(
                        label: s[S.totalTokens],
                        value: formatToken(model.totalTokens),
                        valueStyle: .bodyLarge,
                        valueWeight: .medium
                    )
                }
                HStack(alignment: .top, spacing: 12) {
                    MetricItem(
                        label: s[S.input],
                        value: formatToken(model.inputTokens),
                        valueStyle: .bodyLarge,
                        valueWeight: .medium
                    )
                    MetricItem(
                        label: s[S.output],
                        value: formatToken(model.outputTokens),
                        valueStyle: .bodyLarge,
                        valueWeight: .medium
                    )
                }
                MetricItem(
                    label: s[S.cacheHit],
                    value: formatToken(model.cacheHitTokens),
                    valueStyle: .bodyLarge,
                    valueWeight: .medium
                )
            }
            .padding(16)
        }
    }
}
