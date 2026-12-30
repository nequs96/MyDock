import SwiftUI

extension MyDockSettingsPage {
    /// Each category keeps one color across the sidebar, header and cards.
    var islandTint: Color {
        switch self {
        case .dock: Color(red: 0.24, green: 0.52, blue: 0.95)
        case .appearance: Color(red: 0.62, green: 0.40, blue: 0.90)
        case .behavior: Color(red: 0.95, green: 0.55, blue: 0.20)
        case .general: Color(red: 0.48, green: 0.51, blue: 0.58)
        case .shortcuts: Color(red: 0.12, green: 0.66, blue: 0.68)
        case .integrations: Color(red: 0.22, green: 0.68, blue: 0.42)
        case .permissions: Color(red: 0.90, green: 0.36, blue: 0.55)
        }
    }
}

/// A solid colored disc with a white symbol. Decorative: the adjacent text carries the meaning.
struct SettingsDisc: View {
    var symbol: String
    var color: Color
    var size: CGFloat = 28
    var body: some View {
        Circle().fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.46, weight: .semibold)).foregroundStyle(.white))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The settings counterpart of a Dock island: one floating card with its own big title.
/// Its `id` is the title, which search results scroll to.
struct SettingsCard<Content: View>: View {
    var title: String
    var symbol: String
    var tint: Color
    var subtitle: String?
    @ViewBuilder var content: Content
    @DockAccessibilityStyle() private var accessibility

    init(_ title: String, symbol: String, tint: Color, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            VStack(alignment: .leading, spacing: 12) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .toggleStyle(SettingsSwitchStyle())
                .controlSize(.small)
                .buttonStyle(DockButtonStyle())
                .textFieldStyle(DockTextFieldStyle())
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DockDesign.card, in: shape)
        .overlay(shape.strokeBorder(DockDesign.Outline.color(accessibility.contrast),
                                    lineWidth: DockDesign.Outline.controlWidth(accessibility.contrast)))
        .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
        .id(title)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: DockDesign.Radius.stage, style: .continuous) }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            SettingsDisc(symbol: symbol, color: tint, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 17, weight: .bold, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(DockDesign.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct SettingsHero: View {
    var page: MyDockSettingsPage
    var body: some View {
        HStack(spacing: 16) {
            SettingsDisc(symbol: page.symbol, color: page.islandTint, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(page.title).font(.system(size: 32, weight: .heavy, design: .rounded))
                    .accessibilityAddTraits(.isHeader)
                Text(page.designDescription).font(DockDesign.body).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 4)
    }
}

/// The scrolling column every settings page uses.
struct SettingsColumn<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        DockScrollView {
            VStack(alignment: .leading, spacing: 18) { content }
                .padding(24)
                .frame(maxWidth: DockDesign.settingsWidth)
                .frame(maxWidth: .infinity, alignment: .top)
        }
    }
}

struct SettingsNote: View {
    var text: String
    var color: Color = .secondary
    init(_ text: String, color: Color = .secondary) {
        self.text = text
        self.color = color
    }
    var body: some View {
        Text(text).font(DockDesign.caption).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Small rounded-bold label for a group of controls inside a card.
struct SettingsGroupTitle: View {
    var title: String
    var value: String?
    init(_ title: String, value: String? = nil) {
        self.title = title
        self.value = value
    }
    var body: some View {
        HStack {
            Text(title).font(.system(size: 13, weight: .semibold, design: .rounded))
            Spacer(minLength: 8)
            if let value { Text(value).font(DockDesign.caption).monospacedDigit().foregroundStyle(.secondary) }
        }
    }
}

/// A selectable card: drawn picture on top, name below.
struct SettingsChoiceCard<Picture: View>: View {
    var title: String
    var detail: String?
    var selected: Bool
    var action: () -> Void
    @ViewBuilder var picture: Picture
    @State private var hovered = false
    @Environment(\.isEnabled) private var enabled
    @DockAccessibilityStyle() private var accessibility

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                picture
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(spacing: 2) {
                    Text(title).font(.system(size: 12, weight: selected ? .bold : .medium, design: .rounded))
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    if let detail {
                        Text(detail).font(.system(size: 10)).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).lineLimit(2)
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .top)
            .background(background, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: borderWidth))
            .overlay(alignment: .topTrailing) { checkmark }
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 18, style: .continuous) }
    private var background: Color {
        if selected { return DockDesign.accent.opacity(0.12) }
        return hovered && enabled ? DockDesign.fillHover : DockDesign.fill
    }
    private var border: Color {
        if selected { return DockDesign.accent }
        return accessibility.contrast == .increased ? DockDesign.Outline.color(accessibility.contrast) : .clear
    }
    private var borderWidth: CGFloat { selected ? 2 : 1 }

    @ViewBuilder private var checkmark: some View {
        if selected {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 15))
                .foregroundStyle(.white, DockDesign.accent)
                .padding(5)
                .accessibilityHidden(true)
        }
    }
}

