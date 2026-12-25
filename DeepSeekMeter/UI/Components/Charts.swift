import SwiftUI

// MARK: - Ring geometry helper

/// Arc path where 0° is 12 o'clock and positive angles sweep clockwise.
private func ringArcPath(center: CGPoint, radius: CGFloat, startDegrees: Double, sweepDegrees: Double) -> Path {
    var path = Path()
    let sweep = max(-360.0, min(360.0, sweepDegrees))
    guard abs(sweep) > 0.0001, radius > 0 else { return path }
    let steps = max(2, Int(ceil(abs(sweep) / 1.5)))
    for step in 0...steps {
        let angle = (startDegrees + sweep * Double(step) / Double(steps)) * .pi / 180.0
        let point = CGPoint(
            x: center.x + CGFloat(sin(angle)) * radius,
            y: center.y - CGFloat(cos(angle)) * radius
        )
        if step == 0 {
            path.move(to: point)
        } else {
            path.addLine(to: point)
        }
    }
    return path
}

// MARK: - Balance ring

struct BalanceRing: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s

    let rechargeRemaining: Double
    let bonusRemaining: Double
    let used: Double
    let today: Double
    let currency: String
    let rechargeColor: Color
    let bonusColor: Color
    let usedColor: Color
    let todayColor: Color

    private var total: Double { max(rechargeRemaining + bonusRemaining + used, 0.0) }
    private func ratio(_ value: Double) -> Double {
        total > 0 ? min(max(value / total, 0.0), 1.0) : 0.0
    }

    private var accessibilityText: String {
        let base = s.format(S.otherCurrencySummary, [
            "currency": currency,
            "remaining": formatMoney(rechargeRemaining + bonusRemaining, currency: currency),
            "recharge": formatMoney(rechargeRemaining, currency: currency),
            "bonus": formatMoney(bonusRemaining, currency: currency),
            "used": formatMoney(used, currency: currency),
        ])
        return base + ", " + s[S.todayUsage] + ": " + formatMoney(today, currency: currency)
    }

    var body: some View {
        let rechargeRatio = ratio(rechargeRemaining)
        let bonusRatio = ratio(bonusRemaining)
        let usedRatio = ratio(used)
        let todayRatio = ratio(today)
        let usedStartDegrees = 360.0 * (rechargeRatio + bonusRatio)
        let trackColor = colors.surfaceVariant

        ZStack {
            Canvas { context, size in
                let side = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerStroke: CGFloat = 24
                let innerStroke: CGFloat = 11
                let outerRadius = (side - outerStroke) / 2
                let innerInset = outerStroke + innerStroke
                let innerRadius = (side - innerInset * 2) / 2

                let fullOuter = ringArcPath(center: center, radius: outerRadius, startDegrees: 0, sweepDegrees: 360)
                context.stroke(fullOuter, with: .color(trackColor), style: StrokeStyle(lineWidth: outerStroke, lineCap: .butt))

                var startAngle = 0.0
                let rechargeSweep = 360.0 * rechargeRatio
                if rechargeSweep > 0 {
                    context.stroke(
                        ringArcPath(center: center, radius: outerRadius, startDegrees: startAngle, sweepDegrees: rechargeSweep),
                        with: .color(rechargeColor),
                        style: StrokeStyle(lineWidth: outerStroke, lineCap: .butt)
                    )
                }
                startAngle += rechargeSweep
                let bonusSweep = 360.0 * bonusRatio
                if bonusSweep > 0 {
                    context.stroke(
                        ringArcPath(center: center, radius: outerRadius, startDegrees: startAngle, sweepDegrees: bonusSweep),
                        with: .color(bonusColor),
                        style: StrokeStyle(lineWidth: outerStroke, lineCap: .butt)
                    )
                }
                startAngle += bonusSweep
                let usedSweep = 360.0 * usedRatio
                if usedSweep > 0 {
                    context.stroke(
                        ringArcPath(center: center, radius: outerRadius, startDegrees: startAngle, sweepDegrees: usedSweep),
                        with: .color(usedColor),
                        style: StrokeStyle(lineWidth: outerStroke, lineCap: .butt)
                    )
                }

                let fullInner = ringArcPath(center: center, radius: innerRadius, startDegrees: 0, sweepDegrees: 360)
                context.stroke(fullInner, with: .color(trackColor), style: StrokeStyle(lineWidth: innerStroke, lineCap: .butt))
                let todaySweep = 360.0 * todayRatio
                if todaySweep > 0 {
                    context.stroke(
                        ringArcPath(center: center, radius: innerRadius, startDegrees: usedStartDegrees, sweepDegrees: todaySweep),
                        with: .color(todayColor),
                        style: StrokeStyle(lineWidth: innerStroke, lineCap: .butt)
                    )
                }
            }
            .frame(width: 236, height: 236)

            VStack(spacing: 2) {
                Text(formatMoney(rechargeRemaining + bonusRemaining, currency: currency))
                    .appFont(.headlineSmall, weight: .bold)
                    .foregroundColor(colors.onSurface)
                Text(s[S.currentTotalRemaining])
                    .appFont(.labelMedium)
                    .foregroundColor(colors.onSurfaceVariant)
            }
        }
        .frame(width: 236, height: 236)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }
}

