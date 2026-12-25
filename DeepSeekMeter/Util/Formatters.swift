import Foundation
import CryptoKit

private let posixLocale = Locale(identifier: "en_US_POSIX")

private let moneyFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.locale = Locale.current
    formatter.numberStyle = .decimal
    formatter.minimumFractionDigits = 2
    formatter.maximumFractionDigits = 2
    formatter.usesGroupingSeparator = true
    return formatter
}()

private let countFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.locale = Locale.current
    formatter.numberStyle = .decimal
    formatter.minimumFractionDigits = 0
    formatter.maximumFractionDigits = 0
    formatter.usesGroupingSeparator = true
    return formatter
}()

private let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = posixLocale
    formatter.dateFormat = "HH:mm:ss"
    return formatter
}()

private let incidentDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = posixLocale
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    return formatter
}()

func formatMoney(_ value: Double, currency: String) -> String {
    let code = currency.uppercased()
    let symbol: String
    switch code {
    case "CNY": symbol = "¥"
    case "USD": symbol = "$"
    default: symbol = ""
    }
    let number = moneyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    return symbol.isEmpty ? "\(number) \(code)" : "\(symbol)\(number)"
}

func formatAmount(_ value: Double) -> String {
    moneyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
}

func formatToken(_ value: Int64) -> String {
    if value >= 1_000_000_000 {
        return String(format: "%.2fB", locale: posixLocale, Double(value) / 1_000_000_000.0)
    }
    if value >= 1_000_000 {
        return String(format: "%.2fM", locale: posixLocale, Double(value) / 1_000_000.0)
    }
    if value >= 1_000 {
        return String(format: "%.1fK", locale: posixLocale, Double(value) / 1_000.0)
    }
    return String(value)
}

func formatCount(_ value: Int64) -> String {
    countFormatter.string(from: NSNumber(value: value)) ?? String(value)
}

func formatTime(_ date: Date) -> String {
    timeFormatter.string(from: date)
}

func formatIncidentDate(_ epoch: Int64) -> String {
    incidentDateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(epoch)))
}

func formatPercent1(_ value: Double) -> String {
    String(format: "%.1f", locale: posixLocale, value)
}

func formatPercent2(_ value: Double) -> String {
    String(format: "%.2f", locale: posixLocale, value)
}

func colorToHex(_ value: UInt32) -> String {
    String(format: "#%06X", value & 0xFFFFFF)
}

func parseHexColor(_ value: String) -> UInt32? {
    var hex = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if hex.hasPrefix("#") { hex.removeFirst() }
    guard hex.count == 6, let rgb = UInt32(hex, radix: 16) else { return nil }
    return 0xFF000000 | rgb
}

func sha256Hex(_ text: String) -> String {
    SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
}
