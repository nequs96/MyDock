import AppKit
import CoreGraphics
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: ProfileStore
    @DockAccessibilityStyle() var accessibility
    var embeddedInWorkspace = false
    var sidebarVisible = true
    @ObservedObject var shortcutBindings = DockShortcutStore.shared
    @ObservedObject var shortcutController = GlobalShortcutController.shared
    private let initialPage: MyDockSettingsPage?
    @State var selectedPage: MyDockSettingsPage
    @State var settingsSearch = ""
    @State var appearanceProfileID: UUID?
    @State var previousAppearance: SettingsAppearanceEditing.Undo?
    @State var appearanceScopeMessage: String?
    @State var previewBackdrop: CustomDockTheme = .system
    @State var diagnosticsPreview: DiagnosticsPreviewPayload?
    @State var editingAppearanceContinuously = false
    @State var editingShortcutProfile: DockProfile?
    @State var backupMessage: String?
    @State var includePersonalBackupData = true
    @State var diagnosticsMessage: String?
    @State var advancedExpanded = false
    @State var marketConnectionExpanded = false
    @State var copilotConnectionExpanded = false
    @State var marketAPIKeyDraft = ""
    @State var marketAPIKeySaved = false
    @State var marketAPIKeyMessage: String?
    @State var copilotUsernameDraft = ""
    @State var copilotTokenDraft = ""
    @State var copilotCredentialsSaved = false
    @State var copilotCredentialsMessage: String?
    @State var permissionRows: [PermissionOverviewRow] = []
    @State var screenCaptureMessage: String?
    @State var windowPreviewMessage: String?
    @State var nativeProfileSwitchMessage: String?
    @State var nativeProfileSwitchFailedID: UUID?
    @State var nativeProfileSwitchTargetID: UUID?
    @State var isApplyingNativeProfile = false
    @ObservedObject var nativeDockAutoSave = NativeDockAutoSaveMonitor.shared
    @ObservedObject var nativeDockVisibility = NativeDockAutoHideController.shared
    @ObservedObject var nativeDock = NativeDockController.shared

    init(store: ProfileStore, initialPage: MyDockSettingsPage? = nil,
         embeddedInWorkspace: Bool = false, sidebarVisible: Bool = true) {
        self.store = store
        self.initialPage = initialPage
        self.embeddedInWorkspace = embeddedInWorkspace
        self.sidebarVisible = sidebarVisible
        _selectedPage = State(initialValue: initialPage ?? store.state.settings.lastSettingsPage)
        _appearanceProfileID = State(initialValue: store.activeCustomProfile?.id)
    }

    var body: some View {
        chrome
            .frame(minHeight: 520)
            .background(DockDesign.page)
            .font(.system(size: 13))
            .tint(DockDesign.accent)
            .onAppear {
                if let initialPage { persistSettingsPage(initialPage) }
            }
            .onChange(of: appearanceProfileID) { _ in
                previousAppearance = nil
                editingAppearanceContinuously = false
            }
            .onChange(of: store.customProfiles.map(\.id)) { ids in
                if let id = appearanceProfileID, !ids.contains(id) {
                    appearanceProfileID = nil
                    editingAppearanceContinuously = false
                    appearanceScopeMessage = "The selected Dock was removed. Editing app defaults now."
                }
            }
            .sheet(item: $diagnosticsPreview) { payload in
                DiagnosticsPreviewSheet(payload: payload) { diagnosticsPreview = nil } saved: {
                    diagnosticsMessage = "Saved the reviewed redacted diagnostics."
                    diagnosticsPreview = nil
                }
            }
            .onChange(of: selectedPage) { page in persistSettingsPage(page) }
            .onChange(of: store.state.settings.lastSettingsPage) { selectedPage = $0 }
            .sheet(item: $editingShortcutProfile) { profile in
                KeyboardShortcutEditor(profileID: profile.id,
                                       profileName: profile.name,
                                       bindings: shortcutBindings,
                                       controller: shortcutController) {
                    editingShortcutProfile = nil
                }
            }
    }

    private var chrome: some View {
        VStack(spacing: 0) {
            recoveryBanner
            persistenceBanner
            if !sidebarVisible { topNavigation }
            HStack(spacing: 0) {
                if sidebarVisible { sidebar }
                pageArea
            }
        }
    }

    @ViewBuilder private var recoveryBanner: some View {
        if let message = nativeDock.recoveryError {
            HStack {
                Label("macOS Dock recovery required: " + message, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Restore Previous Dock") { Task { try? await nativeDock.recoverInterruptedTransaction() } }
                    .disabled(!store.allowsSystemChanges)
                    .disabled(nativeDock.health == .recovering)
            }
            .padding(14)
            .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 16).padding(.top, 12)
        }
    }

    @ViewBuilder private var persistenceBanner: some View {
        if store.hasUnpersistedChanges || store.persistenceError != nil {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(store.hasUnpersistedChanges ? "Changes not saved" : "MyDock data needs attention",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.callout.weight(.semibold)).foregroundStyle(.orange)
                    Text(store.persistenceError ?? "MyDock has changes waiting to be saved.")
                        .font(.caption).textSelection(.enabled)
                }
                Spacer(minLength: 8)
                Button("Retry Save") { store.commit() }
                    .controlSize(.small)
                    .disabled(!store.canRetryPersistence || !store.hasUnpersistedChanges)
            }
            .padding(14)
            .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 16).padding(.top, 12)
        }
    }

    // MARK: Navigation

    private var visiblePages: [MyDockSettingsPage] {
        SettingsSearchCatalog.pages(matching: settingsSearch)
    }

    private func openPage(_ page: MyDockSettingsPage) {
        selectedPage = page
        settingsSearch = ""
    }

    /// Capsule chips used when Settings shares the workspace with the Dock list.
    private var topNavigation: some View {
        VStack(alignment: .leading, spacing: 10) {
            // The window header already names the page; only the embedded workspace needs a heading here.
            if embeddedInWorkspace {
                HStack(spacing: 12) {
                    Text("Settings").font(DockDesign.headerTitle).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    DockSearchField(placeholder: "Search Settings", text: $settingsSearch)
                        .frame(maxWidth: 240)
                }
            }
            // Keep every section visible, wrapping on narrow windows.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 124, maximum: 180), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(MyDockSettingsPage.allCases) { page in
                    SettingsPageChip(page: page, selected: selectedPage == page) { openPage(page) }
                }
            }
        }
        .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 8)
    }

    /// A floating island holding the search field and the category pills.
    private var sidebar: some View {
        let shape = RoundedRectangle(cornerRadius: DockDesign.Radius.stage, style: .continuous)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Settings").font(.system(size: 24, weight: .heavy, design: .rounded))
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 18).padding(.top, 20)
            DockSearchField(placeholder: "Search Settings", text: $settingsSearch)
                .padding(.horizontal, 14)
            DockScrollView {
                sidebarRows.padding(.horizontal, 10).padding(.bottom, 14)
            }
        }
        .frame(width: DockDesign.sidebarWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DockDesign.card, in: shape)
        .overlay(shape.strokeBorder(DockDesign.Outline.color(accessibility.contrast),
                                    lineWidth: DockDesign.Outline.controlWidth(accessibility.contrast)))
        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        .padding(.leading, 14).padding(.vertical, 14)
    }

    private var sidebarRows: some View {
        VStack(spacing: 4) {
            ForEach(["Your Dock", "App", "Connections"], id: \.self) { group in
                sidebarGroup(group)
            }
            if visiblePages.isEmpty {
                Text("No matching settings").font(DockDesign.caption)
                    .foregroundStyle(.secondary).padding(16)
            }
        }
    }

    @ViewBuilder private func sidebarGroup(_ group: String) -> some View {
        let pages = visiblePages.filter { Self.group(of: $0) == group }
        if !pages.isEmpty {
            SidebarSectionTitle(title: group).frame(maxWidth: .infinity, alignment: .leading)
            ForEach(pages) { page in
                SettingsSidebarPill(page: page, selected: selectedPage == page) { openPage(page) }
            }
        }
    }

    private static func group(of page: MyDockSettingsPage) -> String {
        switch page {
        case .dock, .appearance, .behavior: "Your Dock"
        case .general, .shortcuts: "App"
        case .integrations, .permissions: "Connections"
        }
    }

    private var pageArea: some View {
        ScrollViewReader { proxy in
            if !settingsSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                SettingsSearchResults(query: settingsSearch) { result in
                    selectedPage = result.page
                    settingsSearch = ""
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(100))
                        proxy.scrollTo(result.section, anchor: .top)
                    }
                }
            } else {
                currentPage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var currentPage: some View {
        switch selectedPage {
        case .dock: dockPage
        case .appearance: appearancePage
        case .behavior: behaviorPage
        case .general: generalPage
        case .shortcuts: shortcutsPage
        case .permissions: permissionsPage
        case .integrations: integrationsPage
        }
    }

    private func persistSettingsPage(_ page: MyDockSettingsPage) {
        guard store.state.settings.lastSettingsPage != page else { return }
        store.updateSettings { $0.lastSettingsPage = page }
    }
}

private struct SettingsPageChip: View {
    var page: MyDockSettingsPage
    var selected: Bool
    var action: () -> Void
    @State private var hovered = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                SettingsDisc(symbol: page.symbol, color: page.islandTint, size: 22)
                Text(page.title).font(.system(size: 12, weight: selected ? .bold : .medium, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7).frame(height: 36).frame(maxWidth: .infinity)
            .background(selected ? page.islandTint.opacity(0.18) : (hovered ? DockDesign.fillHover : DockDesign.card), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? page.islandTint : DockDesign.hairline, lineWidth: selected ? 1.5 : 0.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct SettingsSidebarPill: View {
    var page: MyDockSettingsPage
    var selected: Bool
    var action: () -> Void
    @State private var hovered = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                SettingsDisc(symbol: page.symbol, color: page.islandTint, size: 26)
                Text(page.title).font(.system(size: 13, weight: selected ? .bold : .medium, design: .rounded))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).frame(height: 40).frame(maxWidth: .infinity)
            .background(selected ? page.islandTint.opacity(0.18) : (hovered ? DockDesign.hover : .clear), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? page.islandTint.opacity(0.7) : .clear, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