struct BalanceLegend: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s

    let rechargeRemaining: Double
    let bonusRemaining: Double
    let used: Double
    let today: Double
    let currency: String
    let rechargeColor: Color
    let bonusColor: Color
    let usedColor: Color
    let todayColor: Color

    var body: some View {
        let remaining = rechargeRemaining + bonusRemaining
        VStack(alignment: .leading, spacing: 9) {
            LegendRow(
                label: s[S.remaining],
                value: formatMoney(remaining, currency: currency),
                color: rechargeColor,
                note: s[S.totalRemainingFormula],
                emphasized: true
            )
            LegendRow(
                label: s[S.rechargeBalance],
                value: formatMoney(rechargeRemaining, currency: currency),
                color: rechargeColor,
                indent: true
            )
            LegendRow(
                label: s[S.bonusBalance],
                value: formatMoney(bonusRemaining, currency: currency),
                color: bonusColor,
                indent: true
            )
            LegendRow(
                label: s[S.used],
                value: formatMoney(used, currency: currency),
                color: usedColor
            )
            LegendRow(
                label: s[S.todayUsage],
                value: formatMoney(today, currency: currency),
                color: todayColor,
                note: s[S.todayIncluded],
                emphasized: true
            )
        }
    }
}

private struct LegendRow: View {
    @Environment(\.appColors) private var colors
    let label: String
    let value: String
    let color: Color
    var note: String? = nil
    var emphasized: Bool = false
    var indent: Bool = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            RoundedRectangle(cornerRadius: 2, style: .circular)
                .fill(color)
                .frame(width: 5, height: emphasized ? 38 : 30)
            Spacer().frame(width: indent ? 20 : 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .appFont(.labelLarge, weight: .medium)
                    .foregroundColor(colors.onSurface)
                if let note = note {
                    Text(note)
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }
            }
            Spacer(minLength: 8)
            Text(value)
                .appFont(.bodyMedium, weight: .semibold)
                .foregroundColor(colors.onSurface)
        }
    }
}

// MARK: - Token trend chart

struct TokenTrendChart: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let points: [TrendPoint]

    var body: some View {
        let maxValue = max(points.map { $0.totalTokens }.max() ?? 0, 1)
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    TrendLegend(label: "\(s[S.input]) (\(s[S.cacheHit])-)", color: ChartColors.cacheMiss)
                    TrendLegend(label: s[S.cacheHit], color: ChartColors.cacheHit)
                    TrendLegend(label: s[S.output], color: ChartColors.output)
                }
            }
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .trailing, spacing: 0) {
                    Text(formatToken(maxValue))
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurface)
                    Spacer()
                    Text("0")
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurface)
                }
                .frame(width: 46, height: 154)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(points) { point in
                            TokenTrendDay(point: point, maxValue: maxValue)
                        }
                    }
                }
            }
        }
    }
}

private struct TokenTrendDay: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let point: TrendPoint
    let maxValue: Int64

    var body: some View {
        let description = "\(point.date.iso), \(s[S.input]) \(formatToken(point.inputTokens)), \(s[S.cacheHit]) \(formatToken(point.promptCacheHitTokens)), \(s[S.output]) \(formatToken(point.outputTokens))"
        VStack(spacing: 0) {
            Canvas { context, size in
                let max = CGFloat(max(maxValue, 1))
                let missHeight = size.height * CGFloat(point.promptCacheMissTokens) / max
                let hitHeight = size.height * CGFloat(point.promptCacheHitTokens) / max
                let outputHeight = size.height * CGFloat(point.outputTokens) / max
                var bottom = size.height
                let segments: [(Color, CGFloat)] = [
                    (ChartColors.cacheMiss, missHeight),
                    (ChartColors.cacheHit, hitHeight),
                    (ChartColors.output, outputHeight),
                ]
                for (color, height) in segments where height > 0 {
                    let rect = CGRect(x: 0, y: bottom - height, width: size.width, height: height)
                    context.fill(Path(rect), with: .color(color))
                    bottom -= height
                }
            }
            .frame(width: 22, height: 136)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .circular))
            Spacer().frame(height: 6)
            Text(String(format: "%02d", point.date.day))
                .appFont(.labelSmall)
                .foregroundColor(colors.onSurface)
        }
        .frame(width: 28)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
    }
}

