import CoreGraphics
import SwiftUI

extension SettingsView {
    private var dockTint: Color { MyDockSettingsPage.dock.islandTint }

    var dockPage: some View {
        SettingsColumn {
            SettingsHero(page: .dock)
            dockSetupCard
            screenCard
            profilesCard
            SettingsCard("Focus filters", symbol: "moon.fill", tint: dockTint) {
                SettingsNote(FocusFilterAvailability.guidance())
            }
            nativeSwitchingCard
        }
    }

    private var dockSetupCard: some View {
        SettingsCard("Dock setup", symbol: "dock.rectangle", tint: dockTint) {
            SettingsChoiceGrid(label: "Mode", options: SetupMode.allCases, selection: store.state.settings.setupMode,
                               minimumWidth: 160, title: { $0.title },
                               select: { store.setSetupMode($0) },
                               picture: { SetupModePicture(mode: $0) })
            Toggle("Show active profile name in menu bar", isOn: Binding(
                get: { store.state.settings.showActiveProfileNameInMenuBar },
                set: { enabled in store.updateSettings { $0.showActiveProfileNameInMenuBar = enabled } }
            ))
            SettingsNote("When both Docks are active, their profile names appear together beside the menu-bar icon.")
            customMainNote
            visibilityError
        }
    }

    @ViewBuilder private var customMainNote: some View {
        if store.state.settings.setupMode == .customMain {
            if store.activeCustomProfile == nil {
                SettingsNote("Select or create a Custom Dock profile first. Apple's Dock remains available until a Custom Dock profile is active.")
            } else {
                SettingsNote("Apple’s Dock stays hidden when you move the pointer to the screen edge. MyDock restores your original Dock settings when you change modes or quit.")
            }
        }
    }

