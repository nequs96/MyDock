import SwiftUI

extension SettingsView {
    private var appearanceTint: Color { MyDockSettingsPage.appearance.islandTint }

    /// The preview stays put while the cards scroll underneath it.
    var appearancePage: some View {
        VStack(spacing: 0) {
            previewStage
            SettingsColumn {
                SettingsHero(page: .appearance)
                scopeCard
                DockStyleSettingsSections(
                    settings: appearanceSettings,
                    profileColor: editedProfileColor,
                    magnificationEnabled: store.state.settings.magnificationEnabled,
                    setMagnification: { enabled in store.updateSettings { $0.magnificationEnabled = enabled } },
                    update: { change in updateAppearance(immediately: false, change) },
                    editingChanged: appearanceSliderEditingChanged)
            }
        }
    }

    private var editedProfileColor: Color {
        SettingsAppearanceEditing.previewColor(profiles: store.customProfiles, profileID: appearanceProfileID)?.displayColor ?? .gray
    }

    private var previewStage: some View {
        let shape = RoundedRectangle(cornerRadius: DockDesign.Radius.stage, style: .continuous)
        return ZStack {
            SettingsWallpaper(scheme: previewBackdrop)
            appearancePreview.padding(.vertical, 26)
        }
        .frame(minHeight: 160)
        .fixedSize(horizontal: false, vertical: true)
        .clipShape(shape)
        .overlay(shape.strokeBorder(DockDesign.hairline, lineWidth: 1))
        .overlay(alignment: .topLeading) {
            Text("Live preview · sample data")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .padding(.horizontal, 10).frame(height: 24)
                .background(.regularMaterial, in: Capsule())
                .padding(10)
        }
        .overlay(alignment: .topTrailing) { backdropPicker.padding(10) }
        .shadow(color: .black.opacity(0.12), radius: 10, y: 5)
        .frame(maxWidth: DockDesign.settingsWidth - 48)
        .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }

    private var backdropPicker: some View {
        HStack(spacing: 6) {
            ForEach(CustomDockTheme.allCases) { theme in
                Button { previewBackdrop = theme } label: {
                    SettingsWallpaper(scheme: theme)
                        .frame(width: 18, height: 18).clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: previewBackdrop == theme ? 2 : 0.5))
                }
                .buttonStyle(.plain)
                .help("Preview wallpaper")
                .accessibilityLabel("Preview wallpaper: " + (theme == .system ? "colorful" : theme.title))
                .accessibilityAddTraits(previewBackdrop == theme ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8).frame(height: 30)
        .background(.regularMaterial, in: Capsule())
    }

