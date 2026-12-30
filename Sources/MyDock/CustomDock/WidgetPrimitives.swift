import SwiftUI

private struct WidgetLayoutKey: EnvironmentKey { static let defaultValue: WidgetLayout = .standard }
private struct WidgetIconAppearanceKey: EnvironmentKey { static let defaultValue: WidgetIconAppearance = .soft }
extension EnvironmentValues {
    var widgetLayout: WidgetLayout { get { self[WidgetLayoutKey.self] } set { self[WidgetLayoutKey.self] = newValue } }
    var widgetIconAppearance: WidgetIconAppearance { get { self[WidgetIconAppearanceKey.self] } set { self[WidgetIconAppearanceKey.self] = newValue } }
}

/// Shared spacing, type and surfaces for widget popouts and detail views.
enum WidgetStyle {
    static let sectionSpacing: CGFloat = 14
    static let insetRadius: CGFloat = 18
    static let cardRadius: CGFloat = 24
    static let insetPadding: CGFloat = 14
    static let hero = Font.system(size: 48, weight: .bold, design: .rounded)
    static let value = Font.system(size: 24, weight: .bold, design: .rounded)
    static func numeral(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
}

extension View {
    /// The one quiet container used inside widget popouts.
    func widgetInset(padding: CGFloat = WidgetStyle.insetPadding, selected: Bool = false) -> some View {
        self.padding(padding)
            .background(selected ? DockDesign.selection : WidgetDesign.inset,
                        in: RoundedRectangle(cornerRadius: WidgetStyle.insetRadius, style: .continuous))
    }
}

struct WidgetEmptyState: View {
    var symbol: String
    var title: String
    var detail: String? = nil
    var minHeight: CGFloat = 96
    var body: some View {
        VStack(spacing: 8) {
            IslandGlyph(symbol: symbol, color: .secondary, size: 56)
            Text(title).font(.system(size: 15, weight: .bold, design: .rounded)).multilineTextAlignment(.center)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .padding(.vertical, 12)
        .padding(.horizontal, 12)
    }
}

/// Stale-data and error line, shown as a tinted banner.
struct WidgetNotice: View {
    var message: String
    var symbol = "exclamationmark.triangle"
    var tint: Color = .orange
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            Text(message).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: WidgetStyle.insetRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Round icon or text action for list rows.
struct WidgetRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { RowBody(configuration: configuration) }
    private struct RowBody: View {
        let configuration: ButtonStyle.Configuration
        @Environment(\.isEnabled) private var enabled
        @State private var hovered = false
        var body: some View {
            let shape = Capsule()
            let fill: Color = configuration.isPressed ? DockDesign.fillHover : hovered && enabled ? DockDesign.fill : Color.clear
            configuration.label
                .foregroundStyle(configuration.role == .destructive ? Color.red : Color.secondary)
                .frame(minWidth: 30, minHeight: 30)
                .background(fill, in: shape)
                .opacity(enabled ? 1 : 0.35)
                .contentShape(shape)
                .onHover { hovered = $0 }
        }
    }
}

/// Collapses secondary settings and footnotes so readings lead the popout.
struct WidgetDisclosure<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        } label: {
            Text(title).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(WidgetDesign.inset, in: RoundedRectangle(cornerRadius: WidgetStyle.insetRadius, style: .continuous))
    }
}

// MARK: - Island building blocks

/// Bare face symbol that follows the widget's Icon appearance choice.
struct IslandSymbol: View {
    var symbol: String
    var color: Color
    var size: CGFloat = 13
    @Environment(\.widgetIconAppearance) private var appearance
    var body: some View {
        Image(systemName: appearance == .outline ? symbol.replacingOccurrences(of: ".fill", with: "") : symbol)
            .font(.system(size: size, weight: appearance == .outline ? .regular : .bold))
            .foregroundStyle(appearance == .mono || appearance == .outline ? Color.primary.opacity(0.75) : color)
            .accessibilityHidden(true)
    }
}

/// Round symbol mark. The Icon appearance setting chooses solid, tinted, neutral or outlined.
struct IslandGlyph: View {
    var symbol: String
    var color: Color = .accentColor
    var size: CGFloat = 40
    @Environment(\.widgetIconAppearance) private var appearance
    private var plate: Color {
        switch appearance {
        case .accent: color
        case .soft: color.opacity(0.16)
        case .mono: Color.primary.opacity(0.08)
        case .outline: .clear
        }
    }
    private var ink: Color {
        switch appearance {
        case .accent: .white
        case .soft: color
        case .mono, .outline: Color.primary.opacity(0.75)
        }
    }
    var body: some View {
        Circle().fill(plate)
            .overlay(Circle().strokeBorder(appearance == .outline ? Color.primary.opacity(0.3) : Color.clear, lineWidth: 1.5))
            .overlay(Image(systemName: appearance == .outline ? symbol.replacingOccurrences(of: ".fill", with: "") : symbol)
                .font(.system(size: size * 0.42, weight: appearance == .outline ? .regular : .semibold)).foregroundStyle(ink))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Small section caption.
struct IslandLabel: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The large soft card that groups popout content.
struct WidgetIslandCard<Content: View>: View {
    var title: String? = nil
    var padding: CGFloat = 16
    var tint: Color? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { IslandLabel(title) }
            content
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.map { $0.opacity(0.12) } ?? WidgetDesign.inset,
                    in: RoundedRectangle(cornerRadius: WidgetStyle.cardRadius, style: .continuous))
    }
}

/// One big number, an optional unit and a short caption.
struct IslandHero: View {
    var value: String
    var unit: String? = nil
    var caption: String? = nil
    var size: CGFloat = 56
    var color: Color = .primary
    var alignment: HorizontalAlignment = .center
    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value).font(WidgetStyle.numeral(size)).monospacedDigit().foregroundStyle(color)
                    .lineLimit(1).minimumScaleFactor(0.4)
                if let unit {
                    Text(unit).font(.system(size: max(13, size * 0.3), weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary).lineLimit(1)
                }
            }
            if let caption {
                Text(caption).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Large progress ring with free content in the middle.
struct IslandRingHero<Center: View>: View {
    var fraction: Double
    var color: Color
    var size: CGFloat = 184
    var lineWidth: CGFloat = 16
    @ViewBuilder var center: Center
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.08), lineWidth: lineWidth)
            Circle().trim(from: 0, to: CGFloat(min(1, max(0, fraction))))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) { center }.padding(.horizontal, lineWidth + 8)
        }
        .frame(width: size, height: size)
        .padding(.vertical, lineWidth / 2)
        .frame(maxWidth: .infinity)
    }
}

