import SwiftUI

struct StatusScreen: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s

    var body: some View {
        let state = appState.state
        if let status = state.serviceStatus {
            statusList(status: status, loading: state.statusLoading)
        } else {
            ZStack {
                colors.background
                VStack(spacing: 12) {
                    if state.statusLoading {
                        ProgressView()
                            .tint(colors.primary)
                    } else {
                        Text(state.statusError ?? s[S.statusUnavailable])
                            .appFont(.bodyMedium)
                            .foregroundColor(colors.onSurface)
                        PrimaryButton(title: s[S.retry]) {
                            appState.refreshStatus()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func statusList(status: DeepSeekServiceStatus, loading: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(s[S.statusPage])
                        .appFont(.titleLarge, weight: .bold)
                        .foregroundColor(colors.onSurface)
                    Text(s[S.statusDescription])
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
                OverallStatusCard(status: status, loading: loading) {
                    appState.refreshStatus()
                }
                if !status.sections.isEmpty || !status.ungroupedComponents.isEmpty {
                    SectionTitle(title: s[S.components])
                    ForEach(status.ungroupedComponents) { component in
                        ComponentCard(component: component)
                    }
                    ForEach(status.sections) { section in
                        SectionTitle(title: section.name)
                        ForEach(section.components) { component in
                            ComponentCard(component: component)
                        }
                    }
                }
                SectionTitle(title: s[S.activeIncidents])
                if status.activeIncidents.isEmpty {
                    EmptyState(text: s[S.noActiveIncidents])
                } else {
                    ForEach(status.activeIncidents) { incident in
                        IncidentCard(incident: incident, compact: false)
                    }
                }
                SectionTitle(title: s[S.recentIncidents])
                if status.recentIncidents.isEmpty {
                    EmptyState(text: s[S.noRecentIncidents])
                } else {
                    ForEach(status.recentIncidents) { incident in
                        IncidentCard(incident: incident, compact: true)
                    }
                }
            }
            .padding(16)
        }
    }
}

private func healthColor(_ health: ServiceHealth) -> Color {
    switch health {
    case .operational: return Color(hex: 0xFF15803D)
    case .degraded: return Color(hex: 0xFFB45309)
    case .maintenance: return Color(hex: 0xFF0369A1)
    case .partialOutage: return Color(hex: 0xFFC2410C)
    case .fullOutage: return Color(hex: 0xFFB91C1C)
    case .unknown: return Color(hex: 0xFF6B7280)
    }
}

private func healthLabel(_ health: ServiceHealth, strings: AppStrings) -> String {
    switch health {
    case .operational: return strings[S.allOperational]
    case .degraded: return strings[S.degraded]
    case .partialOutage: return strings[S.partialOutage]
    case .fullOutage: return strings[S.fullOutage]
    case .maintenance: return strings[S.maintenance]
    case .unknown: return strings[S.statusUnknown]
    }
}

private struct OverallStatusCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let status: DeepSeekServiceStatus
    let loading: Bool
    let onRefresh: () -> Void

    var body: some View {
        let color = healthColor(status.overall)
        SurfaceCard(color: color.opacity(0.10)) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        CircleDot(color: color, size: 12)
                        Text(healthLabel(status.overall, strings: s))
                            .appFont(.titleMedium, weight: .bold)
                            .foregroundColor(color)
                    }
                    Text(s.format(S.lastChecked, ["0": formatTime(status.lastUpdated)]))
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PrimaryButton(
                    title: loading ? s[S.refreshing] : s[S.refresh],
                    enabled: !loading,
                    action: onRefresh
                )
            }
            .padding(16)
        }
    }
}

private struct ComponentCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let component: StatusComponent

    var body: some View {
        let color = healthColor(component.health)
        SurfaceCard {
            HStack(alignment: .center, spacing: 10) {
                CircleDot(color: color, size: 9)
                VStack(alignment: .leading, spacing: 2) {
                    Text(component.name)
                        .appFont(.bodyMedium, weight: .semibold)
                        .foregroundColor(colors.onSurface)
                    if let uptime = component.uptimePercent {
                        Text("\(s[S.uptime]): \(formatPercent2(uptime))%")
                            .appFont(.labelSmall)
                            .foregroundColor(colors.onSurfaceVariant)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(healthLabel(component.health, strings: s))
                    .appFont(.labelMedium)
                    .foregroundColor(color)
            }
            .padding(14)
        }
    }
}

private struct IncidentCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let incident: StatusIncident
    let compact: Bool

    private var dateText: String {
        if let epoch = incident.startEpochSecond ?? incident.closeEpochSecond {
            return formatIncidentDate(epoch)
        }
        return ""
    }

    var body: some View {
        let color = healthColor(incident.health)
        SurfaceCard(color: color.opacity(0.07)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    CircleDot(color: color, size: 10)
                    Text(healthLabel(incident.health, strings: s))
                        .appFont(.labelMedium, weight: .semibold)
                        .foregroundColor(color)
                    if !dateText.isEmpty {
                        Text(dateText)
                            .appFont(.labelSmall)
                            .foregroundColor(colors.onSurfaceVariant)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Text(incident.title)
                    .appFont(.bodyMedium, weight: .semibold)
                    .foregroundColor(colors.onSurface)
                Text(incident.status.uppercased())
                    .appFont(.labelSmall)
                    .foregroundColor(colors.onSurfaceVariant)
                if !compact && !incident.description.isEmpty {
                    Text(incident.description)
                        .appFont(.bodySmall)
                        .foregroundColor(colors.onSurfaceVariant)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !incident.affectedComponents.isEmpty {
                    Text(incident.affectedComponents.joined(separator: " · "))
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
            }
            .padding(14)
        }
    }
}

private struct SectionTitle: View {
    @Environment(\.appColors) private var colors
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlatDivider()
                .padding(.top, 4)
            Text(title)
                .appFont(.titleMedium, weight: .semibold)
                .foregroundColor(colors.onSurface)
        }
    }
}

private struct EmptyState: View {
    @Environment(\.appColors) private var colors
    let text: String

    var body: some View {
        Text(text)
            .appFont(.bodySmall)
            .foregroundColor(colors.onSurfaceVariant)
    }
}
