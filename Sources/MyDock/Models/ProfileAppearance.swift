import Foundation

enum DockAppearanceBounds {
    static let itemSpacing: ClosedRange<Double> = 0...30
    static let cornerRadius: ClosedRange<Double> = 0...50
    static let tintStrength: ClosedRange<Double> = 0...0.5
    static let backgroundOpacity: ClosedRange<Double> = 0.2...1
    static let borderWidth: ClosedRange<Double> = 0...4
    static let borderOpacity: ClosedRange<Double> = 0...1
    static let padding: ClosedRange<Double> = 6...24
    static let magnificationAmount: ClosedRange<Double> = 0.1...0.8
    static let animationSpeed: ClosedRange<Double> = 0.5...2
}

/// How a running application is marked underneath (or beside) its tile.
enum DockIndicatorStyle: String, Codable, CaseIterable, Identifiable {
    case off, dot, bar
    var id: String { rawValue }
    var title: String { switch self { case .off: "None"; case .dot: "Dot"; case .bar: "Bar" } }
}

/// Finer surface and item styling. The defaults describe the standard Dock look; values
/// that were saved explicitly are always kept.
struct DockStyleOptions: Codable, Hashable {
    /// `#RRGGBB` background tint. Nil follows the Dock's color.
    var tintHex: String?
    var backgroundOpacity: Double = 1
    var borderWidth: Double = 0.5
    var borderOpacity: Double = 0.12
    var shadow = true
    var padding: Double = 8
    var indicator: DockIndicatorStyle = .dot
    var showItemLabels = false
    var magnificationAmount: Double = 0.38
    /// Splits the Dock into separate capsules instead of one continuous bar.
    var islands = true

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = DockStyleOptions()
        func number(_ key: CodingKeys, _ fallback: Double, _ range: ClosedRange<Double>) throws -> Double {
            guard let value = try values.decodeIfPresent(Double.self, forKey: key), value.isFinite else { return fallback }
            return min(max(value, range.lowerBound), range.upperBound)
        }
        let hex = try values.decodeIfPresent(String.self, forKey: .tintHex)
        tintHex = hex.flatMap { HexColor.components($0) == nil ? nil : $0 }
        backgroundOpacity = try number(.backgroundOpacity, defaults.backgroundOpacity, DockAppearanceBounds.backgroundOpacity)
        borderWidth = try number(.borderWidth, defaults.borderWidth, DockAppearanceBounds.borderWidth)
        borderOpacity = try number(.borderOpacity, defaults.borderOpacity, DockAppearanceBounds.borderOpacity)
        shadow = try values.decodeIfPresent(Bool.self, forKey: .shadow) ?? defaults.shadow
        padding = try number(.padding, defaults.padding, DockAppearanceBounds.padding)
        indicator = (try? values.decodeIfPresent(DockIndicatorStyle.self, forKey: .indicator)) ?? defaults.indicator
        showItemLabels = try values.decodeIfPresent(Bool.self, forKey: .showItemLabels) ?? false
        magnificationAmount = try number(.magnificationAmount, defaults.magnificationAmount, DockAppearanceBounds.magnificationAmount)
        islands = try values.decodeIfPresent(Bool.self, forKey: .islands) ?? defaults.islands
    }

    var isValid: Bool {
        let checks: [(Double, ClosedRange<Double>)] = [
            (backgroundOpacity, DockAppearanceBounds.backgroundOpacity), (borderWidth, DockAppearanceBounds.borderWidth),
            (borderOpacity, DockAppearanceBounds.borderOpacity), (padding, DockAppearanceBounds.padding),
            (magnificationAmount, DockAppearanceBounds.magnificationAmount)
        ]
        return checks.allSatisfy { $0.0.isFinite && $0.1.contains($0.0) }
            && (tintHex.map { HexColor.components($0) != nil } ?? true)
    }
}

