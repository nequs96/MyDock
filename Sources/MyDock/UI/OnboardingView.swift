import AppKit
import SwiftUI

struct OnboardingView: View {
    @ObservedObject var store: ProfileStore
    var onFinish: () -> Void

    @State private var step = 0
    @State private var setupMode: SetupMode
    @State private var dockPosition: DockPosition
    @State private var displayID: UInt32?
    @State private var importCurrentDock = true
    @State private var includeStarterApps = true
    @State private var starterWidgets: Set<String> = ["Clock", "Battery"]
    @State private var importError: String?

    init(store: ProfileStore, initialStep: Int = 0, onFinish: @escaping () -> Void) {
        self.store = store
        _step = State(initialValue: max(0, initialStep))
        self.onFinish = onFinish
        _setupMode = State(initialValue: store.state.settings.setupMode)
        _dockPosition = State(initialValue: store.state.settings.customDockPosition)
        _displayID = State(initialValue: store.state.settings.customDockDisplayID)
    }

    /// One question per screen; screens that do not apply to the chosen mode are skipped.
    private enum Screen: Equatable {
        case mode, importDock, starterApps, widgets, position, display, review
    }
    private var screens: [Screen] {
        var result: [Screen] = [.mode]
        if setupMode != .customMain { result.append(.importDock) }
        if setupMode != .nativeOnly && store.customProfiles.isEmpty { result += [.starterApps, .widgets] }
        if setupMode != .nativeOnly { result += [.position, .display] }
        result.append(.review)
        return result
    }
    private var index: Int { min(max(0, step), screens.count - 1) }
    private var screen: Screen { screens[index] }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            DockScrollView {
                VStack(spacing: 24) {
                    heading
                    screenContent
                }
                .frame(maxWidth: 620)
                .padding(.horizontal, 32).padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .top)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            bottomBar
        }
        .frame(minWidth: 740, minHeight: 540)
        .background(LinearGradient(colors: [DockDesign.accent.opacity(0.16), Color.clear], startPoint: .top, endPoint: .center))
        .background(DockDesign.page).buttonStyle(DockButtonStyle())
        .tint(DockDesign.accent).font(DockDesign.body).toggleStyle(SettingsSwitchStyle())
        .alert("Could not finish setup", isPresented: Binding(
            get: { importError != nil }, set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) { importError = nil }
        } message: { Text(importError ?? "") }
    }

    private var topBar: some View {
        VStack(spacing: 14) {
            Text("MyDock").font(.islandCardTitle).foregroundStyle(.secondary)
            IslandProgressDots(count: screens.count, index: index)
        }.padding(.top, 34).padding(.bottom, 8)
    }

    private var bottomBar: some View {
        HStack {
            if index > 0 { Button("Back") { step = index - 1 } }
            Spacer()
            Button(index < screens.count - 1 ? "Continue" : "Finish Setup") {
                if index < screens.count - 1 { step = index + 1 } else { finish() }
            }.buttonStyle(DockButtonStyle(primary: true)).keyboardShortcut(.defaultAction)
        }.padding(.horizontal, 32).padding(.vertical, 20)
    }

    private var heading: some View {
        VStack(spacing: 8) {
            Text(stepTitle).font(.islandHero).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(stepSubtitle).font(.system(size: 14)).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.fixedSize(horizontal: false, vertical: true)
    }

    private var stepTitle: String {
        switch screen {
        case .mode: "Welcome to MyDock"
        case .importDock: "Bring your macOS Dock?"
        case .starterApps: "Start with your apps?"
        case .widgets: "Pick starter widgets"
        case .position: "Find its place"
        case .display: "Choose a screen"
        case .review: "You're ready"
        }
    }
    private var stepSubtitle: String {
        switch screen {
        case .mode: "Choose how you'd like to use your Dock."
        case .importDock: "MyDock reads your pinned apps and spacer order. It does not apply changes to the macOS Dock during setup."
        case .starterApps: "A new Custom Dock can begin with a few everyday apps."
        case .widgets: "Choose starter widgets for your Custom Dock."
        case .position: "Choose the edge that works for you."
        case .display: "Placement, display, size, and auto-hide can be changed later in Settings."
        case .review: "Review your choices. You can change them any time."
        }
    }

    @ViewBuilder private var screenContent: some View {
        switch screen {
        case .mode: modeStep
        case .importDock: importStep
        case .starterApps: starterAppsStep
        case .widgets: widgetsStep
        case .position: positionStep
        case .display: displayStep
        case .review: reviewStep
        }
    }

    private var modeStep: some View {
        VStack(spacing: 12) {
            ForEach(SetupMode.allCases) { mode in
                IslandChoiceCard(title: mode.title, detail: description(for: mode),
                                 footnote: DockProfileStatus.nativeConsequence(for: mode),
                                 symbol: symbol(for: mode), selected: setupMode == mode) { setupMode = mode }
            }
        }
    }
    private func symbol(for mode: SetupMode) -> String {
        switch mode {
        case .nativeOnly: "macwindow"
        case .both: "rectangle.on.rectangle"
        case .customMain: "dock.rectangle"
        }
    }

    private var importStep: some View {
        HStack(spacing: 12) {
            IslandChoiceCard(title: "Import it", detail: "Save my current macOS Dock as a layout.", symbol: "square.and.arrow.down",
                             selected: importCurrentDock, vertical: true) { importCurrentDock = true }
            IslandChoiceCard(title: "Skip", detail: "Start without importing.", symbol: "arrow.right",
                             selected: !importCurrentDock, vertical: true) { importCurrentDock = false }
        }
    }

    private var starterAppsStep: some View {
        HStack(spacing: 12) {
            IslandChoiceCard(title: "Include apps", detail: "Include installed starter apps.", symbol: "square.grid.2x2",
                             selected: includeStarterApps, vertical: true) { includeStarterApps = true }
            IslandChoiceCard(title: "Widgets only", detail: "Add apps yourself later.", symbol: "rectangle.3.group",
                             selected: !includeStarterApps, vertical: true) { includeStarterApps = false }
        }
    }

    private var widgetsStep: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
            ForEach(Self.starterWidgetNames, id: \.self) { name in
                widgetCard(name)
            }
        }
    }
    private func widgetCard(_ name: String) -> some View {
        let selected = starterWidgets.contains(name)
        return Button {
            if selected { starterWidgets.remove(name) }
            else { starterWidgets.insert(name) }
        } label: {
            VStack(spacing: 10) {
                WidgetCardPreview(kind: name, width: 144).accessibilityHidden(true)
                HStack {
                    Text(name).font(.islandCardTitle)
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle").foregroundStyle(selected ? DockDesign.accent : Color.secondary)
                }
            }.islandCard(padding: 14, selected: selected, hoverable: true)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var positionStep: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                ForEach(DockPosition.allCases) { position in
                    IslandChoiceCard(title: position.title, symbol: symbol(for: position),
                                     selected: dockPosition == position, vertical: true) { dockPosition = position }
                }
            }
            placementPreview
        }
    }
    private func symbol(for position: DockPosition) -> String {
        if position == .bottom { return "dock.rectangle" }
        return position == .left ? "sidebar.left" : "sidebar.right"
    }

    private var displayStep: some View {
        VStack(spacing: 12) {
            IslandChoiceCard(title: "Main display", symbol: "display", selected: displayID == nil) { displayID = nil }
            ForEach(displayOptions) { option in
                IslandChoiceCard(title: option.title, symbol: "display", selected: displayID == option.id) { displayID = option.id }
            }
            // Keep the choice from going blank when the saved display is disconnected.
            if let selectedID = displayID, !displayOptions.contains(where: { $0.id == selectedID }) {
                IslandChoiceCard(title: "Unavailable display (using main)", symbol: "display.trianglebadge.exclamationmark", selected: true) {}
            }
        }
    }

    private var placementPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: dockPosition == .bottom ? .bottom : (dockPosition == .left ? .leading : .trailing)) {
                RoundedRectangle(cornerRadius: DockDesign.Radius.stage, style: .continuous).fill(DockDesign.card)
                Group {
                    if dockPosition == .bottom {
                        HStack(spacing: 10) { previewIcons }
                    } else {
                        VStack(spacing: 6) { previewIcons }
                    }
                }
                .padding(9)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                .padding(14)
            }
            .frame(height: 160)
            Text(previewSummary).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Placement preview, \(previewSummary)")
    }

    @ViewBuilder private var previewIcons: some View {
        ForEach(["folder", "globe", "timer", "calendar"], id: \.self) { symbol in
            Image(systemName: symbol)
                .font(.system(size: 15))
                .frame(width: 27, height: 27)
                .background(DockDesign.card, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var reviewStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            reviewChoices
            VStack(alignment: .leading, spacing: 8) {
                Text("Permissions are optional and requested only when you use a feature that needs them.")
                    .font(.islandCardTitle)
                Text("Hydration reminders may request Notifications. Calendar, Reminders, Weather location, Accessibility, and Screen Recording are not needed for this setup. You can review optional permissions in Settings.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .islandCard(radius: DockDesign.Radius.stage, padding: 18)
            Label(DockProfileStatus.nativeConsequence(for: setupMode), systemImage: "lock.shield")
                .font(.caption).foregroundStyle(.secondary)
            Label("You can add, remove, or change profiles later in Manage Docks.", systemImage: "info.circle")
                .font(.caption).foregroundStyle(.secondary)
        }.fixedSize(horizontal: false, vertical: true)
    }

    private var reviewChoices: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(setupMode.title, systemImage: "checkmark.circle")
            if setupMode != .customMain {
                Label(importCurrentDock ? "Import my current macOS Dock" : "No import of the macOS Dock", systemImage: "square.and.arrow.down")
            }
            if setupMode != .nativeOnly {
                Label("Custom Dock at the \(dockPosition.title.lowercased()) edge", systemImage: "rectangle.bottomthird.inset.filled")
                if store.customProfiles.isEmpty {
                    Text("Starter widgets: \(starterWidgets.isEmpty ? "None selected" : starterWidgets.sorted().joined(separator: ", "))")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    Text("Your existing Custom Dock profile will be kept.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            } else {
                Text("No Custom Dock placement is needed for this setup. You can add a Custom Dock later from Manage Docks.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .islandCard(radius: DockDesign.Radius.stage, padding: 18)
    }

    private var displayOptions: [DisplayChoice] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return DisplayChoice(id: number.uint32Value, title: screen.localizedName)
        }
    }

    private var previewSummary: String {
        let screen = displayOptions.first(where: { $0.id == displayID })?.title ?? "Main display"
        let profileSummary = store.customProfiles.isEmpty ? "\(starterWidgets.count) starter \(starterWidgets.count == 1 ? "widget" : "widgets")" : "existing profile"
        return "\(dockPosition.title) · \(screen) · \(profileSummary)"
    }

    private func description(for mode: SetupMode) -> String {
        switch mode {
        case .nativeOnly: "Manage saved layouts for Apple's Dock."
        case .both: "Use saved macOS Dock profiles alongside a separate Custom Dock."
        case .customMain: "Use MyDock for apps and widgets. Apple’s Dock stays hidden, including at the screen edge."
        }
    }

    private func finish() {
        let importedItems: [DockItem]
        if setupMode == .customMain || !importCurrentDock {
            importedItems = []
        } else {
            do {
                importedItems = try NativeDockController.shared.readCurrentItems()
            } catch {
                importError = "Your setup was not saved. You can turn off “Import my current macOS Dock” and continue, or try again. \(error.localizedDescription)"
                return
            }
        }
        store.finishOnboarding(setupMode: setupMode,
                               customDockPosition: dockPosition,
                               customDockDisplayID: displayID,
                               importedNativeItems: importedItems,
                               starterWidgets: starterWidgets.sorted(),
                               starterApplications: includeStarterApps ? DockStarterPreset.everyday.items().filter { $0.type == .application } : [])
        guard !store.hasUnpersistedChanges, store.state.settings.onboardingComplete else {
            importError = store.persistenceError ?? "Setup could not be saved. Retry after restoring access to your data folder."
            return
        }
        onFinish()
    }

    private static let starterWidgetNames = ["Clock", "World Clock", "Stopwatch", "Countdown", "Time Progress", "Focus Timer", "Sticky Note", "Hydration", "Battery"]
}

private struct DisplayChoice: Identifiable {
    var id: UInt32
    var title: String
}
