import Foundation

/// Complete one-click Dock styles: surface, shape, items, clock and hover behavior.
/// They leave size, position, widgets, the Dock's own color and magnification alone.
enum DockLook: String, CaseIterable, Identifiable {
    case islands, bar, midnight, paper, glass, outline, pebbles

    var id: String { rawValue }

    var title: String {
        switch self {
        case .islands: "Islands"
        case .bar: "Bar"
        case .midnight: "Midnight rail"
        case .paper: "Paper light"
        case .glass: "Glass"
        case .outline: "Outline"
        case .pebbles: "Pebbles"
        }
    }

    var summary: String {
        switch self {
        case .islands: "Separate frosted capsules"
        case .bar: "One solid strip"
        case .midnight: "Deep navy with blue glow"
        case .paper: "Warm, light and tidy"
        case .glass: "Clear, airy islands"
        case .outline: "Thin body, bold edges"
        case .pebbles: "Round, soft and pink"
        }
    }

    func apply(to settings: inout AppSettings) {
        var style = DockStyleOptions()
        // Personal choices that are not part of a look survive switching styles.
        style.showItemLabels = settings.customDockStyle.showItemLabels
        style.magnificationAmount = settings.customDockStyle.magnificationAmount
        var material = CustomDockMaterial.frosted
        var theme = CustomDockTheme.system
        var tint = 0.04
        var radius = 22.0
        var spacing = 6.0

        switch self {
        case .islands:
            break
        case .bar:
            material = .solid; radius = 14; tint = 0.02
            style.islands = false
            style.indicator = .bar
        case .midnight:
            material = .dark; theme = .dark; radius = 10; tint = 0.22; spacing = 8
            style.islands = false
            style.tintHex = "#1E2A6B"
            style.borderWidth = 1; style.borderOpacity = 0.2
            style.indicator = .bar; style.indicatorHex = "#7C9CFF"; style.accentHex = "#7C9CFF"
            style.clockStyle = .mono; style.hoverEffect = .glow
        case .paper:
            material = .solid; theme = .light; radius = 9; tint = 0.24; spacing = 8
            style.tintHex = "#E8D3A8"
            style.borderWidth = 1; style.borderOpacity = 0.18
            style.padding = 9; style.islandGap = 12
            style.indicatorHex = "#B4552D"; style.accentHex = "#B4552D"
            style.iconPlate = .tile; style.clockStyle = .stacked; style.hoverEffect = .lift
        case .glass:
            material = .liquidGlassClear; radius = 32; tint = 0; spacing = 8
            style.borderWidth = 1; style.borderOpacity = 0.3
            style.padding = 10; style.islandGap = 16
            style.hoverEffect = .lift
        case .outline:
            material = .solid; radius = 16; tint = 0; spacing = 8
            style.backgroundOpacity = 0.2
            style.borderWidth = 2.5; style.borderOpacity = 0.65; style.shadow = false
            style.padding = 9; style.islandGap = 10
            style.clockStyle = .analog; style.hoverEffect = .lift
        case .pebbles:
            radius = 50; tint = 0.26; spacing = 10
            style.tintHex = "#E86AA6"
            style.padding = 10; style.islandGap = 18
            style.iconPlate = .circle; style.iconInset = 1
            style.indicatorHex = "#E0447F"; style.accentHex = "#E0447F"
            style.clockStyle = .analog; style.hoverEffect = .glow
        }

        settings.customDockMaterial = material
        settings.customDockTheme = theme
        settings.customDockTintStrength = tint
        settings.customDockGlassOpacity = 0
        settings.customDockCornerRadius = radius
        settings.customDockItemSpacing = spacing
        settings.customDockStyle = style
    }

    func matches(_ settings: AppSettings) -> Bool {
        var copy = settings
        apply(to: &copy)
        return ProfileAppearance(settings: copy) == ProfileAppearance(settings: settings)
    }
}
