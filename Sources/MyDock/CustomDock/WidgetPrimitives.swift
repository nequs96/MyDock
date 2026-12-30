import SwiftUI

private struct WidgetLayoutKey: EnvironmentKey { static let defaultValue: WidgetLayout = .standard }
private struct WidgetIconAppearanceKey: EnvironmentKey { static let defaultValue: WidgetIconAppearance = .soft }
extension EnvironmentValues {
    var widgetLayout: WidgetLayout { get { self[WidgetLayoutKey.self] } set { self[WidgetLayoutKey.self] = newValue } }
    var widgetIconAppearance: WidgetIconAppearance { get { self[WidgetIconAppearanceKey.self] } set { self[WidgetIconAppearanceKey.self] = newValue } }
}

/// Shared spacing, type and surfaces for widget popouts and detail views.
enum WidgetStyle {
    static let sectionSpacing: CGFloat = 12
    static let insetRadius: CGFloat = 10
    static let insetPadding: CGFloat = 12
    static let hero = Font.system(size: 32, weight: .medium, design: .rounded)
    static let value = Font.system(size: 20, weight: .medium, design: .rounded)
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
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 26, weight: .light)).foregroundStyle(.secondary).accessibilityHidden(true)
            Text(title).font(.system(size: 13, weight: .medium)).multilineTextAlignment(.center)
            if let detail {
                Text(detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .padding(.vertical, 8)
    }
}

/// Stale-data and error line. Colour sits on the icon only.
struct WidgetNotice: View {
    var message: String
    var symbol = "exclamationmark.triangle"
    var tint: Color = .orange
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            Text(message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }
}

/// Quiet icon or text action for list rows, visible on hover.
struct WidgetRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { RowBody(configuration: configuration) }
    private struct RowBody: View {
        let configuration: ButtonStyle.Configuration
        @Environment(\.isEnabled) private var enabled
        @State private var hovered = false
        var body: some View {
            let shape = RoundedRectangle(cornerRadius: DockDesign.Radius.control, style: .continuous)
            configuration.label
                .foregroundStyle(configuration.role == .destructive ? Color.red : Color.secondary)
                .frame(minWidth: 24, minHeight: 24)
                .background(configuration.isPressed ? DockDesign.fillHover : hovered && enabled ? DockDesign.fill : Color.clear, in: shape)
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
            VStack(alignment: .leading, spacing: 8) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        } label: {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
        }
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

/// Circular gauge used by narrow widget faces.
struct DockRing: View {
    var fraction: Double
    var color: Color
    var label: String
    /// A warning color is never replaced by the Dock's accent.
    var isAlert = false
    @Environment(\.dockWidgetAccent) private var accentOverride
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.12), lineWidth: 4)
            Circle().trim(from: 0, to: min(1, max(0, fraction)))
                .stroke(isAlert ? color : accentOverride ?? color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 7)
        }
        .frame(width: 44, height: 44)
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
        (Text(value).font(.system(size: size, weight: .semibold, design: .rounded)) + Text(unit.isEmpty ? "" : " " + unit).font(.system(size: 9)).foregroundColor(.secondary))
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
    var body: some View {
        GeometryReader { geometry in
            Capsule().fill(Color.primary.opacity(0.10))
                .overlay(alignment: .leading) { Capsule().fill(color.opacity(0.7)).frame(width: geometry.size.width * min(1, max(0, fraction))) }
        }.frame(height: 4).accessibilityHidden(true)
    }
}
struct MicroSparkline: View {
    var values: [Double]
    var color: Color = .primary
    var body: some View {
        WidgetSparkline(values: values)
            .stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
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

struct SystemTelemetryDockFace: View {
    var cpu: Double?
    var history: [Double]
    var memory: HostMemoryReading?
    var load: SystemLoadAverage?
    var secondary: SystemSecondaryMetric = .memory
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    private var value: String { cpu.map { "\(Int($0.rounded()))%" } ?? "—" }
    var body: some View {
        if layout == .meter || width <= 54 {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 3) { WidgetIcon(kind: "System Activity", size: 9); Text("CPU").font(.system(size: 8, weight: .semibold)).fixedSize() }
                    MetricText(value: value, size: 20)
                }
                if width > 54 {
                    ZStack {
                        Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 2)
                        Circle().trim(from: 0, to: min(1, max(0, (cpu ?? 0) / 100))).stroke(Color.primary.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
                    }.frame(width: 21, height: 21)
                }
            }.padding(.horizontal, 9)
        } else {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    HStack(spacing: 3) { WidgetIcon(kind: "System Activity", size: 10); Text("CPU").font(.system(size: 8, weight: .semibold)).fixedSize() }
                    Spacer(minLength: 2)
                    MetricText(value: value, size: layout == .trend ? 20 : 18)
                }
                if history.count > 1 { MicroSparkline(values: history).frame(height: layout == .trend ? 12 : 14) }
                else { Text("Sampling…").font(.system(size: 8)).foregroundStyle(.secondary) }
                if layout == .trend, let secondaryText {
                    HStack(spacing: 5) {
                        Text(secondaryText).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1)
                        if secondary == .memory, let memory { UsageBar(fraction: Double(memory.usedBytes) / Double(max(1, memory.totalBytes))).frame(width: 38) }
                    }
                }
            }.padding(.horizontal, 9)
        }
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
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 2) { WidgetIcon(kind: "Network Activity", symbol: "arrow.down", size: 8); Text(rate(download)).font(.system(size: 8, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.5) }
                HStack(spacing: 2) { WidgetIcon(kind: "Network Activity", symbol: "arrow.up", size: 8); Text(rate(upload)).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.5) }
            }.padding(.horizontal, 4)
        } else { HStack(spacing: 9) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) { WidgetIcon(kind: "Network Activity", symbol: "arrow.down", size: 12); Text(rate(download)).font(.system(size: 12, weight: .semibold)).monospacedDigit() }
                HStack(spacing: 4) { WidgetIcon(kind: "Network Activity", symbol: "arrow.up", size: 12); Text(rate(upload)).font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary) }
            }.lineLimit(1).minimumScaleFactor(0.65)
            if layout == .trend { MicroSparkline(values: history).frame(maxWidth: .infinity).frame(height: 27) }
        }.padding(.horizontal, 9) }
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
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if width <= 54 {
                Text("Free").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
                MetricText(value: snapshot?.availableText ?? "—", size: 13)
            } else {
                WidgetHeader(kind: "Disk Space", title: "Disk", trailing: layout == .wide ? snapshot?.totalText : nil)
                MetricText(value: snapshot?.availableText ?? "—", unit: "free", size: 16)
            }
            if let snapshot { UsageBar(fraction: snapshot.usedFraction, color: snapshot.usedFraction > 0.9 ? .orange : .primary) }
        }.padding(.horizontal, width <= 54 ? 5 : 9)
    }
}

