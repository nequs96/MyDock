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
        _step = State(initialValue: min(3, max(0, initialStep)))
        self.onFinish = onFinish
        _setupMode = State(initialValue: store.state.settings.setupMode)
        _dockPosition = State(initialValue: store.state.settings.customDockPosition)
        _displayID = State(initialValue: store.state.settings.customDockDisplayID)
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    DockSymbolTile(symbol: "dock.rectangle", color: DockDesign.accent, size: 32)
                    Text("MyDock").font(.system(size: 20, weight: .bold))
                }.padding(.top, 32).padding(.bottom, 10)
                Text("Make room for what matters.").font(DockDesign.caption).foregroundStyle(.secondary)
                    .padding(.bottom, 32)
                ForEach(Array(["Welcome", "Your profile", "Placement", "Review"].enumerated()), id: \.offset) { index, title in
                    HStack(spacing: 10) {
                        Image(systemName: index < step ? "checkmark.circle.fill" : "\(index + 1).circle")
                            .foregroundStyle(index == step ? DockDesign.accent : Color.secondary).frame(width: 20)
                        Text(title).font(DockDesign.body)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
                        .background(index == step ? DockDesign.selection : .clear, in: RoundedRectangle(cornerRadius: DockDesign.Radius.row, style: .continuous))
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(index == step ? .isSelected : [])
                        .foregroundStyle(index <= step ? Color.primary : Color.secondary)
                        .padding(.bottom, 4)
                }
                Spacer()
                Text("Set up once. Refine anytime.").font(.system(size: 11)).foregroundStyle(.tertiary)
            }.padding(.horizontal, 20).padding(.bottom, 24).frame(width: 212).background(DockDesign.sidebar)
            Rectangle().fill(DockDesign.hairline).frame(width: 1)
            VStack(alignment: .leading, spacing: 24) {
                DockScreenHeader(eyebrow: "Step \(step + 1) of 4", title: stepTitle, subtitle: stepSubtitle)
                DockScrollView {
                    Group {
                        switch step {
                        case 0: modeStep
                        case 1: profilesStep
                        case 2: placementStep
                        default: reviewStep
                        }
                    }.frame(maxWidth: .infinity, alignment: .topLeading)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack {
                    if step > 0 { Button("Back") { step -= 1 } }
                    Spacer()
                    Button(step < 3 ? "Continue" : "Finish Setup") {
                        if step < 3 { step += 1 } else { finish() }
                    }.buttonStyle(DockButtonStyle(primary: true)).keyboardShortcut(.defaultAction)
                }
            }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 740, minHeight: 540)
        .background(DockDesign.page).buttonStyle(DockButtonStyle())
        .tint(DockDesign.accent).font(DockDesign.body).toggleStyle(SettingsSwitchStyle())
        .alert("Could not finish setup", isPresented: Binding(
            get: { importError != nil }, set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) { importError = nil }
        } message: { Text(importError ?? "") }
    }

    private var stepTitle: String {
        switch step {
        case 0: "Welcome to MyDock"
        case 1: "Make it yours"
        case 2: "Find its place"
        default: "You're ready"
        }
    }
    private var stepSubtitle: String {
        switch step {
        case 0: "Choose how you'd like to use your Dock."
        case 1: "Start with your apps and a few useful widgets."
        case 2: "Choose the screen and edge that work for you."
        default: "Review your choices. You can change them any time."
        }
    }

    private var modeStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(SetupMode.allCases) { mode in
                Button { setupMode = mode } label: {
                    HStack(spacing: 12) {
                        Image(systemName: setupMode == mode ? "largecircle.fill.circle" : "circle")
                            .font(.system(size: 16)).foregroundStyle(setupMode == mode ? Color.accentColor : Color.secondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(mode.title).font(.headline)
                            Text(description(for: mode)).font(.callout).foregroundStyle(.secondary)
                            Text(DockProfileStatus.nativeConsequence(for: mode)).font(DockDesign.caption).foregroundStyle(.tertiary)
                        }
                        Spacer()
                    }
                    .padding(12).frame(minHeight: 88).contentShape(Rectangle())
                    .background(setupMode == mode ? DockDesign.accent.opacity(0.10) : DockDesign.card, in: RoundedRectangle(cornerRadius: DockDesign.Radius.group, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DockDesign.Radius.group, style: .continuous)
                        .strokeBorder(setupMode == mode ? DockDesign.accent : DockDesign.hairline, lineWidth: setupMode == mode ? 1.5 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(setupMode == mode ? .isSelected : [])
            }
        }
    }

    private var profilesStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Start with a profile").font(.title3.weight(.semibold))
            if setupMode != .customMain {
                Toggle("Import my current macOS Dock", isOn: $importCurrentDock)
                Text("MyDock reads your pinned apps and spacer order. It does not apply changes to the macOS Dock during setup.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if setupMode != .nativeOnly {
                if store.customProfiles.isEmpty {
                    Text("Choose starter widgets for your Custom Dock.")
                    Toggle("Include installed starter apps", isOn: $includeStarterApps)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 144))], spacing: 8) {
                        ForEach(Self.starterWidgetNames, id: \.self) { name in
                            let selected = starterWidgets.contains(name)
                            Button {
                                if selected { starterWidgets.remove(name) }
                                else { starterWidgets.insert(name) }
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    WidgetCardPreview(kind: name, width: 128).accessibilityHidden(true)
                                    HStack {
                                        Text(name).font(DockDesign.caption)
                                        Spacer()
                                        Image(systemName: selected ? "checkmark.circle.fill" : "circle").foregroundStyle(selected ? DockDesign.accent : Color.secondary)
                                    }
                                }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(selected ? DockDesign.accent.opacity(0.10) : DockDesign.card, in: RoundedRectangle(cornerRadius: DockDesign.Radius.group, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: DockDesign.Radius.group, style: .continuous)
                                        .strokeBorder(selected ? DockDesign.accent : DockDesign.hairline, lineWidth: selected ? 1.5 : 1))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                } else {
                    Text("Your existing Custom Dock profile will be kept. Starter widget choices apply when setup creates a new profile.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Label("You can add, remove, or change profiles later in Manage Docks.", systemImage: "info.circle")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var placementStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            if setupMode == .nativeOnly {
                Text("macOS Dock only").font(.title3.weight(.semibold))
                Text("No Custom Dock placement is needed for this setup. You can add a Custom Dock later from Manage Docks.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Text("Choose the Custom Dock placement.").font(.title3.weight(.semibold))
                SettingsControlRow(title: "Position") {
                    Picker("Edge", selection: $dockPosition) {
                        ForEach(DockPosition.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented).frame(width: 200)
                }
                SettingsControlRow(title: "Display") {
                    Picker("Display", selection: $displayID) {
                        Text("Main display").tag(Optional<UInt32>.none)
                        ForEach(displayOptions) { option in Text(option.title).tag(Optional(option.id)) }
                        // Keep the picker from going blank when the saved display is disconnected.
                        if let selectedID = displayID, !displayOptions.contains(where: { $0.id == selectedID }) {
                            Text("Unavailable display (using main)").tag(Optional(selectedID))
                        }
                    }
                }
                placementPreview
                Text("Placement, display, size, and auto-hide can be changed later in Settings.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var placementPreview: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Placement preview").font(.headline)
            ZStack(alignment: dockPosition == .bottom ? .bottom : (dockPosition == .left ? .leading : .trailing)) {
                RoundedRectangle(cornerRadius: 12).fill(DockDesign.sidebar)
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(DockDesign.hairline, lineWidth: 0.5))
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
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(AppSurface())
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
        VStack(alignment: .leading, spacing: 16) {
            Text("Ready to use MyDock").font(.title3.weight(.semibold))
            Label(setupMode.title, systemImage: "checkmark.circle")
            if setupMode != .nativeOnly {
                Label("Custom Dock at the \(dockPosition.title.lowercased()) edge", systemImage: "rectangle.bottomthird.inset.filled")
                if store.customProfiles.isEmpty {
                    Text("Starter widgets: \(starterWidgets.sorted().joined(separator: ", ").isEmpty ? "None selected" : starterWidgets.sorted().joined(separator: ", "))")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    Text("Your existing Custom Dock profile will be kept.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            Divider()
            Text("Permissions are optional and requested only when you use a feature that needs them.")
                .font(.headline)
            Text("Hydration reminders may request Notifications. Calendar, Reminders, Weather location, Accessibility, and Screen Recording are not needed for this setup. You can review optional permissions in Settings.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
            Label(DockProfileStatus.nativeConsequence(for: setupMode), systemImage: "lock.shield")
                .font(.caption).foregroundStyle(.secondary)
        }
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