private struct TrendLegend: View {
    @Environment(\.appColors) private var colors
    let label: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2, style: .circular)
                .fill(color)
                .frame(width: 12, height: 10)
            Text(label)
                .appFont(.labelSmall)
                .foregroundColor(colors.onSurface)
                .fixedSize(horizontal: true, vertical: false)
        }
    }
}

// MARK: - Cost trend chart

struct CostTrendChart: View {
    enum Dimension {
        case apiKey
        case model
        case combined
    }

    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let points: [CostTrendPoint]
    let currency: String
    @State private var dimension: Dimension = .apiKey

    private func values(for point: CostTrendPoint, dimension: Dimension) -> [String: Double] {
        switch dimension {
        case .apiKey: return point.byApiKey
        case .model: return point.byModel
        case .combined: return point.byApiKeyModel
        }
    }

    private var sortedKeys: [String] {
        var seen = Set<String>()
        var all: [String] = []
        for point in points {
            for key in values(for: point, dimension: dimension).keys where !seen.contains(key) {
                seen.insert(key)
                all.append(key)
            }
        }
        return all.sorted()
    }

    private var displayKeys: [String] {
        let keys = sortedKeys
        let totals: [String: Double] = keys.reduce(into: [:]) { result, key in
            result[key] = points.reduce(0.0) { $0 + (values(for: $1, dimension: dimension)[key] ?? 0.0) }
        }
        return keys.sorted { lhs, rhs in
            let lt = totals[lhs] ?? 0.0
            let rt = totals[rhs] ?? 0.0
            if lt != rt { return lt > rt }
            return lhs < rhs
        }
    }

    var body: some View {
        let keys = displayKeys
        let maxValue = max(points.map { $0.total }.max() ?? 0, 0.01)
        let total = points.reduce(0.0) { $0 + $1.total }

        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChipView(title: s[S.byApiKey], selected: dimension == .apiKey) { dimension = .apiKey }
                    FilterChipView(title: s[S.byModel], selected: dimension == .model) { dimension = .model }
                    FilterChipView(title: "API Key × " + s[S.byModel], selected: dimension == .combined) { dimension = .combined }
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(s[S.chartTotal])
                    .appFont(.labelSmall)
                    .foregroundColor(colors.onSurfaceVariant)
                Text(formatMoney(total, currency: currency))
                    .appFont(.titleMedium, weight: .semibold)
                    .foregroundColor(colors.onSurface)
            }
            if total <= 0.0 || keys.isEmpty {
                Text(s[S.noCostData])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(formatAmount(maxValue))
                            .appFont(.labelSmall)
                            .foregroundColor(colors.onSurface)
                        Spacer()
                        Text("0")
                            .appFont(.labelSmall)
                            .foregroundColor(colors.onSurface)
                    }
                    .frame(width: 58, height: 154)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 4) {
                            ForEach(points) { point in
                                CostDayBar(
                                    dateDay: point.date.day,
                                    values: values(for: point, dimension: dimension),
                                    keys: keys,
                                    maxValue: maxValue,
                                    currency: currency
                                )
                            }
                        }
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(keys.enumerated()), id: \.offset) { index, key in
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 2, style: .circular)
                                    .fill(ChartColors.costSeries[index % ChartColors.costSeries.count])
                                    .frame(width: 12, height: 10)
                                Text(key)
                                    .appFont(.labelSmall)
                                    .foregroundColor(colors.onSurface)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct CostDayBar: View {
    @Environment(\.appColors) private var colors
    let dateDay: Int
    let values: [String: Double]
    let keys: [String]
    let maxValue: Double
    let currency: String

    var body: some View {
        let total = values.values.reduce(0.0, +)
        let dayText = String(format: "%02d", dateDay)
        VStack(spacing: 0) {
            Canvas { context, size in
                var bottom = size.height
                for (index, key) in keys.enumerated() {
                    let value = values[key] ?? 0.0
                    let height = size.height * CGFloat(value / maxValue)
                    if height > 0 {
                        let rect = CGRect(x: 0, y: bottom - height, width: size.width, height: height)
                        context.fill(
                            Path(rect),
                            with: .color(ChartColors.costSeries[index % ChartColors.costSeries.count])
                        )
                        bottom -= height
                    }
                }
            }
            .frame(width: 24, height: 136)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .circular))
            Spacer().frame(height: 6)
            Text(dayText)
                .appFont(.labelSmall)
                .foregroundColor(colors.onSurface)
        }
        .frame(width: 30)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(dayText): \(formatMoney(total, currency: currency))")
    }
}