    private var appearancePreview: some View {
        var profile = appearanceProfileID.flatMap { id in store.customProfiles.first { $0.id == id } }
            ?? DockProfile(name: "Preview", kind: .custom, items: [
                .widget("Clock"),
                .application(at: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")),
                .application(at: URL(fileURLWithPath: "/System/Applications/Calendar.app")),
                .widget("Weather"), .widget("Battery")])
        profile.appearance = ProfileAppearance(settings: appearanceSettings)
        return DockLayoutPreview(store: store, profile: profile, maximumSideLength: 180, usesLiveData: false)
            .accessibilityLabel("Dock appearance preview, sample data")
    }

    private var scopeCard: some View {
        SettingsCard("Appearance scope", symbol: "scope", tint: appearanceTint) {
            SettingsChoiceGrid(label: "Editing", options: [true, false], selection: appearanceProfileID != nil,
                               minimumWidth: 180, title: { $0 ? "This Dock" : "App defaults" },
                               isAvailable: { !$0 || !store.customProfiles.isEmpty },
                               select: { thisDock in selectScope(thisDock) },
                               picture: { thisDock in
                Image(systemName: thisDock ? "dock.rectangle" : "square.stack.3d.up")
                    .font(.system(size: 20)).foregroundStyle(appearanceTint).frame(height: 30)
            })
            scopeDetails
            if let appearanceScopeMessage { SettingsNote(appearanceScopeMessage) }
            scopeActions
            dockColorRow
        }
    }

    private func selectScope(_ thisDock: Bool) {
        appearanceProfileID = thisDock ? store.activeCustomProfile?.id ?? store.customProfiles.first?.id : nil
        appearanceScopeMessage = nil
    }

    @ViewBuilder private var scopeDetails: some View {
        if appearanceProfileID != nil {
            SettingsControlRow(title: "Dock") {
                Picker("Dock to edit", selection: $appearanceProfileID) {
                    ForEach(store.customProfiles) { Text($0.name).tag(Optional($0.id)) }
                }
            }
        } else {
            SettingsNote(store.customProfiles.isEmpty ? "Create a custom Dock to edit its appearance. You can edit app defaults now." : "Defaults apply to Docks that use inherited appearance. Saved Dock overrides and Dock colors stay as they are.")
        }
        if let id = appearanceProfileID {
            Toggle("Use app defaults", isOn: Binding(
                get: { store.customProfiles.first(where: { $0.id == id })?.appearance == nil },
                set: { inherit in
                    rememberAppearance()
                    store.setAppearance(inherit ? nil : ProfileAppearance(settings: appearanceSettings), for: id)
                }))
            SettingsNote("This Dock can inherit app defaults or keep its full saved appearance. Editing a control creates a full Dock override.")
        }
    }

    private var scopeActions: some View {
        HStack(spacing: 10) {
            // For one Dock, "Use app defaults" above is the reset.
            if appearanceProfileID == nil {
                Button("Reset app appearance defaults") {
                    updateAppearance { $0 = ProfileAppearance(settings: AppSettings()).applying(to: $0) }
                }
            }
            if previousAppearance?.isAvailable(for: appearanceProfileID) == true {
                Button("Undo last appearance change") { undoAppearance() }
            }
        }
    }

    @ViewBuilder private var dockColorRow: some View {
        if let profile = appearanceProfileID.flatMap({ id in store.customProfiles.first { $0.id == id } }) {
            SettingsGroupTitle("Dock color", value: (DockProfileColor(rawValue: profile.color) ?? .blue).title)
            HStack(spacing: 8) {
                ForEach(DockProfileColor.allCases) { color in
                    dockColorSwatch(color, profile: profile)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Dock color")
        }
    }

    private func dockColorSwatch(_ color: DockProfileColor, profile: DockProfile) -> some View {
        let selected = (DockProfileColor(rawValue: profile.color) ?? .blue) == color
        return Button {
            rememberAppearance()
            store.setProfileColor(profile.id, to: color)
        } label: {
            Circle().fill(color.displayColor).frame(width: 24, height: 24)
                .padding(4)
                .overlay(Circle().strokeBorder(selected ? DockDesign.accent : .clear, lineWidth: 2))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(color.title)
        .accessibilityLabel(color.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    var appearanceSettings: AppSettings {
        appearanceProfileID.map { store.effectiveSettings(profileID: $0) } ?? store.state.settings
    }

    func rememberAppearance() {
        previousAppearance = SettingsAppearanceEditing.capture(in: store, profileID: appearanceProfileID)
    }

    func updateAppearance(immediately: Bool = false, _ change: (inout AppSettings) -> Void) {
        if !editingAppearanceContinuously { rememberAppearance() }
        SettingsAppearanceEditing.update(in: store, profileID: appearanceProfileID, immediately: immediately,
                                         recordHistory: !editingAppearanceContinuously, change: change)
    }

    func appearanceSliderEditingChanged(_ editing: Bool) {
        if editing {
            rememberAppearance()
            if let id = appearanceProfileID, let profile = store.customProfiles.first(where: { $0.id == id }) {
                store.history.record(profile, reason: "Before appearance edit")
            }
        } else { store.flush() }
        editingAppearanceContinuously = editing
    }

    func undoAppearance() {
        previousAppearance?.restore(in: store, editingProfileID: appearanceProfileID)
        previousAppearance = nil
    }
}
