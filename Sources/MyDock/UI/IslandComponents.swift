import AppKit
import SwiftUI

/// Building blocks of the Islands layouts: floating cards, capsule chips,
/// sheet headers, large selectable cards and progress dots.

extension Font {
    static let islandHero = Font.system(size: 30, weight: .bold, design: .rounded)
    static let islandTitle = Font.system(size: 22, weight: .bold, design: .rounded)
    static let islandCardTitle = Font.system(size: 14, weight: .bold, design: .rounded)
}

/// A floating card. Selection is shown by an accent outline and fill, hover by a quiet wash.
struct IslandCard: ViewModifier {
    var radius: CGFloat = DockDesign.Radius.group
    var padding: CGFloat = 16
    var selected = false
    var hoverable = false
    var floating = false
    @State private var hovered = false
    @DockAccessibilityStyle() private var accessibility

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .background(wash, in: shape)
            .background(DockDesign.card, in: shape)
            .overlay(shape.strokeBorder(outline, lineWidth: outlineWidth))
            .shadow(color: .black.opacity(floating ? 0.14 : 0), radius: 16, y: 6)
            .contentShape(shape)
            .onHover { hovered = $0 }
    }

    private var wash: Color {
        if selected { return DockDesign.selection }
        return hoverable && hovered ? DockDesign.hover : .clear
    }
    private var outline: Color {
        selected ? DockDesign.accent : DockDesign.Outline.color(accessibility.contrast)
    }
    private var outlineWidth: CGFloat {
        selected ? 2 : DockDesign.Outline.controlWidth(accessibility.contrast)
    }
}

extension View {
    func islandCard(radius: CGFloat = DockDesign.Radius.group, padding: CGFloat = 16,
                    selected: Bool = false, hoverable: Bool = false, floating: Bool = false) -> some View {
        modifier(IslandCard(radius: radius, padding: padding, selected: selected, hoverable: hoverable, floating: floating))
    }
}

/// Capsule filter or action chip.
struct IslandChip: View {
    var title: String
    var symbol: String? = nil
    var selected = false
    var action: () -> Void
    @State private var hovered = false
    @DockAccessibilityStyle() private var accessibility

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)).accessibilityHidden(true) }
                Text(title).font(.system(size: 12, weight: .semibold, design: .rounded)).lineLimit(1)
            }
            .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.85))
            .padding(.horizontal, 13).frame(height: DockDesign.controlHeight)
            .background(background, in: Capsule())
            .overlay(Capsule().strokeBorder(accessibility.contrast == .increased ? DockDesign.Outline.color(accessibility.contrast) : .clear, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var background: Color {
        if selected { return DockDesign.accent }
        return hovered ? DockDesign.fillHover : DockDesign.fill
    }
}

/// Small non-interactive capsule label.
struct IslandTag: View {
    var text: String
    var symbol: String? = nil
    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).accessibilityHidden(true) }
            Text(text).font(.system(size: 11, weight: .semibold, design: .rounded)).lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10).frame(height: 24)
        .background(DockDesign.fill, in: Capsule())
    }
}

/// Big rounded title used at the top of every sheet.
struct IslandSheetHeader: View {
    var title: String
    var subtitle: String? = nil
    var closeLabel = "Close"
    var close: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.islandTitle).lineLimit(2).accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).font(DockDesign.body).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let close {
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(DockButtonStyle(icon: true))
                    .help(closeLabel).accessibilityLabel(closeLabel)
            }
        }
    }
}

/// A large selectable card: one option of a single-choice (or multi-choice) question.
struct IslandChoiceCard: View {
    var title: String
    var detail: String = ""
    var footnote: String = ""
    var symbol: String
    var selected: Bool
    var vertical = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if vertical { column } else { row }
            }
            .islandCard(radius: DockDesign.Radius.stage, padding: 18, selected: selected, hoverable: true)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var badge: some View {
        Image(systemName: symbol)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(selected ? Color.white : DockDesign.accent)
            .frame(width: 52, height: 52)
            .background(selected ? DockDesign.accent : DockDesign.fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityHidden(true)
    }
    private var mark: some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 18))
            .foregroundStyle(selected ? DockDesign.accent : Color.secondary.opacity(0.5))
            .accessibilityHidden(true)
    }
    private var words: some View {
        VStack(alignment: vertical ? .center : .leading, spacing: 4) {
            Text(title).font(.system(size: 16, weight: .bold, design: .rounded))
            if !detail.isEmpty { Text(detail).font(DockDesign.body).foregroundStyle(.secondary) }
            if !footnote.isEmpty { Text(footnote).font(DockDesign.caption).foregroundStyle(.secondary) }
        }
        .multilineTextAlignment(vertical ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
    private var row: some View {
        HStack(spacing: 16) {
            badge
            words
            Spacer(minLength: 8)
            mark
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var column: some View {
        VStack(spacing: 12) {
            badge
            words
            mark
        }.frame(maxWidth: .infinity, minHeight: 150)
    }
}

struct IslandProgressDots: View {
    var count: Int
    var index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<max(1, count), id: \.self) { position in
                Capsule()
                    .fill(position == index ? DockDesign.accent : Color.primary.opacity(position < index ? 0.3 : 0.14))
                    .frame(width: position == index ? 24 : 8, height: 8)
            }
        }
        .animation(reduceMotion ? nil : DockDesign.Motion.disclosure, value: index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(index + 1) of \(count)")
    }
}

/// Decorative miniature of a profile's Dock, shown on the sidebar cards.
struct DockMiniature: View {
    let profile: DockProfile
    private static let limit = 7
    private var tint: Color { (DockProfileColor(rawValue: profile.color) ?? .blue).displayColor }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(profile.items.prefix(Self.limit).enumerated()), id: \.offset) { _, item in
                mark(item)
            }
            if profile.items.count > Self.limit {
                Text("+\(profile.items.count - Self.limit)").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
            if profile.items.isEmpty {
                Text("Empty").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8).frame(height: 32)
        .background(tint.opacity(0.18), in: Capsule())
        .accessibilityHidden(true)
    }

    @ViewBuilder private func mark(_ item: DockItem) -> some View {
        if item.type == .spacer {
            Color.clear.frame(width: 4, height: 20)
        } else if item.type == .application {
            Image(nsImage: AppLauncher.icon(for: item, size: 20)).resizable().scaledToFit().frame(width: 20, height: 20)
        } else {
            Image(systemName: symbol(for: item))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 20, height: 20)
                .background(DockDesign.card, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    private func symbol(for item: DockItem) -> String {
        switch item.type {
        case .widget: WidgetRegistry.definition(named: item.widgetKind ?? item.title)?.symbol ?? "square.grid.2x2"
        case .folder: "folder.fill"
        case .link: "globe"
        default: "doc.fill"
        }
    }
}