// MARK: - Spending distribution line

struct ConsumptionLineCard: View {
    enum Mode {
        case apiKey
        case model
    }

    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let breakdown: MonthlyConsumptionBreakdown
    @State private var mode: Mode = .apiKey

    var body: some View {
        let items = mode == .apiKey ? breakdown.byApiKey : breakdown.byModel
        let total = items.reduce(0.0) { $0 + $1.amount }
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(s[S.consumptionLineTitle])
                    .appFont(.titleMedium, weight: .semibold)
                    .foregroundColor(colors.onSurface)
                Text(s[S.consumptionLineDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChipView(title: s[S.byApiKey], selected: mode == .apiKey) { mode = .apiKey }
                        FilterChipView(title: s[S.byModel], selected: mode == .model) { mode = .model }
                    }
                }
                SegmentedCostLine(items: items, total: total, currency: breakdown.currency)
                if total > 0.0 && !items.isEmpty {
                    TwoColumnRows(items: items, horizontalSpacing: 12) { item in
                        let index = items.firstIndex(of: item) ?? 0
                        ConsumptionLegendItem(item: item, index: index, total: total, currency: breakdown.currency)
                    }
                }
            }
            .padding(16)
        }
    }
}

private struct SegmentedCostLine: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let items: [CostBreakdownItem]
    let total: Double
    let currency: String

    private var accessibilityDescription: String {
        if total > 0.0 {
            return items
                .map { "\($0.label): \(formatMoney($0.amount, currency: currency))" }
                .joined(separator: ", ")
        }
        return s[S.noCostData]
    }

    var body: some View {
        Canvas { context, size in
            let fullRect = CGRect(origin: .zero, size: size)
            if total <= 0.0 || items.isEmpty {
                context.fill(Path(fullRect), with: .color(colors.surfaceVariant))
                return
            }
            var startX: CGFloat = 0
            for (index, item) in items.enumerated() {
                let width: CGFloat
                if index == items.count - 1 {
                    width = size.width - startX
                } else {
                    width = size.width * CGFloat(min(max(item.amount / total, 0.0), 1.0))
                }
                if width > 0 {
                    let rect = CGRect(x: startX, y: 0, width: width, height: size.height)
                    context.fill(
                        Path(rect),
                        with: .color(ChartColors.series[index % ChartColors.series.count])
                    )
                    startX += width
                }
            }
        }
        .frame(height: 18)
        .background(colors.surfaceVariant)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .circular))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }
}

private struct ConsumptionLegendItem: View {
    @Environment(\.appColors) private var colors
    let item: CostBreakdownItem
    let index: Int
    let total: Double
    let currency: String

    var body: some View {
        let percent = total > 0.0 ? item.amount / total * 100.0 : 0.0
        HStack(spacing: 6) {
            Circle()
                .fill(ChartColors.series[index % ChartColors.series.count])
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.label)
                    .appFont(.labelSmall)
                    .foregroundColor(colors.onSurface)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("\(formatMoney(item.amount, currency: currency)) · \(formatPercent1(percent))%")
                    .appFont(.labelSmall)
                    .foregroundColor(colors.onSurfaceVariant)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
    }
}

// MARK: - Annual heatmap

struct AnnualHeatmapCard: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    let state: MainUiState
    let onLoad: (Bool) -> Void

    var body: some View {
        SurfaceCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(s[S.heatmapTitle])
                    .appFont(.titleMedium, weight: .semibold)
                    .foregroundColor(colors.onSurface)
                Text(s[S.heatmapDesc])
                    .appFont(.bodySmall)
                    .foregroundColor(colors.onSurfaceVariant)
                if state.annualHeatmapLoading && state.annualHeatmap == nil {
                    ProgressView()
                        .tint(colors.primary)
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else if let error = state.annualHeatmapError, state.annualHeatmap == nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error)
                            .appFont(.bodyMedium)
                            .foregroundColor(colors.error)
                        PrimaryButton(title: s[S.retry]) { onLoad(true) }
                    }
                } else if let heatmap = state.annualHeatmap {
                    AnnualCalendarHeatmap(heatmap: heatmap, languageCode: state.settings.languageCode)
                    if state.annualHeatmapLoading {
                        ProgressView()
                            .tint(colors.primary)
                            .scaleEffect(0.8)
                    }
                } else {
                    PrimaryButton(title: s[S.retry]) { onLoad(true) }
                }
            }
            .padding(16)
        }
    }
}