/// Small titled reading used in grids.
struct IslandStatTile: View {
    var title: String
    var value: String
    var symbol: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).accessibilityHidden(true) }
            Text(value).font(WidgetStyle.numeral(20)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text(title).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WidgetDesign.inset, in: RoundedRectangle(cornerRadius: WidgetStyle.insetRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Tinted capsule caption.
struct WidgetIslandChip: View {
    var text: String
    var color: Color = .secondary
    var size: CGFloat = 11
    var body: some View {
        Text(text).font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit()
            .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, size * 0.6).padding(.vertical, size * 0.2)
            .background(color.opacity(0.15), in: Capsule())
    }
}

/// Tall capsule button.
struct IslandButtonStyle: ButtonStyle {
    var primary = false
    var height: CGFloat = 40
    func makeBody(configuration: Configuration) -> some View { Body_(configuration: configuration, primary: primary, height: height) }
    private struct Body_: View {
        let configuration: ButtonStyle.Configuration
        var primary: Bool
        var height: CGFloat
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @DockAccessibilityStyle() private var accessibility
        @State private var hovered = false
        private var destructive: Bool { configuration.role == .destructive }
        private var foreground: Color { primary ? .white : destructive ? .red : .primary }
        private var background: Color {
            if primary { return DockDesign.accent }
            if destructive { return Color.red.opacity(hovered && enabled ? 0.2 : 0.12) }
            return hovered && enabled ? DockDesign.fillHover : DockDesign.fill
        }
        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(foreground)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(background, in: Capsule())
                .overlay(Capsule().strokeBorder(accessibility.contrast == .increased ? DockDesign.Outline.color(accessibility.contrast) : Color.clear, lineWidth: 1))
                .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .contentShape(Capsule())
                .onHover { hovered = $0 }
        }
    }
}

/// Equal-width capsule actions under a popout hero.
struct IslandActionRow<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) { content }
            .frame(maxWidth: .infinity)
            .buttonStyle(IslandButtonStyle())
    }
}

/// Label on the left, control on the right.
struct IslandControlRow<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
            Spacer(minLength: 8)
            content.labelsHidden().frame(maxWidth: 220, alignment: .trailing)
        }
        .frame(minHeight: 30)
    }
}

/// Rounded-capsule column chart used by live faces and popouts.
struct IslandColumns: View {
    var values: [Double]
    var color: Color = .accentColor
    var count = 12
    var ceiling: Double? = nil
    var body: some View {
        GeometryReader { geometry in
            let shown = Array(values.filter(\.isFinite).suffix(count))
            let top = max(ceiling ?? (shown.max() ?? 1), 0.0001)
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, value in
                    Capsule().fill(color)
                        .frame(height: max(3, geometry.size.height * CGFloat(min(1, max(0, value / top)))))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

extension WidgetDataCoordinator {
    /// The refresh error the popout footer already shows for this widget, if any.
    func footerError(kind: String?, configuration: WidgetConfiguration) -> String? {
        WidgetDataQuery.make(kind: kind, configuration: configuration).flatMap { errors[$0] }
    }
}

enum WidgetPalette {
    static func accent(_ kind: String) -> Color {
        switch WidgetRegistry.all.first(where: { $0.name == kind })?.category {
        case .ai: Color(red: 0.56, green: 0.50, blue: 0.68)
        case .system: Color(red: 0.40, green: 0.58, blue: 0.62)
        case .business: Color(red: 0.42, green: 0.60, blue: 0.50)
        case .personal: kind == "Weather" ? Color(red: 0.68, green: 0.59, blue: 0.43) : Color(red: 0.64, green: 0.50, blue: 0.56)
        default: Color(red: 0.66, green: 0.56, blue: 0.43)
        }
    }
}

struct WidgetIcon: View {
    var kind: String
    var symbol: String? = nil
    var size: CGFloat = 14
    var appearance: WidgetIconAppearance? = nil
    @Environment(\.widgetIconAppearance) private var inheritedAppearance
    @Environment(\.dockWidgetAccent) private var accentOverride
    private var accent: Color { accentOverride ?? WidgetPalette.accent(kind) }
    private var treatment: WidgetIconAppearance { appearance ?? inheritedAppearance }
    private var iconSymbol: String {
        let name = symbol ?? WidgetRegistry.all.first { $0.name == kind }?.symbol ?? "square.grid.2x2"
        return treatment == .outline ? name.replacingOccurrences(of: ".fill", with: "") : name
    }
    var body: some View {
        Image(systemName: iconSymbol)
            .font(.system(size: size * 0.68, weight: treatment == .outline ? .regular : .medium))
            .symbolRenderingMode(.monochrome)
            .foregroundColor(treatment == .mono || treatment == .outline ? Color.primary.opacity(0.75) : accent)
            .frame(width: size, height: size)
            // A tinted plate only reads at tile size; small header glyphs stay plain.
            .background(treatment == .soft && size >= 16 ? accent.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: min(8, size * 0.25)))
            .accessibilityHidden(true)
    }
}

private struct DockFlatWidgetsKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Set inside islands, where the island already is the widget's surface.
    var dockFlatWidgets: Bool {
        get { self[DockFlatWidgetsKey.self] }
        set { self[DockFlatWidgetsKey.self] = newValue }
    }
}

/// Circular gauge used by widget faces.
struct DockRing: View {
    var fraction: Double
    var color: Color
    var label: String
    var caption: String? = nil
    var symbol: String? = nil
    var size: CGFloat = 46
    /// A warning color is never replaced by the Dock's accent.
    var isAlert = false
    @Environment(\.dockWidgetAccent) private var accentOverride
    private var tint: Color { isAlert ? color : accentOverride ?? color }
    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.18), lineWidth: 5)
            Circle().trim(from: 0, to: CGFloat(min(1, max(0, fraction))))
                .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center
        }
        .padding(2.5)
        .frame(width: size, height: size)
    }
    @ViewBuilder private var center: some View {
        if let symbol {
            Image(systemName: symbol).font(.system(size: size * 0.32, weight: .bold)).foregroundStyle(tint)
        } else {
            VStack(spacing: -1) {
                Text(label).font(.system(size: caption == nil ? 14 : 12, weight: .bold, design: .rounded)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.5)
                if let caption {
                    Text(caption).font(.system(size: 7, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 6)
        }
    }
}

struct WidgetContainer<Content: View>: View {
    var width: CGFloat
    var kind: String
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @DockAccessibilityStyle() private var accessibility
    @Environment(\.dockFlatWidgets) private var flat
    @State private var hovered = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DockDesign.Radius.widget, style: .continuous)
        content.frame(width: width, height: 54)
            .background {
                if flat {
                    shape.fill(Color.primary.opacity(hovered ? 0.08 : 0))
                } else if accessibility.reduceTransparency {
                    shape.fill(scheme == .dark ? Color(white: 0.16) : Color(white: 0.96))
                } else {
                    // One flat, quiet tile over any Dock material.
                    let fill: Double = scheme == .dark ? (hovered ? 0.12 : 0.08) : (hovered ? 0.82 : 0.64)
                    shape.fill(Color.white.opacity(fill))
                }
            }
            .overlay(shape
                .strokeBorder(Color.primary.opacity(accessibility.contrast == .increased ? 0.45 : flat ? 0 : hovered ? 0.16 : 0.08), lineWidth: accessibility.contrast == .increased ? 1 : 0.5))
            .clipShape(shape)
            .animation(reduceMotion ? nil : DockDesign.Motion.disclosure, value: hovered)
            .onHover { hovered = $0 }
    }
}