/// A wrapping grid of choice cards, the visual replacement for menus and segmented text.
struct SettingsChoiceGrid<Value: Hashable, Picture: View>: View {
    var label: String
    var options: [Value]
    var selection: Value?
    var minimumWidth: CGFloat = 112
    var title: (Value) -> String
    var detail: (Value) -> String? = { _ in nil }
    var isAvailable: (Value) -> Bool = { _ in true }
    var select: (Value) -> Void
    @ViewBuilder var picture: (Value) -> Picture

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minimumWidth), spacing: 10, alignment: .top)],
                  alignment: .leading, spacing: 10) {
            ForEach(options, id: \.self) { option in
                SettingsChoiceCard(title: title(option), detail: detail(option), selected: option == selection,
                                   action: { select(option) }, picture: { picture(option) })
                    .disabled(!isAvailable(option))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct SettingsSliderRow: View {
    var title: String
    var valueLabel: String
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double
    var editingChanged: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 4) {
            SettingsGroupTitle(title, value: valueLabel)
            Slider(value: $value, in: range, step: step, onEditingChanged: editingChanged)
                .accessibilityLabel(title)
                .accessibilityValue(valueLabel)
        }
    }
}

struct SettingsColorChoice: Identifiable {
    var name: String
    var hex: String?
    var id: String { name }
}

/// Round color swatches, with a first "automatic" swatch and an optional custom picker.
struct SettingsSwatchRow: View {
    var label: String
    var choices: [SettingsColorChoice]
    var selectedHex: String?
    var select: (String?) -> Void
    var custom: Binding<Color>?

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 34, maximum: 34), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(choices) { choice in swatch(choice) }
            if let custom {
                ColorPicker(label + ", custom color", selection: custom, supportsOpacity: false)
                    .labelsHidden().frame(width: 34, height: 30)
                    .help("Custom color")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func swatch(_ choice: SettingsColorChoice) -> some View {
        let selected = choice.hex?.uppercased() == selectedHex?.uppercased()
        return Button { select(choice.hex) } label: {
            ZStack {
                if let color = Color(dockHex: choice.hex) {
                    Circle().fill(color)
                } else {
                    Circle().fill(DockDesign.fill)
                    Text("A").font(.system(size: 12, weight: .bold, design: .rounded))
                }
                Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5)
            }
            .frame(width: 24, height: 24)
            .padding(4)
            .overlay(Circle().strokeBorder(selected ? DockDesign.accent : .clear, lineWidth: 2))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(choice.name)
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A quieter island nested inside a card.
struct SettingsTile: ViewModifier {
    @DockAccessibilityStyle() private var accessibility
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content.padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DockDesign.fill, in: shape)
            .overlay(shape.strokeBorder(accessibility.contrast == .increased ? DockDesign.Outline.color(accessibility.contrast) : Color.clear,
                                        lineWidth: 1))
    }
}

extension View {
    func settingsTile() -> some View { modifier(SettingsTile()) }
}