struct AnnualCalendarHeatmap: View {
    @Environment(\.appColors) private var colors
    @Environment(\.appStrings) private var s
    @Environment(\.appFont) private var fontTheme
    let heatmap: AnnualCostHeatmap
    let languageCode: String

    private var maxAmount: Double {
        max(heatmap.days.map { $0.amount }.max() ?? 0.0, 0.0)
    }

    private var startOffset: Int {
        LocalDay(year: heatmap.year, month: 1, day: 1).weekdayMondayFirst
    }

    private var weeks: Int {
        max(1, (startOffset + heatmap.days.count + 6) / 7)
    }

    private var totalAmount: Double {
        heatmap.days.reduce(0.0) { $0 + $1.amount }
    }

    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 2
            let labelHeight: CGFloat = 16
            let cell = min(max((geo.size.width - gap * CGFloat(weeks - 1)) / CGFloat(weeks), 3), 14)
            let step = cell + gap
            let mapWidth = cell * CGFloat(weeks) + gap * CGFloat(weeks - 1)
            let mapHeight = labelHeight + step * 7 - gap

            VStack(spacing: 8) {
                Canvas { context, size in
                    let monthFormatter = DateFormatter()
                    monthFormatter.locale = Locale(identifier: languageCode)
                    monthFormatter.dateFormat = "MMM"
                    let lastDate = heatmap.days.last?.date
                    for month in 1...12 {
                        let monthDate = LocalDay(year: heatmap.year, month: month, day: 1)
                        guard let lastDate = lastDate, monthDate <= lastDate else { continue }
                        let index = startOffset + monthDate.dayOfYear - 1
                        let column = index / 7
                        let x = CGFloat(column) * step
                        let resolved = context.resolve(
                            Text(monthFormatter.string(from: monthDate.startOfDay))
                                .font(.system(size: 9))
                                .foregroundColor(colors.onSurfaceVariant)
                        )
                        let textSize = resolved.measure(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
                        if x + textSize.width <= size.width + 1 {
                            context.draw(resolved, at: CGPoint(x: x, y: 0), anchor: .topLeading)
                        }
                    }

                    for day in heatmap.days {
                        let index = startOffset + day.date.dayOfYear - 1
                        let column = index / 7
                        let row = index % 7
                        let level: Int
                        if day.amount <= 0.0 || maxAmount <= 0.0 {
                            level = 0
                        } else {
                            level = min(max(1 + Int(day.amount / maxAmount * 3.999), 1), 4)
                        }
                        let rect = CGRect(
                            x: CGFloat(column) * step,
                            y: labelHeight + CGFloat(row) * step,
                            width: cell,
                            height: cell
                        )
                        let path = Path(roundedRect: rect, cornerRadius: cell * 0.22)
                        context.fill(path, with: .color(ChartColors.heatmapBlues[level]))
                    }
                }
                .frame(width: mapWidth, height: mapHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(s[S.heatmapTitle]): \(heatmap.year), \(formatMoney(totalAmount, currency: heatmap.currency))")

                HStack {
                    Text(s[S.heatmapLess])
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurfaceVariant)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(0..<ChartColors.heatmapBlues.count, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 3, style: .circular)
                                .fill(ChartColors.heatmapBlues[index])
                                .frame(width: 12, height: 12)
                        }
                    }
                    Spacer()
                    Text(s[S.heatmapMore])
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurfaceVariant)
                }

                HStack {
                    Text("\(heatmap.year)")
                        .appFont(.labelSmall)
                        .foregroundColor(colors.onSurfaceVariant)
                    Spacer()
                    Text(formatMoney(totalAmount, currency: heatmap.currency))
                        .appFont(.titleSmall, weight: .semibold)
                        .foregroundColor(colors.onSurface)
                }
            }
            .frame(width: geo.size.width)
        }
        // Max cell size is 14pt, so the tallest possible map is 126pt plus the
        // two legend rows (whose height follows the global font scale).
        .frame(height: 126 + 8 + (16 * fontTheme.scale) + 8 + (20 * fontTheme.scale) + 8)
    }
}