struct BatteryDockFace: View {
    @Environment(\.dockWidgetContentWidth) private var width
    var readings: [BatteryReading]
    @Environment(\.widgetLayout) private var layout
    var body: some View {
        if width <= 54 {
            if let reading = readings.first {
                DockRing(fraction: Double(reading.percentage) / 100,
                         color: reading.isCharging || reading.percentage > 20 ? .green : .orange,
                         label: "\(reading.percentage)",
                         isAlert: !(reading.isCharging || reading.percentage > 20))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Battery")
                    .accessibilityValue("\(reading.percentage) percent" + (reading.isCharging ? ", charging" : ""))
            } else {
                VStack(spacing: 4) { WidgetIcon(kind: "Battery", size: 20); Text("—").font(.caption) }
            }
        } else { HStack(spacing: 12) {
            ForEach(Array(readings.prefix(layout == .wide ? 2 : 1))) { reading in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        battery(reading).frame(width: width <= 54 ? 17 : 27, height: 12)
                        MetricText(value: "\(reading.percentage)%", size: width <= 54 ? 14 : 17)
                    }
                    HStack(spacing: 3) { WidgetIcon(kind: "Battery", size: 10); Text(reading.isCharging ? "Charging" : reading.isInternal ? "Mac battery" : reading.name).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1) }
                }
            }
            if readings.isEmpty { Label("Unavailable", systemImage: "battery.0").font(.system(size: 9)).foregroundStyle(.secondary) }
        }.padding(.horizontal, 9) }
    }
    private func battery(_ reading: BatteryReading) -> some View {
        HStack(spacing: 1) {
            RoundedRectangle(cornerRadius: 3).stroke(Color.secondary.opacity(0.5), lineWidth: 1)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 1.5).fill(reading.isCharging ? Color.green.opacity(0.75) : reading.percentage <= 20 ? .orange : .primary.opacity(0.6))
                        .frame(width: (width <= 54 ? 9 : 19) * CGFloat(reading.percentage) / 100, height: 7).padding(.leading, 2)
                }
            Capsule().fill(Color.secondary.opacity(0.5)).frame(width: 2, height: 5)
        }.accessibilityHidden(true)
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
                VStack(spacing: 3) {
                    WidgetIcon(kind: "Weather", symbol: WeatherCode.symbol(forecast.weatherCode, isDay: forecast.isDay), size: 16)
                    MetricText(value: WeatherDockTemperatureFormatter.text(forecast.temperature, unit: configuration.weatherUnit), size: 20)
                }.padding(.horizontal, 4)
            } else if layout == .wide {
                let temperature = WeatherDockTemperatureFormatter.text(forecast.temperature, unit: configuration.weatherUnit)
                let hours = forecast.hourly.filter { $0.timestamp > .now }
                let columns = WeatherForecastFaceLayout.columnCount(width: width, temperatureText: temperature, availableHours: hours.count)
                HStack(spacing: 7) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(configuration.weatherLocation?.name ?? "Weather").font(.system(size: 8, weight: .semibold)).lineLimit(1)
                        MetricText(value: temperature, size: 22)
                    }.frame(width: WeatherForecastFaceLayout.primaryWidth(temperatureText: temperature), alignment: .leading)
                        .layoutPriority(1)
                    ForEach(Array(hours.prefix(columns)), id: \.timestamp) { hour in
                        VStack(spacing: 2) {
                            Text(hour.timestamp.formattedTime(in: forecast.timeZoneIdentifier)).font(.system(size: 7)).foregroundStyle(.secondary).lineLimit(1)
                            WidgetIcon(kind: "Weather", symbol: WeatherCode.symbol(hour.weatherCode, isDay: forecast.isDay), size: 16)
                            Text(WeatherDockTemperatureFormatter.text(hour.temperature, unit: configuration.weatherUnit)).font(.system(size: 10, weight: .medium))
                        }.frame(maxWidth: .infinity)
                    }
                }.padding(.horizontal, 9)
            } else {
                HStack(spacing: 7) {
                    WidgetIcon(kind: "Weather", symbol: WeatherCode.symbol(forecast.weatherCode, isDay: forecast.isDay), size: width <= 54 ? 14 : layout == .compact ? 22 : 28)
                    VStack(alignment: .leading, spacing: 1) {
                        if layout == .standard { Text(configuration.weatherLocation?.name ?? "Weather").font(.system(size: 8, weight: .semibold)).lineLimit(1) }
                        MetricText(value: WeatherDockTemperatureFormatter.text(forecast.temperature, unit: configuration.weatherUnit), unit: width <= 54 ? "" : configuration.weatherUnit == .celsius ? "C" : "F", size: width <= 54 ? 20 : 25)
                        if layout == .standard { Text(WeatherCode.description(forecast.weatherCode)).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1) }
                    }
                }.padding(.horizontal, 9)
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                WidgetHeader(kind: "Weather", title: "Weather")
                Text(configuration.weatherLocation == nil ? "Set city" : "Unavailable").font(.system(size: 12, weight: .medium))
            }.padding(.horizontal, 9)
        }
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
    @ViewBuilder private func face(at date: Date) -> some View {
        switch kind {
        case "Clock":
            Group {
                if width <= 54 {
                    // Hours over minutes, so the time can be large in a narrow Dock.
                    let parts = LocalClockFormatter.time(for: date).split { $0 == ":" || $0 == "." || $0.isWhitespace }
                    VStack(spacing: -3) {
                        ForEach(Array(parts.prefix(2).enumerated()), id: \.offset) { _, part in
                            Text(String(part)).font(.system(size: 23, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1)
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(LocalClockFormatter.time(for: date))
                            .font(.system(size: layout == .compact ? 20 : 24, weight: .bold, design: .rounded))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                        if layout == .standard {
                            Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                                .font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }.padding(.horizontal, 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Clock")
            .accessibilityValue(LocalClockFormatter.time(for: date) + (layout == .standard ? ", " + LocalClockFormatter.date(for: date) : ""))
        case "Sticky Note":
            Text(c.noteText.isEmpty ? "Write a note…" : String(c.noteText.prefix(500)))
                .font(.system(size: 10, weight: .medium)).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(StickyNoteFaceStyle.foreground(c.noteBackground))
                .padding(.horizontal, width <= 54 ? 5 : 10)
                .frame(height: 54).background(StickyNoteFaceStyle.fill(c.noteBackground))
        case "Focus Timer", "Stopwatch", "Countdown":
            let narrow = width <= 54
            VStack(alignment: narrow ? .center : .leading, spacing: 4) {
                if narrow { WidgetIcon(kind: kind, size: 12) }
                else { WidgetHeader(kind: kind, title: kind == "Focus Timer" ? "Focus" : kind == "Stopwatch" ? "Elapsed" : "Timer") }
                HStack(spacing: 9) {
                    MetricText(value: timerValue(at: date), size: narrow ? 14 : 20)
                    if layout == .standard && !narrow {
                        if kind == "Stopwatch" {
                            Text(c.stopwatchStartedAt == nil ? "Paused" : "Running").font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1)
                        } else if kind == "Focus Timer" {
                            UsageBar(fraction: c.focusRemaining(at: date) / Double(max(1, c.focusDurationSeconds))).frame(width: 25)
                        } else if c.countdownMode == .duration {
                            UsageBar(fraction: c.countdownRemaining(at: date) / Double(max(1, c.countdownDurationSeconds))).frame(width: 25)
                        }
                    }
                }
            }.padding(.horizontal, narrow ? 4 : 9)
        case "Time Progress":
            let progress = TimeProgressCalculator.fraction(for: c.timeProgressPeriod, at: date)
            if width <= 54 {
                DockRing(fraction: progress, color: .orange, label: "\(Int(progress * 100))")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(c.timeProgressPeriod.title)
                    .accessibilityValue("\(Int(progress * 100)) percent")
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(c.timeProgressPeriod.title).font(.system(size: 9, weight: .medium)); Spacer(minLength: 1); MetricText(value: "\(Int(progress * 100))%", size: 17) }
                    UsageBar(fraction: progress)
                    if layout == .standard { Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))).font(.system(size: 8)).foregroundStyle(.secondary) }
                }.padding(.horizontal, 9)
            }
        case "Hydration":
            let drinks = c.hydrationEntriesToday(at: date).count
            VStack(alignment: width <= 54 ? .center : .leading, spacing: 4) {
                if width <= 54 { WidgetIcon(kind: kind, symbol: "drop", size: 14) }
                else { WidgetHeader(kind: kind, title: "Water", symbol: "drop") }
                MetricText(value: "\(drinks)", unit: width <= 54 ? "" : drinks == 1 ? "drink" : "drinks", size: 20)
                if layout == .standard && width > 54 { Text(c.hydrationVolumeSummary(at: date)).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1) }
            }.padding(.horizontal, width <= 54 ? 4 : 9)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Water")
                .accessibilityValue("\(drinks) \(drinks == 1 ? "drink" : "drinks") today")
        case "File Shelf", "Text Snippets", "Quick Links":
            SavedCollectionDockFace(item: item)
        case "App Folder":
            // Carries the folder's own colour, letters and app icons into the Dock.
            HStack(spacing: 7) {
                AppFolderCompactView(item: item)
                if layout != .icon && width > 54 {
                    Text(c.appFolderName).font(.system(size: 10, weight: .medium)).lineLimit(2).minimumScaleFactor(0.8)
                }
            }.padding(.horizontal, 4)
        case "Quick Checklist":
            VStack(alignment: layout == .wide && width > 54 ? .leading : .center, spacing: 3) {
                let remaining = c.checklistEntries.filter { !$0.isComplete }
                HStack(spacing: 6) {
                    if layout == .wide && width > 54 { WidgetIcon(kind: kind, size: 12) }
                    Text("\(remaining.count)").font(.system(size: 21, weight: .semibold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Text(layout == .wide && width > 54 ? remaining.first?.title ?? "All clear" : "to do")
                    .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
            }.padding(.horizontal, width <= 54 ? 4 : 6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Quick Checklist")
                .accessibilityValue("\(c.checklistEntries.filter { !$0.isComplete }.count) tasks remaining")
        case "Stock", "Watchlist":
            let watched = c.watchlistStocks.first { $0.symbol == c.watchlistSelectedSymbol } ?? c.watchlistStocks.first
            let snapshot = kind == "Stock" ? c.stockSnapshot : watched?.snapshot
            let configured = kind == "Stock" ? c.stockSymbol : watched?.symbol ?? ""
            let ticker = snapshot?.symbol ?? (configured.isEmpty ? (kind == "Stock" ? "Set ticker" : "Add tickers") : configured)
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    if width <= 54 {
                        Text(FinancialFacePresentation.shortTicker(ticker)).font(.system(size: 8, weight: .semibold))
                            .lineLimit(1).minimumScaleFactor(0.7).help(ticker)
                        if let snapshot, let latest = snapshot.latest {
                            MetricText(value: latest.close.formatted(.number.precision(.fractionLength(2))), size: 12)
                            Text(snapshot.currency).font(.system(size: 7)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    } else {
                        WidgetHeader(kind: kind, title: ticker)
                        if let snapshot, let latest = snapshot.latest { MetricText(value: latest.close.formatted(.number.precision(.fractionLength(2))), unit: snapshot.currency, size: 17) }
                        else if !configured.isEmpty { MetricText(value: "—", size: 17) }
                    }
                }
                if layout == .trend, width > 54, let snapshot { MicroSparkline(values: snapshot.points.suffix(30).map(\.close), color: (snapshot.change ?? 0) < 0 ? .red : .green).frame(width: 53, height: 26) }
            }.padding(.horizontal, width <= 54 ? 5 : 9)
        default:
            HStack(spacing: 7) {
                WidgetIcon(kind: kind, size: layout == .icon ? 30 : 20)
                if layout != .icon { Text(kind == "Calculator" ? "Calculate" : kind == "Shortcuts" ? (c.selectedShortcutName.isEmpty ? "Shortcut" : c.selectedShortcutName) : item.displayName).font(.system(size: 10, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7) }
            }.padding(.horizontal, 7)
        }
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
    var body: some View {
        HStack(spacing: 8) {
            if let artwork {
                Image(nsImage: artwork).resizable().scaledToFill().frame(width: 34, height: 34).clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(alignment: .bottomTrailing) { WidgetIcon(kind: "Now Playing", symbol: isPlaying ? "waveform" : "pause", size: 11).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 3)) }
            } else { WidgetIcon(kind: "Now Playing", symbol: isPlaying ? "waveform" : "music.note", size: 30) }
            if width > 54 { VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1)
                if layout == .wide, let artist { Text(artist).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1) }
            }.frame(maxWidth: .infinity, alignment: .leading) }
        }.padding(.horizontal, width <= 54 ? 4 : 9)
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
    var body: some View {
        VStack(alignment: width <= 54 ? .center : .leading, spacing: 3) {
            if width <= 54 { WidgetIcon(kind: kind, size: 14) }
            else { WidgetHeader(kind: kind, title: title) }
            MetricText(value: value ?? "Connect", size: width <= 54 ? 12 : 17)
            if layout == .standard && width > 54 { Text(value == nil ? "Account required" : metric + " · " + context).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1) }
        }.padding(.horizontal, width <= 54 ? 4 : 9)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(value.map { "\($0), \(metric), \(context)" } ?? "Account required")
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
            HStack(spacing: 9) {
                VStack(alignment: width <= 54 ? .center : .leading, spacing: 3) {
                    HStack(spacing: 4) { WidgetIcon(kind: "World Clock", size: 10); Text(zone.abbreviation(for: context.date) ?? "World").font(.system(size: 8, weight: .medium)).foregroundStyle(.secondary).lineLimit(1) }
                    if width <= 54 {
                        Text(ClockDockTextFormatter.text(formattedTime(context.date, timeZone: zone), narrow: true))
                            .font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
                            .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    } else {
                        MetricText(value: formattedTime(context.date, timeZone: zone), size: 20)
                    }
                }
                if layout == .wide && width > 54 {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(zone.identifier.split(separator: "/").last.map(String.init)?.replacingOccurrences(of: "_", with: " ") ?? "Local").font(.system(size: 9, weight: .medium)).lineLimit(1)
                        Text(WorldClockFaceDateFormatter.text(context.date, timeZone: zone)).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }.padding(.horizontal, width <= 54 ? 4 : 9)
                .help("Primary city: \(zone.identifier). " + WidgetTimingPresentation.dayRelation(offset: WorldClockCityCatalog.dayOffset(from: .current, to: zone, at: context.date), reference: "this Mac"))
        }
    }
}

struct RemindersDockFace: View {
    var count: Int?
    var context: String
    @Environment(\.widgetLayout) private var layout
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        VStack(alignment: width <= 54 ? .center : .leading, spacing: layout == .wide ? 2 : 4) {
            if width <= 54 { WidgetIcon(kind: "Reminders", size: 14) }
            else { WidgetHeader(kind: "Reminders", title: layout == .compact ? "Tasks" : "Reminders") }
            if width <= 54 {
                if let count { MetricText(value: "\(count)", size: 18) }
                else { Text("Set up").font(.system(size: 10, weight: .medium)) }
            } else if layout == .wide {
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    if let count { MetricText(value: "\(count)", unit: "to do", size: 19) }
                    else { Text("Set up").font(.system(size: 12, weight: .medium)) }
                    Text(context).font(.system(size: 8)).foregroundStyle(.secondary).lineLimit(1)
                }
            } else if let count { MetricText(value: "\(count)", unit: "to do", size: 21) }
            else { Text("Set up").font(.system(size: 12, weight: .medium)) }
        }.padding(.horizontal, width <= 54 ? 4 : 9)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Reminders")
            .accessibilityValue(count.map { "\($0) to do, \(context)" } ?? context)
    }
}
