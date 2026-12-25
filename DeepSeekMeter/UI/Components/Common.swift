import SwiftUI

// MARK: - Card

/// Flat Material-3-style card: no shadow, surface fill, 12pt rounded corners.
struct SurfaceCard<Content: View>: View {
    @Environment(\.appColors) private var colors
    var cornerRadius: CGFloat = 12
    var color: Color? = nil
    let content: Content

    init(cornerRadius: CGFloat = 12, color: Color? = nil, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.color = color
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color ?? colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .circular))
    }
}

struct FlatDivider: View {
    @Environment(\.appColors) private var colors

    var body: some View {
        Rectangle()
            .fill(colors.outlineVariant)
            .frame(height: 1)
    }
}

// MARK: - Buttons

struct PrimaryButton: View {
    @Environment(\.appColors) private var colors
    let title: String
    var systemImage: String? = nil
    var enabled: Bool = true
    var fullWidth: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .regular))
                }
                Text(title)
                    .appFont(.labelLarge, weight: .medium)
            }
            .foregroundColor(colors.onPrimary)
            .padding(.horizontal, 24)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .circular)
                    .fill(colors.primary)
            )
            .opacity(enabled ? 1.0 : 0.38)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct SecondaryButton: View {
    @Environment(\.appColors) private var colors
    let title: String
    var systemImage: String? = nil
    var trailingChevron: Bool = false
    var enabled: Bool = true
    var fullWidth: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .regular))
                }
                Text(title)
                    .appFont(.labelLarge, weight: .medium)
                if trailingChevron {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .foregroundColor(colors.primary)
            .padding(.horizontal, 24)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 40)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .circular)
                    .stroke(colors.outline, lineWidth: 1)
            )
            .opacity(enabled ? 1.0 : 0.38)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct LinkButton: View {
    @Environment(\.appColors) private var colors
    let title: String
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .appFont(.labelLarge, weight: .medium)
                .foregroundColor(colors.primary)
                .padding(.horizontal, 12)
                .frame(minHeight: 40)
                .opacity(enabled ? 1.0 : 0.38)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

// MARK: - Filter chip

struct FilterChipView: View {
    @Environment(\.appColors) private var colors
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .appFont(.labelLarge, weight: .medium)
                .foregroundColor(selected ? colors.onSecondaryContainer : colors.onSurface)
                .padding(.horizontal, 16)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .circular)
                        .fill(selected ? colors.secondaryContainer : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .circular)
                        .stroke(selected ? Color.clear : colors.outline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Small building blocks

struct CircleDot: View {
    let color: Color
    var size: CGFloat = 10

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
    }
}

struct MetricItem: View {
    @Environment(\.appColors) private var colors
    let label: String
    let value: String
    var labelStyle: AppTextStyle = .labelMedium
    var valueStyle: AppTextStyle = .titleMedium
    var valueWeight: Font.Weight = .semibold

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .appFont(labelStyle)
                .foregroundColor(colors.onSurfaceVariant)
            Text(value)
                .appFont(valueStyle, weight: valueWeight)
                .foregroundColor(colors.onSurface)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Outlined input field with the label floating on the top border.
struct BorderedTextField: View {
    @Environment(\.appColors) private var colors
    let label: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default
    var uppercase: Bool = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextField("", text: $text)
                .appFont(.bodyLarge)
                .foregroundColor(colors.onSurface)
                .keyboardType(keyboardType)
                .textInputAutocapitalization(uppercase ? .characters : .never)
                .disableAutocorrection(true)
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .circular)
                        .stroke(colors.outline, lineWidth: 1)
                )
            Text(label)
                .appFont(.labelSmall)
                .foregroundColor(colors.onSurfaceVariant)
                .padding(.horizontal, 4)
                .background(colors.surface)
                .padding(.leading, 10)
                .offset(y: -8)
        }
    }
}

struct SwitchRow: View {
    @Environment(\.appColors) private var colors
    let label: String
    let isOn: Bool
    let onChange: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .appFont(.bodyLarge)
                .foregroundColor(colors.onSurface)
            Spacer(minLength: 8)
            Toggle("", isOn: Binding(get: { isOn }, set: { onChange($0) }))
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: colors.primary))
        }
    }
}

struct DropdownOption: Identifiable {
    let id: String
    let label: String
}

/// Flat dropdown: an outlined button that expands a list below it (like the
/// Android DropdownMenu, without extra animation).
struct DropdownSelector: View {
    @Environment(\.appColors) private var colors
    let selectedId: String
    let options: [DropdownOption]
    let onSelect: (String) -> Void
    @State private var expanded = false

    private var selectedLabel: String {
        options.first(where: { $0.id == selectedId })?.label ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SecondaryButton(title: selectedLabel, trailingChevron: true) {
                expanded.toggle()
            }
            if expanded {
                VStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                        if index > 0 {
                            FlatDivider().padding(.horizontal, 12)
                        }
                        Button {
                            expanded = false
                            onSelect(option.id)
                        } label: {
                            Text(option.label)
                                .appFont(.bodyLarge, weight: option.id == selectedId ? .semibold : .regular)
                                .foregroundColor(option.id == selectedId ? colors.primary : colors.onSurface)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(colors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .circular)
                        .stroke(colors.outlineVariant, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .circular))
            }
        }
    }
}

struct WidthPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    /// Reports the view's laid-out width (used for adaptive layouts such as
    /// the wide balance card).
    func readWidth(onChange: @escaping (CGFloat) -> Void) -> some View {
        background(
            GeometryReader { geometry in
                Color.clear.preference(key: WidthPreferenceKey.self, value: geometry.size.width)
            }
        )
        .onPreferenceChange(WidthPreferenceKey.self, perform: onChange)
    }
}

/// Two-column rows used by legend lists; mirrors Compose's `items.chunked(2)`.
struct TwoColumnRows<Item: Identifiable, ItemView: View>: View {
    let items: [Item]
    var horizontalSpacing: CGFloat = 12
    @ViewBuilder let itemView: (Item) -> ItemView

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(stride(from: 0, to: items.count, by: 2)), id: \.self) { index in
                HStack(alignment: .top, spacing: horizontalSpacing) {
                    itemView(items[index])
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if index + 1 < items.count {
                        itemView(items[index + 1])
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}