/// One-click surface shapes. They leave material, colors and item options alone.
enum DockShapePreset: String, CaseIterable, Identifiable {
    case classic, pill, outlined, floating, flat
    var id: String { rawValue }
    var title: String { self == .classic ? "Default" : rawValue.capitalized }

    private var values: (radius: Double, padding: Double, width: Double, opacity: Double, shadow: Bool) {
        switch self {
        case .classic: (22, 8, 0.5, 0.12, true)
        case .pill: (50, 9, 0.5, 0.12, true)
        case .outlined: (16, 9, 2, 0.35, false)
        case .floating: (26, 13, 1, 0.12, true)
        case .flat: (6, 6, 0, 0, false)
        }
    }

    func apply(to settings: inout AppSettings) {
        let v = values
        settings.customDockCornerRadius = v.radius
        settings.customDockStyle.padding = v.padding
        settings.customDockStyle.borderWidth = v.width
        settings.customDockStyle.borderOpacity = v.opacity
        settings.customDockStyle.shadow = v.shadow
    }

    func matches(_ settings: AppSettings) -> Bool {
        var copy = settings
        apply(to: &copy)
        return copy.customDockCornerRadius == settings.customDockCornerRadius && copy.customDockStyle == settings.customDockStyle
    }
}

/// A profile either inherits global appearance or stores its own appearance snapshot.
struct ProfileAppearance: Codable, Hashable {
    var material: CustomDockMaterial
    var theme: CustomDockTheme
    var size: Double
    var spacing: Double
    var cornerRadius: Double
    var tintStrength: Double
    var widgetStyle: CustomDockWidgetStyle
    var showWidgetLabels: Bool
    // Optional for appearance snapshots saved by older builds.
    var glassOpacity: Double?
    var style: DockStyleOptions?

    init(settings: AppSettings) {
        material = settings.customDockMaterial
        theme = settings.customDockTheme
        size = settings.customDockSize
        spacing = settings.customDockItemSpacing
        cornerRadius = settings.customDockCornerRadius
        tintStrength = settings.customDockTintStrength
        widgetStyle = settings.customDockWidgetStyle
        showWidgetLabels = settings.showWidgetLabels
        glassOpacity = settings.customDockGlassOpacity
        style = settings.customDockStyle
    }

    func applying(to global: AppSettings) -> AppSettings {
        var result = global
        result.customDockMaterial = material
        result.customDockTheme = theme
        result.customDockSize = size
        result.customDockItemSpacing = spacing
        result.customDockCornerRadius = cornerRadius
        result.customDockTintStrength = tintStrength
        result.customDockWidgetStyle = widgetStyle
        result.showWidgetLabels = showWidgetLabels
        result.customDockGlassOpacity = glassOpacity ?? 0
        result.customDockStyle = style ?? DockStyleOptions()
        return result
    }

    func validate() throws {
        let opacity = glassOpacity ?? 0
        guard size.isFinite, (0.65...1.5).contains(size), spacing.isFinite, DockAppearanceBounds.itemSpacing.contains(spacing),
              cornerRadius.isFinite, DockAppearanceBounds.cornerRadius.contains(cornerRadius),
              tintStrength.isFinite, DockAppearanceBounds.tintStrength.contains(tintStrength),
              opacity.isFinite, (0...1).contains(opacity), style?.isValid ?? true else {
            throw ProfileValidationError.invalid("appearance values are outside supported limits")
        }
    }
}

extension ProfileStore {
    func effectiveSettings(for profile: DockProfile) -> AppSettings {
        var settings = profile.appearance?.applying(to: state.settings) ?? state.settings
        if let preview = dockResizePreview, preview.profileID == profile.id { settings.customDockSize = preview.size }
        return settings
    }

    func effectiveSettings(profileID: UUID) -> AppSettings {
        state.profiles.first(where: { $0.id == profileID }).map { effectiveSettings(for: $0) } ?? state.settings
    }

}