    @ViewBuilder private var visibilityError: some View {
        if let errorMessage = nativeDockVisibility.errorMessage {
            HStack(alignment: .top, spacing: 10) {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Retry") {
                    let customMainRequested = store.state.settings.setupMode == .customMain
                        && store.activeCustomProfile != nil
                    Task { @MainActor in
                        if store.allowsSystemChanges { try? await nativeDockVisibility.setCustomDockMain(customMainRequested) }
                    }
                }.controlSize(.small)
            }
        }
    }

    private var screenCard: some View {
        SettingsCard("Screen & position", symbol: "display", tint: dockTint) {
            SettingsChoiceGrid(label: "Position", options: DockPosition.allCases,
                               selection: store.state.settings.customDockPosition, minimumWidth: 130,
                               title: { $0.title },
                               select: { value in store.updateSettings { $0.customDockPosition = value } },
                               picture: { PositionPicture(position: $0) })
            SettingsControlRow(title: "Display") {
                Picker("Display", selection: Binding(get: { store.state.settings.customDockDisplayID }, set: { value in
                    store.updateSettings { $0.customDockDisplayID = value }
                })) {
                    Text("Main display").tag(Optional<UInt32>.none)
                    ForEach(displayOptions) { option in Text(option.title).tag(Optional(option.id)) }
                    if let selectedID = store.state.settings.customDockDisplayID,
                       !displayOptions.contains(where: { $0.id == selectedID }) {
                        Text("Unavailable display (using main)").tag(Optional(selectedID))
                    }
                }
            }
            if let selectedID = store.state.settings.customDockDisplayID,
               !displayOptions.contains(where: { $0.id == selectedID }) {
                SettingsNote("The selected display is disconnected. MyDock is showing on the main display and will return when it reconnects. Choose Main display to keep it there.")
            }
        }
    }

    private var profilesCard: some View {
        SettingsCard("Profiles", symbol: "square.stack", tint: dockTint) {
            SettingsControlRow(title: "Custom Dock profile") {
                Picker("Custom Dock profile", selection: Binding(
                    get: { store.state.settings.activeCustomProfileID },
                    set: { store.setActiveCustomProfile($0) }
                )) {
                    Text("None").tag(Optional<UUID>.none)
                    ForEach(store.customProfiles) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            SettingsControlRow(title: "macOS Dock profile") {
                Picker("macOS Dock profile", selection: Binding(
                    get: {
                        isApplyingNativeProfile
                            ? nativeProfileSwitchTargetID
                            : store.state.settings.activeNativeProfileID
                    },
                    set: { selectNativeProfile($0) }
                )) {
                    Text("No profile").tag(Optional<UUID>.none)
                    ForEach(store.nativeProfiles) { Text($0.name).tag(Optional($0.id)) }
                }
            }
            .disabled(isApplyingNativeProfile)
            nativeProfileStatus
        }
    }

    @ViewBuilder private var nativeProfileStatus: some View {
        if isApplyingNativeProfile {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Applying \(store.nativeProfiles.first(where: { $0.id == nativeProfileSwitchTargetID })?.name ?? "macOS Dock profile")…")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        if let nativeProfileSwitchMessage {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(nativeProfileSwitchMessage)
                    .font(.caption)
                    .foregroundStyle(nativeProfileSwitchFailedID == nil ? Color.secondary : Color.orange)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                if let nativeProfileSwitchFailedID {
                    Button("Retry") { selectNativeProfile(nativeProfileSwitchFailedID) }
                        .controlSize(.small)
                        .disabled(isApplyingNativeProfile)
                }
            }
        }
    }

    private var nativeSwitchingCard: some View {
        SettingsCard("Native Dock switching", symbol: "arrow.triangle.2.circlepath", tint: dockTint) {
            Toggle("Automatically save Dock changes", isOn: Binding(
                get: { store.state.settings.automaticallySaveNativeDockChanges },
                set: { enabled in store.updateSettings { $0.automaticallySaveNativeDockChanges = enabled } }
            ))
            SettingsNote("When enabled, changes you make directly in Apple's Dock update the selected macOS Dock profile. MyDock checks pinned apps and spacers every five seconds; turning this off stops the check.")
            if store.state.settings.automaticallySaveNativeDockChanges,
               store.state.settings.activeNativeProfileID == nil {
                SettingsNote("Select a macOS Dock profile to start automatic saving.")
            }
            if let message = nativeDockAutoSave.errorMessage, store.state.settings.automaticallySaveNativeDockChanges {
                SettingsNote(message, color: .orange)
            }
            freezeToggle
            SettingsNote("Optional on macOS 14 and later. A one-frame image of each display stays in memory only while the Dock restarts. Without Screen Recording access, Dock switching still works without the visual effect.")
            if let screenCaptureMessage {
                SettingsNote(screenCaptureMessage)
            }
        }
    }

    private var freezeToggle: some View {
        Toggle("Freeze desktop during Dock restart", isOn: Binding(
            get: { store.state.settings.smoothNativeDockSwitches },
            set: { enabled in setFreeze(enabled) }
        ))
        .disabled(!supportsScreenCaptureFreeze)
    }

    private func setFreeze(_ enabled: Bool) {
        store.updateSettings { $0.smoothNativeDockSwitches = enabled }
        screenCaptureMessage = nil
        guard enabled else { return }
        guard supportsScreenCaptureFreeze else {
            screenCaptureMessage = "This visual effect requires macOS 14 or later."
            return
        }
        if !CGPreflightScreenCaptureAccess() {
            let accessRequestStarted = AppRuntimeEnvironment.allowsNativeEffects && CGRequestScreenCaptureAccess()
            screenCaptureMessage = accessRequestStarted
                ? "Allow MyDock in System Settings → Privacy & Security → Screen Recording. Relaunch MyDock after granting access."
                : "Allow MyDock in System Settings → Privacy & Security → Screen Recording. Dock switching remains available without the effect."
        } else {
            screenCaptureMessage = "The desktop freeze will be used for the next native Dock switch."
        }
    }
}