struct MetricText: View {
    var value: String
    var unit: String = ""
    var size: CGFloat = 20
    var body: some View {
        (Text(value).font(.system(size: size, weight: .bold, design: .rounded)) + Text(unit.isEmpty ? "" : " " + unit).font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundColor(.secondary))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
    }
}
struct WidgetHeader: View {
    var kind: String
    var title: String
    var trailing: String? = nil
    var symbol: String? = nil
    var body: some View {
        HStack(spacing: 4) {
            WidgetIcon(kind: kind, symbol: symbol, size: 12)
            Text(title).font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1)
            Spacer(minLength: 2)
            if let trailing { Text(trailing).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1) }
        }
    }
}
struct UsageBar: View {
    var fraction: Double
    var color: Color = .primary
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { geometry in
            Capsule().fill(Color.primary.opacity(0.10))
                .overlay(alignment: .leading) { Capsule().fill(color.opacity(0.9)).frame(width: geometry.size.width * CGFloat(min(1, max(0, fraction)))) }
        }.frame(height: height).accessibilityHidden(true)
    }
}
struct MicroSparkline: View {
    var values: [Double]
    var color: Color = .primary
    var body: some View {
        WidgetSparkline(values: values)
            .stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}

/// The Dock face of a Sticky Note follows the paper colour chosen for the note.
enum StickyNoteFaceStyle {
    static func fill(_ background: NoteBackground) -> Color {
        switch background {
        case .yellow: .yellow.opacity(0.24)
        case .blue: .blue.opacity(0.22)
        case .pink: .pink.opacity(0.22)
        case .white: .white.opacity(0.92)
        case .black: .black.opacity(0.80)
        case .translucent: .clear
        }
    }
    static func foreground(_ background: NoteBackground) -> Color {
        switch background {
        case .white: .black
        case .black: .white
        default: .primary
        }
    }
}

/// Splits "12,4 MB" style values into the number and its unit so the number can lead.
enum IslandValueParts {
    static func split(_ text: String) -> (number: String, unit: String) {
        guard let index = text.lastIndex(where: { $0.isWhitespace }) else { return (text, "") }
        return (String(text[text.startIndex..<index]), String(text[text.index(after: index)...]))
    }
}

struct SystemTelemetryDockFace: View {
    var cpu: Double?
    var history: [Double]
    var memory: HostMemoryReading?
    var load: SystemLoadAverage?
    var secondary: SystemSecondaryMetric = .memory
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    private var value: String { cpu.map { "\(Int($0.rounded()))%" } ?? "—" }
    private var fraction: Double { (cpu ?? 0) / 100 }
    private var tint: Color { (cpu ?? 0) > 85 ? .orange : .teal }
    private var ringLabel: String { cpu.map { "\(Int($0.rounded()))" } ?? "—" }
    var body: some View {
        if width <= 54 {
            DockRing(fraction: fraction, color: tint, label: ringLabel, caption: "CPU")
        } else if layout == .meter {
            HStack(spacing: 8) {
                DockRing(fraction: fraction, color: tint, label: ringLabel)
                Text("CPU").font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(.secondary).fixedSize()
            }.padding(.horizontal, 8)
        } else if layout == .trend {
            trendFace
        } else {
            VStack(spacing: 3) {
                MetricText(value: value, size: 20)
                columns(count: 14).frame(height: 18)
            }.padding(.horizontal, 10)
        }
    }
    private var trendFace: some View {
        HStack(spacing: 9) {
            VStack(alignment: .leading, spacing: 0) {
                MetricText(value: value, size: 23)
                Text(secondaryText ?? "CPU").font(.system(size: 9, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }.frame(width: 66, alignment: .leading)
            if history.count > 1 { columns(count: 16).frame(height: 36) }
            else { Text("Sampling…").font(.system(size: 9)).foregroundStyle(.secondary).frame(maxWidth: .infinity) }
        }.padding(.horizontal, 10)
    }
    private func columns(count: Int) -> some View {
        IslandColumns(values: history, color: tint, count: count, ceiling: 100)
    }
    private var secondaryText: String? {
        switch secondary {
        case .memory: memory.map { ByteCountFormatter.string(fromByteCount: Int64(clamping: $0.usedBytes), countStyle: .memory) + " RAM" }
        case .load: load.map { "Load \(String(format: "%.2f", $0.oneMinute))" }
        case .none: nil
        }
    }
}

struct NetworkDockFace: View {
    var download: Double?
    var upload: Double?
    var history: [Double]
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        if width <= 54 {
            narrowFace
        } else {
            HStack(spacing: 8) {
                wideStat.frame(width: layout == .trend ? 82 : nil, alignment: .leading)
                if layout == .trend { IslandColumns(values: history, color: .blue, count: 14).frame(height: 36) }
            }.padding(.horizontal, 10)
        }
    }
    private var narrowFace: some View {
        let parts = IslandValueParts.split(rate(download))
        return VStack(spacing: -1) {
            Text(parts.number).font(.system(size: 17, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            Text("↓ " + parts.unit).font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.blue).lineLimit(1).minimumScaleFactor(0.6)
            Text("↑ " + rate(upload)).font(.system(size: 8, weight: .medium)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.5)
        }.padding(.horizontal, 3)
    }
    private var wideStat: some View {
        let parts = IslandValueParts.split(rate(download))
        return VStack(alignment: .leading, spacing: 1) {
            MetricText(value: parts.number, unit: parts.unit, size: 22)
            HStack(spacing: 3) {
                Image(systemName: "arrow.up").font(.system(size: 7, weight: .bold)).foregroundStyle(.secondary)
                Text(rate(upload)).font(.system(size: 9, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(.secondary)
            }.lineLimit(1).minimumScaleFactor(0.7)
        }
    }
    private func rate(_ value: Double?) -> String {
        guard let value else { return "—" }
        return ByteCountFormatter.string(fromByteCount: Int64(min(Double(Int64.max / 2), max(0, value))), countStyle: .file) + "/s"
    }
}

struct DiskDockFace: View {
    @Environment(\.dockWidgetContentWidth) private var width
    var snapshot: DiskSpaceSnapshot?
    @Environment(\.widgetLayout) private var layout
    private var used: Double { snapshot?.usedFraction ?? 0 }
    private var tint: Color { used > 0.9 ? .orange : .teal }
    private var free: (number: String, unit: String) { IslandValueParts.split(snapshot?.availableText ?? "—") }
    var body: some View {
        if width <= 54 {
            DockRing(fraction: used, color: tint, label: free.number, caption: free.unit.isEmpty ? "free" : free.unit)
        } else if layout == .wide {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    MetricText(value: free.number, unit: free.unit, size: 22)
                    Spacer(minLength: 2)
                    Text(snapshot.map { "of " + $0.totalText } ?? "Disk").font(.system(size: 9, weight: .semibold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                }
                UsageBar(fraction: used, color: tint, height: 9)
            }.padding(.horizontal, 12)
        } else {
            HStack(spacing: 8) {
                DockRing(fraction: used, color: tint, label: "\(Int((used * 100).rounded()))%")
                VStack(alignment: .leading, spacing: -1) {
                    Text(free.number).font(.system(size: 19, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    Text(free.unit + " free").font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                }
            }.padding(.horizontal, 7)
        }
    }
}

struct BatteryDockFace: View {
    @Environment(\.dockWidgetContentWidth) private var width
    var readings: [BatteryReading]
    @Environment(\.widgetLayout) private var layout
    var body: some View {
        if let reading = readings.first {
            if width <= 54 {
                ring(reading, size: 46)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Battery")
                    .accessibilityValue("\(reading.percentage) percent" + (reading.isCharging ? ", charging" : ""))
            } else if layout == .wide {
                HStack(spacing: 12) {
                    ForEach(Array(readings.prefix(2))) { item in
                        HStack(spacing: 5) {
                            ring(item, size: 40)
                            Text(shortName(item)).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(2)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.padding(.horizontal, 8)
            } else {
                HStack(spacing: 7) {
                    ring(reading, size: 46)
                    VStack(spacing: 2) {
                        Image(systemName: reading.isCharging ? "bolt.fill" : "laptopcomputer")
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(reading.isCharging ? Color.green : .secondary)
                        Text(shortName(reading)).font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }.padding(.horizontal, 5)
            }
        } else {
            VStack(spacing: 3) {
                Image(systemName: "battery.0").font(.system(size: 18, weight: .semibold)).foregroundStyle(.secondary)
                Text(width <= 54 ? "—" : "Unavailable").font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
            }
        }
    }
    private func shortName(_ reading: BatteryReading) -> String {
        reading.isCharging ? "Charging" : reading.isInternal ? "Mac" : reading.name
    }
    private func ring(_ reading: BatteryReading, size: CGFloat) -> some View {
        DockRing(fraction: Double(reading.percentage) / 100,
                 color: reading.isCharging || reading.percentage > 20 ? .green : .orange,
                 label: "\(reading.percentage)", size: size,
                 isAlert: !(reading.isCharging || reading.percentage > 20))
    }
}

enum WeatherDockTemperatureFormatter {
    /// Broad terrestrial-weather bounds, expressed in the configured unit.
    /// Validate before integer conversion, including imported cached readings.
    static func text(_ temperature: Double, unit: WeatherTemperatureUnit) -> String {
        let range: ClosedRange<Double> = unit == .celsius ? -150...150 : -238...302
        guard temperature.isFinite, range.contains(temperature) else { return "—" }
        return "\(Int(temperature.rounded()))°"
    }
}

enum WeatherForecastFaceLayout {
    static func primaryWidth(temperatureText: String) -> CGFloat {
        max(54, CGFloat(temperatureText.count) * 14)
    }

    static func columnCount(width: CGFloat, temperatureText: String, availableHours: Int) -> Int {
        let remaining = max(0, width - 18 - primaryWidth(temperatureText: temperatureText))
        return min(max(0, availableHours), 3, Int(remaining / 37))
    }
}

struct WeatherDockFace: View {
    @Environment(\.dockWidgetContentWidth) private var width
    var configuration: WidgetConfiguration
    @Environment(\.widgetLayout) private var layout
    var body: some View {
        if let forecast = configuration.cachedWeatherForecast {
            if width <= 54 {
                VStack(spacing: 0) {
                    symbol(forecast.weatherCode, isDay: forecast.isDay, size: 17)
                    MetricText(value: temperature(forecast.temperature), size: 21)
                }.padding(.horizontal, 4)
            } else if layout == .wide {
                forecastFace(forecast)
            } else if layout == .compact {
                HStack(spacing: 8) {
                    symbol(forecast.weatherCode, isDay: forecast.isDay, size: 26)
                    MetricText(value: temperature(forecast.temperature), size: 27)
                }.padding(.horizontal, 8)
            } else {
                HStack(spacing: 8) {
                    symbol(forecast.weatherCode, isDay: forecast.isDay, size: 22)
                        .frame(width: 42, height: 42).background(Color.primary.opacity(0.08), in: Circle())
                    VStack(alignment: .leading, spacing: 0) {
                        MetricText(value: temperature(forecast.temperature), unit: configuration.weatherUnit == .celsius ? "C" : "F", size: 22)
                        Text(configuration.weatherLocation?.name ?? WeatherCode.description(forecast.weatherCode))
                            .font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }.padding(.horizontal, 8)
            }
        } else {
            VStack(spacing: 2) {
                Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor).font(.system(size: width <= 54 ? 18 : 22))
                Text(configuration.weatherLocation == nil ? "Set city" : "Unavailable")
                    .font(.system(size: width <= 54 ? 8 : 11, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
            }.padding(.horizontal, 6)
        }
    }
    private func temperature(_ value: Double) -> String {
        WeatherDockTemperatureFormatter.text(value, unit: configuration.weatherUnit)
    }
    private func symbol(_ code: Int, isDay: Bool, size: CGFloat) -> some View {
        Image(systemName: WeatherCode.symbol(code, isDay: isDay))
            .symbolRenderingMode(.multicolor).font(.system(size: size)).accessibilityHidden(true)
    }
    private func forecastFace(_ forecast: WeatherForecast) -> some View {
        let primary = temperature(forecast.temperature)
        let hours = forecast.hourly.filter { $0.timestamp > .now }
        let columns = WeatherForecastFaceLayout.columnCount(width: width, temperatureText: primary, availableHours: hours.count)
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                MetricText(value: primary, size: 27)
                Text(configuration.weatherLocation?.name ?? "Weather").font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
            }.frame(width: WeatherForecastFaceLayout.primaryWidth(temperatureText: primary), alignment: .leading)
                .layoutPriority(1)
            Spacer(minLength: 0)
            ForEach(Array(hours.prefix(columns)), id: \.timestamp) { hour in
                VStack(spacing: 1) {
                    Text(hour.timestamp.formattedTime(in: forecast.timeZoneIdentifier)).font(.system(size: 7, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                    symbol(hour.weatherCode, isDay: forecast.isDay, size: 13)
                    Text(temperature(hour.temperature)).font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .frame(width: 34, height: 44).background(Color.primary.opacity(0.07), in: Capsule())
                .frame(width: 37)
            }
        }.padding(.horizontal, 9)
    }
}

enum ClockDockTextFormatter {
    static func text(_ formattedTime: String, narrow: Bool) -> String {
        guard narrow else { return formattedTime }
        // Short locale times may use nonbreaking spaces around the day period.
        // Keep every component, but let the narrow face place it on another line.
        return formattedTime.split(whereSeparator: { $0.isWhitespace }).joined(separator: "\n")
    }
}

struct LocalWidgetDockFace: View {
    var item: DockItem
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    private var kind: String { item.widgetKind ?? item.title }
    private var c: WidgetConfiguration { item.widgetConfiguration ?? WidgetConfiguration() }
    var body: some View {
        TimelineView(.periodic(from: .now, by: isCounting ? 1 : 30)) { context in
            face(at: context.date)
        }
    }
    /// Only a running timer needs per-second updates; a missing or past target date does not.
    private var isCounting: Bool {
        switch kind {
        case "Focus Timer": return c.focusStartedAt != nil
        case "Stopwatch": return c.stopwatchStartedAt != nil
        case "Countdown":
            guard c.countdownMode == .targetDate else { return c.countdownStartedAt != nil }
            return c.countdownTargetDate.map { $0 > .now } ?? false
        default: return false
        }
    }
    private var narrow: Bool { width <= 54 }
    @ViewBuilder private func face(at date: Date) -> some View {
        switch kind {
        case "Clock": clockFace(date)
        case "Sticky Note": noteFace
        case "Focus Timer", "Stopwatch", "Countdown": timerFace(date)
        case "Time Progress": progressFace(date)
        case "Hydration": hydrationFace(date)
        case "File Shelf", "Text Snippets", "Quick Links": SavedCollectionDockFace(item: item)
        case "App Folder": appFolderFace
        case "Quick Checklist": checklistFace
        case "Stock", "Watchlist": marketFace
        case "AirDrop": AirDropDockFace()
        case "Trash": TrashDockFace(count: 0, unavailable: false)
        default: toolFace
        }
    }

    private func clockFace(_ date: Date) -> some View {
        let time: String = LocalClockFormatter.time(for: date)
        var value = time
        if layout == .standard { value += ", " + LocalClockFormatter.date(for: date) }
        return Group {
            if narrow { narrowClock(time) } else { wideClock(time, date: date) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clock")
        .accessibilityValue(value)
    }

    /// Hours over minutes, so the time can be large in a narrow Dock.
    private func narrowClock(_ time: String) -> some View {
        let parts: [String] = time.split(whereSeparator: { $0 == ":" || $0 == "." || $0.isWhitespace }).prefix(2).map(String.init)
        let font = Font.system(size: 23, weight: .bold, design: .rounded)
        return VStack(spacing: -3) {
            ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                Text(part).font(font).monospacedDigit().lineLimit(1)
            }
        }
    }

    private func wideClock(_ time: String, date: Date) -> some View {
        let words: [String] = time.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var main = time
        var period = ""
        if words.count == 2 {
            let digitsFirst = words[0].first?.isNumber == true
            main = digitsFirst ? words[0] : words[1]
            period = digitsFirst ? words[1] : words[0]
        }
        let size: CGFloat = layout == .standard ? 27 : 32
        return VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(main).font(.system(size: size, weight: .bold, design: .rounded))
                if !period.isEmpty {
                    Text(period).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                }
            }
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            if layout == .standard {
                WidgetIslandChip(text: date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), color: .secondary, size: 9)
            }
        }
        .padding(.horizontal, 7)
    }

    private var noteFace: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return Text(c.noteText.isEmpty ? "Write a note…" : String(c.noteText.prefix(500)))
            .font(.system(size: narrow ? 9 : 11, weight: .bold, design: .rounded)).lineLimit(3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .foregroundStyle(StickyNoteFaceStyle.foreground(c.noteBackground))
            .padding(narrow ? 4 : 8)
            .background(StickyNoteFaceStyle.fill(c.noteBackground), in: shape)
            .padding(3)
            .frame(height: 54)
    }

    private var timerTint: Color { kind == "Focus Timer" ? .orange : kind == "Stopwatch" ? .green : .purple }
    private var timerRunning: Bool {
        switch kind {
        case "Focus Timer": c.focusStartedAt != nil
        case "Stopwatch": c.stopwatchStartedAt != nil
        default: c.countdownMode == .targetDate ? c.countdownTargetDate != nil : c.countdownStartedAt != nil
        }
    }
    private func timerFraction(at date: Date) -> Double {
        switch kind {
        case "Focus Timer": return c.focusRemaining(at: date) / Double(max(1, c.focusDurationSeconds))
        case "Stopwatch":
            let elapsed = c.stopwatchElapsed(at: date)
            return elapsed.isFinite ? elapsed.truncatingRemainder(dividingBy: 60) / 60 : 0
        default:
            guard c.countdownMode == .duration else { return 1 }
            return c.countdownRemaining(at: date) / Double(max(1, c.countdownDurationSeconds))
        }
    }
    @ViewBuilder private func timerFace(_ date: Date) -> some View {
        if narrow {
            DockRing(fraction: timerFraction(at: date), color: timerTint, label: timerValue(at: date))
        } else if layout == .standard {
            HStack(spacing: 8) {
                DockRing(fraction: timerFraction(at: date), color: timerTint, label: "", symbol: timerRunning ? "play.fill" : "pause.fill", size: 42)
                MetricText(value: timerValue(at: date), size: 23)
            }.padding(.horizontal, 9)
        } else {
            VStack(spacing: 3) {
                MetricText(value: timerValue(at: date), size: 24)
                UsageBar(fraction: timerFraction(at: date), color: timerTint, height: 7)
            }.padding(.horizontal, 12)
        }
    }

    @ViewBuilder private func progressFace(_ date: Date) -> some View {
        let progress = TimeProgressCalculator.fraction(for: c.timeProgressPeriod, at: date)
        let percent = "\(Int(progress * 100))"
        Group {
            if narrow {
                DockRing(fraction: progress, color: .orange, label: percent)
            } else if layout == .standard {
                HStack(spacing: 8) {
                    DockRing(fraction: progress, color: .orange, label: percent + "%", size: 46)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(c.timeProgressPeriod.title).font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(date.formatted(.dateTime.day().month(.abbreviated))).font(.system(size: 9, weight: .semibold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }.padding(.horizontal, 7)
            } else {
                VStack(spacing: 3) {
                    MetricText(value: percent + "%", size: 25)
                    UsageBar(fraction: progress, color: .orange, height: 8)
                }.padding(.horizontal, 12)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.timeProgressPeriod.title)
        .accessibilityValue("\(percent) percent")
    }

    private func hydrationFace(_ date: Date) -> some View {
        let drinks = c.hydrationEntriesToday(at: date).count
        return VStack(spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "drop.fill").font(.system(size: narrow ? 11 : 15, weight: .bold)).foregroundStyle(.cyan)
                MetricText(value: "\(drinks)", size: narrow ? 21 : 24)
            }
            HStack(spacing: 2) {
                ForEach(0..<(narrow ? 5 : 8), id: \.self) { index in
                    Capsule().fill(index < drinks ? Color.cyan : Color.primary.opacity(0.12)).frame(width: narrow ? 5 : 7, height: 5)
                }
            }
            if layout == .standard && !narrow {
                Text(c.hydrationVolumeSummary(at: date)).font(.system(size: 8, weight: .semibold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Water")
        .accessibilityValue("\(drinks) \(drinks == 1 ? "drink" : "drinks") today")
    }

    /// Carries the folder's own colour, letters and app icons into the Dock.
    private var appFolderFace: some View {
        HStack(spacing: 7) {
            AppFolderCompactView(item: item)
            if layout != .icon && !narrow {
                Text(c.appFolderName).font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(2).minimumScaleFactor(0.8)
            }
        }.padding(.horizontal, 4)
    }

    private var checklistFace: some View {
        let remaining = c.checklistEntries.filter { !$0.isComplete }
        let total = c.checklistEntries.count
        let done = total == 0 ? 0 : Double(total - remaining.count) / Double(total)
        return Group {
            if narrow {
                DockRing(fraction: done, color: .green, label: "\(remaining.count)", caption: "to do")
            } else {
                HStack(spacing: 8) {
                    DockRing(fraction: done, color: .green, label: "\(remaining.count)")
                    Text(layout == .wide ? remaining.first?.title ?? "All clear" : "to do")
                        .font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(2)
                        .frame(maxWidth: layout == .wide ? .infinity : nil, alignment: .leading)
                }.padding(.horizontal, 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quick Checklist")
        .accessibilityValue("\(remaining.count) tasks remaining")
    }

    @ViewBuilder private var marketFace: some View {
        let watched = c.watchlistStocks.first { $0.symbol == c.watchlistSelectedSymbol } ?? c.watchlistStocks.first
        let snapshot = kind == "Stock" ? c.stockSnapshot : watched?.snapshot
        let configured = kind == "Stock" ? c.stockSymbol : watched?.symbol ?? ""
        let ticker = snapshot?.symbol ?? (configured.isEmpty ? (kind == "Stock" ? "Set ticker" : "Add tickers") : configured)
        let down = (snapshot?.change ?? 0) < 0
        let tint: Color = down ? .red : .green
        let price = snapshot?.latest?.close.formatted(.number.precision(.fractionLength(2)))
        let change = snapshot?.changePercent.map { String(format: "%+.1f%%", $0) }
        if narrow {
            VStack(spacing: 0) {
                Text(FinancialFacePresentation.shortTicker(ticker)).font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7).help(ticker)
                MetricText(value: price ?? "—", size: 13)
                if let change { WidgetIslandChip(text: change, color: tint, size: 8) }
                if let snapshot { Text(snapshot.currency).font(.system(size: 6, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1) }
            }.padding(.horizontal, 3)
        } else {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text(ticker).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                        if let change { WidgetIslandChip(text: change, color: tint, size: 8) }
                    }
                    MetricText(value: price ?? "—", unit: snapshot?.currency ?? "", size: 22)
                }
                if layout == .trend, let snapshot {
                    MicroSparkline(values: snapshot.points.suffix(30).map(\.close), color: tint).frame(maxWidth: .infinity).frame(height: 32)
                }
            }.padding(.horizontal, 10)
        }
    }

    private var toolTitle: String {
        if kind == "Calculator" { return "Calculate" }
        if kind == "Shortcuts" { return c.selectedShortcutName.isEmpty ? "Shortcut" : c.selectedShortcutName }
        return item.displayName
    }
    private var toolFace: some View {
        let symbol = WidgetRegistry.all.first { $0.name == kind }?.symbol ?? "square.grid.2x2"
        return HStack(spacing: 7) {
            IslandGlyph(symbol: symbol, color: WidgetPalette.accent(kind), size: layout == .icon || narrow ? 44 : 36)
            if layout != .icon && !narrow {
                Text(toolTitle).font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(2).minimumScaleFactor(0.7)
            }
        }.padding(.horizontal, 5)
    }
    private func timerValue(at date: Date) -> String {
        switch kind {
        case "Focus Timer": return TimerValueFormatter.text(c.focusRemaining(at: date))
        case "Stopwatch": return stopwatchText(c.stopwatchElapsed(at: date))
        default:
            let remaining = c.countdownRemaining(at: date)
            guard c.countdownMode == .targetDate else { return TimerValueFormatter.text(remaining) }
            guard let target = c.countdownTargetDate else { return "Set date" }
            return target <= date ? "Done" : targetCountdownText(remaining, compact: true)
        }
    }
}

struct MediaDockFace: View {
    @Environment(\.dockWidgetContentWidth) private var width
    var title: String
    var artist: String?
    var artwork: NSImage?
    var isPlaying: Bool
    @Environment(\.widgetLayout) private var layout
    private var narrow: Bool { width <= 54 }
    var body: some View {
        HStack(spacing: 8) {
            disc(size: narrow ? 46 : 42)
            if !narrow {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 12, weight: .bold, design: .rounded)).lineLimit(layout == .wide ? 1 : 2)
                    if layout == .wide, let artist { Text(artist).font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(.secondary).lineLimit(1) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(.horizontal, narrow ? 4 : 6)
    }
    private func disc(size: CGFloat) -> some View {
        ZStack {
            if let artwork {
                Image(nsImage: artwork).resizable().scaledToFill().frame(width: size, height: size).clipShape(Circle())
                Circle().fill(Color.black.opacity(0.35)).frame(width: size * 0.42, height: size * 0.42)
                Image(systemName: isPlaying ? "waveform" : "pause.fill").font(.system(size: size * 0.22, weight: .bold)).foregroundStyle(.white)
            } else {
                IslandGlyph(symbol: isPlaying ? "waveform" : "music.note", color: .pink, size: size)
            }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}

struct BusinessDockFace: View {
    var kind: String
    var title: String
    var metric: String
    var value: String?
    var context: String
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    private var symbol: String { WidgetRegistry.all.first { $0.name == kind }?.symbol ?? "chart.bar" }
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(value.map { "\($0), \(metric), \(context)" } ?? "Account required")
    }
    @ViewBuilder private var content: some View {
        if width <= 54 {
            VStack(spacing: 1) {
                IslandSymbol(symbol: symbol, color: WidgetPalette.accent(kind))
                MetricText(value: value ?? "Connect", size: 13)
            }.padding(.horizontal, 3)
        } else if layout == .standard {
            HStack(spacing: 8) {
                IslandGlyph(symbol: symbol, color: WidgetPalette.accent(kind), size: 32)
                stat(caption: value == nil ? "Account required" : metric + " · " + context)
            }.padding(.horizontal, 8)
        } else {
            stat(caption: title).padding(.horizontal, 10)
        }
    }
    private func stat(caption: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            MetricText(value: value ?? "Connect", size: value == nil ? 16 : 22)
            Text(caption).font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}


enum SavedCollectionUnit {
    static func text(kind: String, count: Int) -> String {
        let (one, many) = kind == "File Shelf" ? ("file", "files") : kind == "Text Snippets" ? ("snippet", "snippets") : ("link", "links")
        return count == 1 ? one : many
    }
}

enum FinancialFacePresentation {
    static func shortTicker(_ symbol: String) -> String {
        symbol.count <= 6 ? symbol : String(symbol.prefix(5)) + "+"
    }
}

enum WorldClockFaceDateFormatter {
    static func text(_ date: Date, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate("MMM d")
        return formatter.string(from: date)
    }
}

struct WorldClockDockFace: View {
    var configuration: WidgetConfiguration
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let zone = TimeZone(identifier: configuration.worldClockTimeZoneID) ?? .current
            content(date: context.date, zone: zone)
                .help("Primary city: \(zone.identifier). " + WidgetTimingPresentation.dayRelation(offset: WorldClockCityCatalog.dayOffset(from: .current, to: zone, at: context.date), reference: "this Mac"))
        }
    }
    private func city(_ zone: TimeZone) -> String {
        zone.identifier.split(separator: "/").last.map(String.init)?.replacingOccurrences(of: "_", with: " ") ?? "Local"
    }
    @ViewBuilder private func content(date: Date, zone: TimeZone) -> some View {
        let time = formattedTime(date, timeZone: zone)
        let abbreviation = zone.abbreviation(for: date) ?? "World"
        if width <= 54 {
            let parts = time.split { $0 == ":" || $0 == "." || $0.isWhitespace }
            VStack(spacing: -3) {
                ForEach(Array(parts.prefix(2).enumerated()), id: \.offset) { _, part in
                    Text(String(part)).font(.system(size: 20, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1)
                }
                Text(abbreviation).font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.blue).lineLimit(1).padding(.top, 3)
            }.padding(.horizontal, 3)
        } else if layout == .wide {
            HStack(spacing: 9) {
                MetricText(value: time, size: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text(city(zone)).font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(1)
                    WidgetIslandChip(text: WorldClockFaceDateFormatter.text(date, timeZone: zone), color: .blue, size: 8)
                }
            }.padding(.horizontal, 9)
        } else {
            VStack(spacing: -1) {
                MetricText(value: time, size: 23)
                Text(city(zone)).font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
            }.padding(.horizontal, 6)
        }
    }
}

struct RemindersDockFace: View {
    var count: Int?
    var context: String
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reminders")
            .accessibilityValue(count.map { "\($0) to do, \(context)" } ?? context)
    }
    @ViewBuilder private var content: some View {
        if width <= 54 {
            badge(size: 46)
        } else {
            HStack(spacing: 8) {
                badge(size: 42)
                VStack(alignment: .leading, spacing: 1) {
                    Text(count == nil ? "Set up" : "to do").font(.system(size: 12, weight: .bold, design: .rounded)).lineLimit(1)
                    if layout == .wide { Text(context).font(.system(size: 9, weight: .medium, design: .rounded)).foregroundStyle(.secondary).lineLimit(1) }
                }.frame(maxWidth: layout == .wide ? .infinity : nil, alignment: .leading)
            }.padding(.horizontal, 7)
        }
    }
    private func badge(size: CGFloat) -> some View {
        Circle().fill(Color.orange.opacity(0.18))
            .overlay {
                if let count { MetricText(value: "\(count)", size: size * 0.46) }
                else { Image(systemName: "checklist").font(.system(size: size * 0.4, weight: .bold)).foregroundStyle(.orange) }
            }
            .frame(width: size, height: size)
    }
}

struct AlarmDockFace: View {
    var time: String?
    var title: String
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        if width <= 54 {
            VStack(spacing: 1) {
                IslandSymbol(symbol: time == nil ? "alarm" : "alarm.fill", color: .orange, size: 14)
                Text(time ?? "Off").font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            }.padding(.horizontal, 3)
        } else {
            VStack(spacing: 0) {
                if let time {
                    MetricText(value: time, size: 25)
                    HStack(spacing: 3) {
                        Image(systemName: "alarm.fill").font(.system(size: 8, weight: .bold)).foregroundStyle(.orange)
                        Text(width >= 100 ? title : "Alarm").font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                    }
                } else {
                    IslandGlyph(symbol: "alarm", color: .orange, size: 26)
                    Text("No alarm").font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                }
            }.padding(.horizontal, 8)
        }
    }
}

struct CalendarDockFace: View {
    var date: Date
    var showsDate: Bool
    var showsEvent: Bool
    var eventTitle: String?
    var eventStatus: String?
    var emptyTitle: String
    var emptyDetail: String
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        if width > 54 {
            HStack(spacing: 8) {
                if showsDate { dayBlock }
                if showsEvent { eventBlock(.leading) }
            }.padding(.horizontal, 8)
        } else {
            VStack(spacing: 1) {
                if showsDate { dayBlock }
                if showsEvent && !showsDate { eventBlock(.center) }
            }.padding(.horizontal, 1)
        }
    }
    private var dayBlock: some View {
        VStack(spacing: -2) {
            Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                .font(.system(size: 9, weight: .heavy, design: .rounded)).foregroundStyle(.red).lineLimit(1)
            Text(date.formatted(.dateTime.day()))
                .font(.system(size: 29, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1)
        }.frame(minWidth: 40)
    }
    private func eventBlock(_ alignment: HorizontalAlignment) -> some View {
        HStack(spacing: 6) {
            if width > 54 { Capsule().fill(Color.red.opacity(eventTitle == nil ? 0.3 : 0.9)).frame(width: 4, height: 30) }
            VStack(alignment: alignment, spacing: 1) {
                Text(eventTitle ?? emptyTitle).font(.system(size: 10, weight: .bold, design: .rounded)).lineLimit(1)
                Text(eventStatus ?? emptyDetail).font(.system(size: 9, weight: .medium, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
            }
        }.frame(maxWidth: width > 54 ? .infinity : nil, alignment: .leading)
    }
}

struct AILimitsDockFace: View {
    var provider: String
    var percent: String?
    var fraction: Double
    var caption: String
    var windowName: String?
    var near: Bool
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    private var tint: Color { near ? .orange : .purple }
    var body: some View {
        if width <= 54 {
            DockRing(fraction: fraction, color: tint, label: percent ?? "—", caption: provider)
        } else {
            HStack(spacing: 8) {
                DockRing(fraction: fraction, color: tint, label: percent ?? "—")
                VStack(alignment: .leading, spacing: 0) {
                    Text(provider).font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(percent == nil ? "Set up" : caption).font(.system(size: 9, weight: .semibold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                    if layout == .standard, let windowName { Text(windowName).font(.system(size: 8, weight: .medium)).foregroundStyle(.secondary).lineLimit(1) }
                }
            }.padding(.horizontal, 7)
        }
    }
}

struct AirDropDockFace: View {
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        HStack(spacing: 7) {
            ZStack {
                Circle().fill(Color.blue.opacity(0.14)).frame(width: 44, height: 44)
                Circle().stroke(Color.blue.opacity(0.35), lineWidth: 1.5).frame(width: 33, height: 33)
                Image(systemName: WidgetRegistry.airDropSymbol).font(.system(size: 17, weight: .bold)).foregroundStyle(.blue)
            }
            if width > 54 { Text("AirDrop").font(.system(size: 11, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7) }
        }
    }
}

struct TrashDockFace: View {
    var count: Int
    var unavailable: Bool
    @Environment(\.dockWidgetContentWidth) private var width
    private var symbol: String { unavailable ? "exclamationmark.triangle" : count == 0 ? "trash" : "trash.fill" }
    private var tint: Color { unavailable ? .orange : count == 0 ? .secondary : .primary }
    var body: some View {
        HStack(spacing: 7) {
            IslandGlyph(symbol: symbol, color: tint, size: 42)
                .overlay(alignment: .topTrailing) {
                    if !unavailable && count > 0 && width <= 54 {
                        Text(count > 99 ? "99+" : "\(count)").font(.system(size: 9, weight: .bold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(.white).padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Color.red, in: Capsule())
                    }
                }
            if width > 54 {
                VStack(alignment: .leading, spacing: 0) {
                    MetricText(value: unavailable ? "—" : "\(count)", size: 18)
                    Text(unavailable ? "Unavailable" : count == 0 ? "Empty" : "in Trash").font(.system(size: 8, weight: .bold, design: .rounded)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}
