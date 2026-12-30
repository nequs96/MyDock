import SwiftUI

/// The Clock widget drawn in one of the Dock style's alternative faces. The classic
/// face stays with the widget itself.
struct DockClockWidgetFace: View {
    var style: DockClockStyle
    var width: CGFloat
    var flat: Bool

    var body: some View {
        WidgetContainer(width: width, kind: "Clock") {
            TimelineView(.everyMinute) { context in
                DockClockFace(style: style, width: width, date: context.date)
            }
        }
        .environment(\.dockFlatWidgets, flat)
    }
}

struct DockClockFace: View {
    var style: DockClockStyle
    var width: CGFloat
    var date: Date
    @Environment(\.dockWidgetAccent) private var accentOverride

    private var accent: Color { accentOverride ?? Color.accentColor }
    private var narrow: Bool { width <= 54 }
    private var time: String { LocalClockFormatter.time(for: date) }
    private var parts: [String] {
        time.split { $0 == ":" || $0 == "." || $0.isWhitespace }.prefix(2).map(String.init)
    }
    private var shortDate: String {
        date.formatted(.dateTime.weekday(.abbreviated).day())
    }

    var body: some View {
        face
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Clock")
            .accessibilityValue(time)
    }

    @ViewBuilder private var face: some View {
        switch style {
        case .standard, .stacked: stacked
        case .analog: analog
        case .mono: digital
        }
    }

    private var stacked: some View {
        HStack(spacing: 7) {
            VStack(spacing: -5) {
                Text(parts.first ?? time).foregroundStyle(.primary)
                if parts.count > 1 { Text(parts[1]).foregroundStyle(accent) }
            }
            .font(.system(size: 23, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1)
            if !narrow {
                Text(shortDate).font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.7)
            }
        }.padding(.horizontal, narrow ? 2 : 6)
    }

    private var analog: some View {
        HStack(spacing: 8) {
            DockClockDial(date: date, accent: accent).frame(width: 42, height: 42)
            if !narrow {
                VStack(alignment: .leading, spacing: 1) {
                    Text(time).font(.system(size: 13, weight: .semibold, design: .rounded)).monospacedDigit()
                    Text(shortDate).font(.system(size: 9)).foregroundStyle(.secondary)
                }.lineLimit(1).minimumScaleFactor(0.6)
            }
        }.padding(.horizontal, narrow ? 2 : 6)
    }

    private var digital: some View {
        VStack(spacing: 1) {
            Text(time)
                .font(.system(size: narrow ? 13 : 21, weight: .medium, design: .monospaced))
                .foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.5)
            Text(shortDate.uppercased())
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary).lineLimit(1)
        }.padding(.horizontal, narrow ? 2 : 6)
    }
}

struct DockClockDial: View {
    var date: Date
    var accent: Color

    private var hourAngle: Angle {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hours = Double((parts.hour ?? 0) % 12) + Double(parts.minute ?? 0) / 60
        return .degrees(hours * 30)
    }
    private var minuteAngle: Angle {
        .degrees(Double(Calendar.current.component(.minute, from: date)) * 6)
    }

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            ZStack {
                Circle().fill(Color.primary.opacity(0.07))
                Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                hand(length: side * 0.24, width: 2.5, color: .primary).rotationEffect(hourAngle)
                hand(length: side * 0.36, width: 1.8, color: accent).rotationEffect(minuteAngle)
                Circle().fill(accent).frame(width: 4, height: 4)
            }.frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    /// A capsule whose lower end sits on the dial's centre before rotation.
    private func hand(length: CGFloat, width: CGFloat, color: Color) -> some View {
        Capsule().fill(color).frame(width: width, height: length).offset(y: -length / 2)
    }
}
