import AppKit
import SwiftUI

/// Styles, shape, surface and item cards on the Appearance page. All edits go through the
/// page's scope-aware update closure, so they follow the same per-Dock override and undo rules.
struct DockStyleSettingsSections: View {
    let settings: AppSettings
    /// The Dock's own color, or gray when editing app defaults.
    let profileColor: Color
    let magnificationEnabled: Bool
    let setMagnification: (Bool) -> Void
    let update: ((inout AppSettings) -> Void) -> Void
    let editingChanged: (Bool) -> Void
    @State private var pickingColor = false

    private var style: DockStyleOptions { settings.customDockStyle }
    private var tint: Color { MyDockSettingsPage.appearance.islandTint }
    private var usesGlass: Bool { [.liquidGlass, .liquidGlassClear].contains(settings.customDockMaterial) }
    private var supportsLiquidGlass: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            looksCard
            themeCard
            shapeCard
            surfaceCard
            itemsCard
            hoverCard
            widgetsCard
            resetCard
        }
        // A color panel reports a stream of values; treat one drag as a single undoable edit.
        .task(id: [style.tintHex, style.indicatorHex, style.accentHex]) {
            guard pickingColor else { return }
            do { try await Task.sleep(for: .milliseconds(700)) } catch { return }
            finishPickingColor()
        }
        .onDisappear { finishPickingColor() }
    }

    // MARK: Complete styles

    private var looksCard: some View {
        SettingsCard("Dock styles", symbol: "sparkles", tint: tint,
                     subtitle: "One click changes material, shape, items, clock and hover. Size, position and widgets stay.") {
            SettingsChoiceGrid(label: "Dock styles", options: DockLook.allCases,
                               selection: DockLook.allCases.first { $0.matches(settings) }, minimumWidth: 168,
                               title: { $0.title }, detail: { $0.summary },
                               select: { look in update { look.apply(to: &$0) } },
                               picture: { look in MiniDockPicture(settings: preview(look)) })
        }
    }

    private func preview(_ look: DockLook) -> AppSettings {
        var copy = settings
        look.apply(to: &copy)
        return copy
    }

    private func preview(shape preset: DockShapePreset) -> AppSettings {
        var copy = settings
        preset.apply(to: &copy)
        return copy
    }

    // MARK: Theme and material

    private var themeCard: some View {
        SettingsCard("Theme & material", symbol: "circle.lefthalf.filled", tint: tint) {
            SettingsGroupTitle("Color theme")
            SettingsChoiceGrid(label: "Color theme", options: CustomDockTheme.allCases, selection: settings.customDockTheme,
                               title: { $0.title },
                               select: { value in update { $0.customDockTheme = value } },
                               picture: { ThemePicture(theme: $0) })
            SettingsGroupTitle("Material", value: settings.customDockMaterial.title)
            SettingsChoiceGrid(label: "Appearance", options: CustomDockMaterial.allCases, selection: settings.customDockMaterial,
                               title: { $0.title },
                               select: { value in update { $0.customDockMaterial = value } },
                               picture: { MaterialPicture(settings: materialSettings($0), color: profileColor) })
            if usesGlass { glassOpacityControl }
            if usesGlass && !supportsLiquidGlass {
                SettingsNote("Liquid Glass uses the standard frosted material on macOS versions before 26.")
            }
        }
    }

    private func materialSettings(_ material: CustomDockMaterial) -> AppSettings {
        var copy = settings
        copy.customDockMaterial = material
        copy.customDockCornerRadius = 12
        return copy
    }

    private var glassOpacityControl: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsGroupTitle("Glass opacity", value: percent(settings.customDockGlassOpacity))
            Slider(value: Binding(get: { settings.customDockGlassOpacity },
                                  set: { value in update { $0.customDockGlassOpacity = value } }),
                   in: 0...1, onEditingChanged: editingChanged)
                .accessibilityLabel("Glass opacity")
            HStack { Text("Clear"); Spacer(); Text("Opaque") }.font(DockDesign.caption).foregroundStyle(.secondary)
            SettingsNote("Keep more wallpaper visible, or give icons a quieter background. Tint strength adjusts the color separately.")
        }
    }

    // MARK: Shape and islands

    private var shapeCard: some View {
        SettingsCard("Shape & islands", symbol: "capsule", tint: tint) {
            SettingsGroupTitle("Shape presets")
            SettingsChoiceGrid(label: "Shape presets", options: DockShapePreset.allCases,
                               selection: DockShapePreset.allCases.first { $0.matches(settings) }, minimumWidth: 120,
                               title: { $0.title },
                               select: { preset in update { preset.apply(to: &$0) } },
                               picture: { MiniDockPicture(settings: preview(shape: $0), height: 48) })
            SettingsNote("Sets corner roundness, padding, border and shadow together.")
            Toggle("Separate islands", isOn: flag(\.islands))
            styleSlider("Island gap", \.islandGap, DockAppearanceBounds.islandGap, step: 1,
                        label: "\(Int(style.islandGap.rounded())) pt")
                .disabled(!style.islands)
            settingSlider("Corner roundness", \.customDockCornerRadius, DockAppearanceBounds.cornerRadius, step: 1,
                          label: "\(Int(settings.customDockCornerRadius)) pt")
            styleSlider("Padding", \.padding, DockAppearanceBounds.padding, step: 1,
                        label: "\(Int(style.padding.rounded())) pt")
            densityControls
        }
    }

    private var densityControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsGroupTitle("Density", value: selectedDensity?.title ?? "Custom")
            SettingsChoiceGrid(label: "Density", options: DockDensityPreset.allCases, selection: selectedDensity,
                               minimumWidth: 120, title: { $0.title },
                               select: { preset in update { $0.customDockSize = preset.size; $0.customDockItemSpacing = preset.spacing } },
                               picture: { DensityPicture(size: 18 * CGFloat($0.size), spacing: CGFloat($0.spacing)) })
            settingSlider("Tile size", \.customDockSize, 0.65...1.5, step: 0.01,
                          label: percent(settings.customDockSize))
            settingSlider("Item spacing", \.customDockItemSpacing, DockAppearanceBounds.itemSpacing, step: 1,
                          label: "\(Int(settings.customDockItemSpacing)) pt")
        }
    }

    private var selectedDensity: DockDensityPreset? {
        DockDensityPreset.allCases.first {
            abs(settings.customDockSize - $0.size) < 0.001 && abs(settings.customDockItemSpacing - $0.spacing) < 0.001
        }
    }

    // MARK: Surface

    private var surfaceCard: some View {
        SettingsCard("Surface", symbol: "square.on.square", tint: tint) {
            SettingsGroupTitle("Tint color", value: style.tintHex ?? "Dock color")
            SettingsSwatchRow(label: "Tint color", choices: Self.tintChoices, selectedHex: style.tintHex,
                              select: setTint, custom: colorBinding(\.tintHex, fallback: .blue))
            settingSlider("Profile tint", \.customDockTintStrength, DockAppearanceBounds.tintStrength, step: 0.01,
                          label: percent(settings.customDockTintStrength))
            if style.tintHex != nil && settings.customDockTintStrength == 0 {
                SettingsNote("Raise Profile tint to see this color.")
            }
            styleSlider("Background opacity", \.backgroundOpacity, DockAppearanceBounds.backgroundOpacity, step: 0.05,
                        label: percent(style.backgroundOpacity))
            styleSlider("Border width", \.borderWidth, DockAppearanceBounds.borderWidth, step: 0.5,
                        label: String(format: "%.1f pt", style.borderWidth))
            styleSlider("Border strength", \.borderOpacity, DockAppearanceBounds.borderOpacity, step: 0.01,
                        label: percent(style.borderOpacity))
            Toggle("Drop shadow", isOn: flag(\.shadow))
            SettingsNote("Reduce Transparency keeps the background opaque. Increase Contrast keeps a visible border.")
        }
    }

    private func setTint(_ hex: String?) {
        update {
            $0.customDockStyle.tintHex = hex
            // The default tint is too faint to show a freshly chosen color.
            if hex != nil { $0.customDockTintStrength = max($0.customDockTintStrength, 0.2) }
        }
    }

    // MARK: Items

    private var itemsCard: some View {
        SettingsCard("Items", symbol: "app.badge", tint: tint) {
            SettingsGroupTitle("Running app indicator")
            SettingsChoiceGrid(label: "Running app indicator", options: DockIndicatorStyle.allCases, selection: style.indicator,
                               title: { $0.title },
                               select: { value in update { $0.customDockStyle.indicator = value } },
                               picture: { IndicatorPicture(style: $0, color: Color(dockHex: style.indicatorHex)) })
            SettingsGroupTitle("Indicator color")
            SettingsSwatchRow(label: "Indicator color", choices: Self.accentChoices, selectedHex: style.indicatorHex,
                              select: { hex in update { $0.customDockStyle.indicatorHex = hex } },
                              custom: colorBinding(\.indicatorHex, fallback: .blue))
                .disabled(style.indicator == .off)
            SettingsGroupTitle("Icon shape")
            SettingsChoiceGrid(label: "Icon shape", options: DockIconPlate.allCases, selection: style.iconPlate,
                               title: { $0.title },
                               select: { value in update { $0.customDockStyle.iconPlate = value } },
                               picture: { IconPlatePicture(plate: $0) })
            styleSlider("Icon inset", \.iconInset, DockAppearanceBounds.iconInset, step: 1,
                        label: "\(Int(style.iconInset.rounded())) pt")
            Toggle("Show names below apps, files and links", isOn: flag(\.showItemLabels))
        }
    }

    // MARK: Hover and magnification

    private var hoverCard: some View {
        SettingsCard("Hover & magnification", symbol: "cursorarrow.motionlines", tint: tint) {
            SettingsGroupTitle("Hover effect")
            SettingsChoiceGrid(label: "Hover effect", options: DockHoverEffect.allCases, selection: style.hoverEffect,
                               title: { $0.title },
                               select: { value in update { $0.customDockStyle.hoverEffect = value } },
                               picture: { HoverPicture(effect: $0) })
            Toggle("Magnification (all Docks)", isOn: Binding(get: { magnificationEnabled }, set: { setMagnification($0) }))
            styleSlider("Magnification amount", \.magnificationAmount, DockAppearanceBounds.magnificationAmount, step: 0.02,
                        label: "+" + percent(style.magnificationAmount))
                .disabled(!magnificationEnabled)
            SettingsNote("Move the pointer over the live Dock to see hover and magnification. Reduce Motion turns lifting off.")
        }
    }

    // MARK: Widgets

    private var widgetsCard: some View {
        SettingsCard("Widgets & clock", symbol: "clock", tint: tint) {
            SettingsGroupTitle("Widget defaults")
            SettingsChoiceGrid(label: "Widget defaults", options: CustomDockWidgetStyle.allCases,
                               selection: settings.customDockWidgetStyle, minimumWidth: 150, title: { $0.title },
                               select: { value in update { $0.customDockWidgetStyle = value } },
                               picture: { DensityPicture(size: $0 == .compact ? 14 : 22, spacing: $0 == .compact ? 4 : 8) })
            SettingsNote("Configure each widget’s layout and icon separately. Side Docks use a narrow presentation.")
            SettingsGroupTitle("Clock style")
            SettingsChoiceGrid(label: "Clock style", options: DockClockStyle.allCases, selection: style.clockStyle,
                               title: { $0.title },
                               select: { value in update { $0.customDockStyle.clockStyle = value } },
                               picture: { ClockPicture(style: $0).environment(\.dockWidgetAccent, Color(dockHex: style.accentHex)) })
            SettingsGroupTitle("Widget accent", value: style.accentHex ?? "Each widget's color")
            SettingsSwatchRow(label: "Widget accent", choices: Self.accentChoices, selectedHex: style.accentHex,
                              select: { hex in update { $0.customDockStyle.accentHex = hex } },
                              custom: colorBinding(\.accentHex, fallback: .orange))
            SettingsNote("Colors gauge rings, widget symbols, the alternative clock faces and the hover glow. Low-battery warnings stay orange.")
        }
    }

    // MARK: Reset

    private var resetCard: some View {
        SettingsCard("Start over", symbol: "arrow.counterclockwise", tint: tint) {
            HStack(spacing: 10) {
                Button("Reset surface and item options") { update { $0.customDockStyle = DockStyleOptions() } }
                    .disabled(style == DockStyleOptions())
                Button("Restore appearance defaults") { restoreDefaults() }
            }
        }
    }

    private func restoreDefaults() {
        update {
            let defaults = AppSettings()
            $0.customDockSize = 1
            $0.customDockItemSpacing = defaults.customDockItemSpacing
            $0.customDockCornerRadius = defaults.customDockCornerRadius
            $0.customDockTintStrength = defaults.customDockTintStrength
            $0.customDockWidgetStyle = .cards
            $0.showWidgetLabels = true
            $0.customDockMaterial = .frosted
            $0.customDockTheme = .system
            $0.customDockGlassOpacity = 0
            $0.customDockStyle = DockStyleOptions()
        }
    }

    // MARK: Helpers

    private static let tintChoices: [SettingsColorChoice] = [
        .init(name: "Dock color", hex: nil), .init(name: "Blue", hex: "#3B82F6"), .init(name: "Navy", hex: "#1E2A6B"),
        .init(name: "Violet", hex: "#8B5CF6"), .init(name: "Pink", hex: "#E86AA6"), .init(name: "Red", hex: "#E5484D"),
        .init(name: "Sand", hex: "#E8D3A8"), .init(name: "Green", hex: "#30A46C"), .init(name: "Teal", hex: "#12A594"),
        .init(name: "Graphite", hex: "#2B2D31")
    ]
    private static let accentChoices: [SettingsColorChoice] = [
        .init(name: "Automatic", hex: nil), .init(name: "Blue", hex: "#3B82F6"), .init(name: "Periwinkle", hex: "#7C9CFF"),
        .init(name: "Violet", hex: "#8B5CF6"), .init(name: "Pink", hex: "#E0447F"), .init(name: "Red", hex: "#E5484D"),
        .init(name: "Rust", hex: "#B4552D"), .init(name: "Amber", hex: "#F59E0B"), .init(name: "Green", hex: "#30A46C"),
        .init(name: "Teal", hex: "#12A594")
    ]

    private func colorBinding(_ keyPath: WritableKeyPath<DockStyleOptions, String?>, fallback: Color) -> Binding<Color> {
        Binding(
            get: { Color(dockHex: style[keyPath: keyPath]) ?? fallback },
            set: { color in
                guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
                let hex = HexColor.string(red: Double(rgb.redComponent), green: Double(rgb.greenComponent),
                                          blue: Double(rgb.blueComponent))
                guard hex != style[keyPath: keyPath] else { return }
                if !pickingColor { pickingColor = true; editingChanged(true) }
                update {
                    $0.customDockStyle[keyPath: keyPath] = hex
                    if keyPath == \DockStyleOptions.tintHex && $0.customDockTintStrength < 0.1 { $0.customDockTintStrength = 0.2 }
                }
            })
    }

    private func finishPickingColor() {
        guard pickingColor else { return }
        pickingColor = false
        editingChanged(false)
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    private func flag(_ keyPath: WritableKeyPath<DockStyleOptions, Bool>) -> Binding<Bool> {
        Binding(get: { style[keyPath: keyPath] },
                set: { value in update { $0.customDockStyle[keyPath: keyPath] = value } })
    }

    private func styleSlider(_ title: String, _ keyPath: WritableKeyPath<DockStyleOptions, Double>,
                             _ range: ClosedRange<Double>, step: Double, label: String) -> some View {
        SettingsSliderRow(title: title, valueLabel: label, value: Binding(
            get: { style[keyPath: keyPath] },
            set: { value in
                // Stepping can land a rounding error outside the validated range.
                let bounded = min(max(value, range.lowerBound), range.upperBound)
                update { $0.customDockStyle[keyPath: keyPath] = bounded }
            }), range: range, step: step, editingChanged: editingChanged)
    }

    private func settingSlider(_ title: String, _ keyPath: WritableKeyPath<AppSettings, Double>,
                               _ range: ClosedRange<Double>, step: Double, label: String) -> some View {
        SettingsSliderRow(title: title, valueLabel: label, value: Binding(
            get: { settings[keyPath: keyPath] },
            set: { value in
                let bounded = min(max(value, range.lowerBound), range.upperBound)
                update { $0[keyPath: keyPath] = bounded }
            }), range: range, step: step, editingChanged: editingChanged)
    }
}

enum DockDensityPreset: String, CaseIterable, Identifiable {
    case compact
    case balanced
    case comfortable

    var id: Self { self }

    var title: String {
        switch self {
        case .compact: "Compact"
        case .balanced: "Balanced"
        case .comfortable: "Comfortable"
        }
    }

    var size: Double {
        switch self {
        case .compact: 0.85
        case .balanced: 1
        case .comfortable: 1.1
        }
    }

    var spacing: Double {
        switch self {
        case .compact: 5
        case .balanced: 6
        case .comfortable: 10
        }
    }
}
