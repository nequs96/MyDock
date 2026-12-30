import AppKit
import SwiftUI

/// Surface, shape and item styling on the Appearance page. All edits go through the page's
/// scope-aware update closure, so they follow the same per-Dock override and undo rules.
struct DockStyleSettingsSections: View {
    let settings: AppSettings
    let magnificationEnabled: Bool
    let setMagnification: (Bool) -> Void
    let update: ((inout AppSettings) -> Void) -> Void
    let editingChanged: (Bool) -> Void
    @State private var pickingColor = false

    private var style: DockStyleOptions { settings.customDockStyle }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            DockSettingSection(title: "Shape presets") {
                HStack {
                    ForEach(DockShapePreset.allCases) { preset in
                        Button {
                            update { preset.apply(to: &$0) }
                        } label: {
                            if preset.matches(settings) { Label(preset.title, systemImage: "checkmark") }
                            else { Text(preset.title) }
                        }
                        .accessibilityAddTraits(preset.matches(settings) ? .isSelected : [])
                    }
                }
                Text("Sets corner roundness, padding, border and shadow together.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            DockSettingSection(title: "Surface") {
                Toggle("Separate islands", isOn: flag(\.islands))
                Toggle("Custom tint color", isOn: Binding(
                    get: { style.tintHex != nil },
                    set: { custom in update {
                        $0.customDockStyle.tintHex = custom ? "#3B82F6" : nil
                        // The default tint is too faint to show a freshly chosen color.
                        if custom { $0.customDockTintStrength = max($0.customDockTintStrength, 0.2) }
                    } }))
                if style.tintHex != nil {
                    SettingsControlRow(title: "Tint color") {
                        ColorPicker("Tint color", selection: tintColor, supportsOpacity: false)
                    }
                    if settings.customDockTintStrength == 0 {
                        Text("Raise Profile tint under Advanced appearance to see this color.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                slider("Background opacity", value: \.backgroundOpacity, in: DockAppearanceBounds.backgroundOpacity,
                       step: 0.05, label: percent(style.backgroundOpacity))
                slider("Border width", value: \.borderWidth, in: DockAppearanceBounds.borderWidth,
                       step: 0.5, label: String(format: "%.1f pt", style.borderWidth))
                slider("Border strength", value: \.borderOpacity, in: DockAppearanceBounds.borderOpacity,
                       step: 0.01, label: percent(style.borderOpacity))
                slider("Padding", value: \.padding, in: DockAppearanceBounds.padding,
                       step: 1, label: "\(Int(style.padding.rounded())) pt")
                Toggle("Drop shadow", isOn: flag(\.shadow))
                Text("Reduce Transparency keeps the background opaque. Increase Contrast keeps a visible border.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            DockSettingSection(title: "Items") {
                SettingsControlRow(title: "Running app indicator") {
                    Picker("Running app indicator", selection: Binding(
                        get: { style.indicator },
                        set: { value in update { $0.customDockStyle.indicator = value } })) {
                        ForEach(DockIndicatorStyle.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented).frame(width: 220)
                }
                Toggle("Show names below apps, files and links", isOn: flag(\.showItemLabels))
                Toggle("Magnification (all Docks)", isOn: Binding(get: { magnificationEnabled }, set: { setMagnification($0) }))
                slider("Magnification amount", value: \.magnificationAmount, in: DockAppearanceBounds.magnificationAmount,
                       step: 0.02, label: "+" + percent(style.magnificationAmount))
                    .disabled(!magnificationEnabled)
                Text("Move the pointer over the live Dock to see magnification.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Reset surface and item options") { update { $0.customDockStyle = DockStyleOptions() } }
                    .disabled(style == DockStyleOptions())
            }
        }
        // A color panel reports a stream of values; treat one drag as a single undoable edit.
        .task(id: style.tintHex) {
            guard pickingColor else { return }
            do { try await Task.sleep(for: .milliseconds(700)) } catch { return }
            finishPickingColor()
        }
        .onDisappear { finishPickingColor() }
    }

    private var tintColor: Binding<Color> {
        Binding(
            get: { Color(dockHex: style.tintHex) ?? .blue },
            set: { color in
                guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
                let hex = HexColor.string(red: Double(rgb.redComponent), green: Double(rgb.greenComponent),
                                          blue: Double(rgb.blueComponent))
                guard hex != style.tintHex else { return }
                if !pickingColor { pickingColor = true; editingChanged(true) }
                update { $0.customDockStyle.tintHex = hex }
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

    private func slider(_ title: String, value keyPath: WritableKeyPath<DockStyleOptions, Double>,
                        in range: ClosedRange<Double>, step: Double, label: String) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(label).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: Binding(
                get: { style[keyPath: keyPath] },
                set: { value in
                    // Stepping can land a rounding error outside the validated range.
                    let bounded = min(max(value, range.lowerBound), range.upperBound)
                    update { $0.customDockStyle[keyPath: keyPath] = bounded }
                }), in: range, step: step, onEditingChanged: editingChanged)
                .accessibilityLabel(title)
                .accessibilityValue(label)
        }
    }
}
