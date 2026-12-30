import AppKit
import CoreGraphics
import CoreLocation
import EventKit
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

extension SettingsView {
    // MARK: General

    var generalPage: some View {
        SettingsColumn {
            SettingsHero(page: .general)
            AppLifecycleSettingsView()
            RecoveryCenterView(store: store, history: store.history)
            savedDocksCard
            PrivacyHelpSection()
            DisclosureGroup("Advanced", isExpanded: $advancedExpanded) {
                diagnosticsCard.padding(.top, 10)
            }
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .settingsTile()
        }
    }

    private var savedDocksCard: some View {
        SettingsCard("Saved Docks", symbol: "externaldrive", tint: MyDockSettingsPage.general.islandTint) {
            HStack(spacing: 10) {
                profileCount("macOS Dock profiles", store.nativeProfiles.count)
                profileCount("Custom Dock profiles", store.customProfiles.count)
            }
            Toggle("Include personal widget data", isOn: $includePersonalBackupData)
            SettingsNote(includePersonalBackupData
                         ? "Includes notes, checklists, snippets, shelf files, histories, timers, alarms and saved selections. Keep this file private. Credentials, permissions and cached provider readings are always excluded."
                         : "Layout only: notes, checklists, snippets, histories, timers, alarms, local calendar selections and connection assignments are removed. App, file, folder, and link locations remain in the layout. Cached provider readings are never included.")
            HStack {
                Button("Back Up…") { exportBackup() }.buttonStyle(DockButtonStyle(primary: true))
                Button("Restore…") { importBackup() }
            }
            if let backupMessage { Text(backupMessage).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
        }
    }

    private func profileCount(_ title: String, _ count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count)").font(.system(size: 26, weight: .heavy, design: .rounded)).monospacedDigit()
            Text(title).font(DockDesign.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .settingsTile()
    }

    private var diagnosticsCard: some View {
        SettingsCard("Diagnostics", symbol: "stethoscope", tint: MyDockSettingsPage.general.islandTint) {
            SettingsNote("Export a redacted status report for troubleshooting. It contains app and macOS versions, item counts, appearance choices, save status, and recent event codes. It excludes profile names, app and file paths, URLs, note text, calendar content, credentials, and window images.")
            Button("Export Diagnostics…") { exportDiagnostics() }
            if let diagnosticsMessage {
                Text(diagnosticsMessage).font(.caption).foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .font(.system(size: 13))
    }

    // MARK: Shortcuts

    var shortcutsPage: some View {
        SettingsColumn {
            SettingsHero(page: .shortcuts)
            SettingsCard("Global profile shortcuts", symbol: "command", tint: MyDockSettingsPage.shortcuts.islandTint) {
                SettingsNote("Assign a keyboard shortcut to switch to any saved macOS Dock or Custom Dock profile. Shortcuts work while MyDock is in the background, require at least two modifiers, and are stored only on this Mac.")
                shortcutList
            }
            SettingsCard("Shortcut privacy", symbol: "lock", tint: MyDockSettingsPage.shortcuts.islandTint) {
                SettingsNote("Shortcuts are excluded from profile backups because key combinations are local to this Mac. MyDock shows a warning beside any shortcut the system could not register.")
            }
        }
    }

    @ViewBuilder private var shortcutList: some View {
        if store.state.profiles.isEmpty {
            Text("Create a Dock profile in Manage Docks to assign a shortcut.")
                .font(.callout).foregroundStyle(.secondary)
        } else {
            ForEach(store.state.profiles) { profile in
                SettingsShortcutRow(
                    profile: profile,
                    shortcut: shortcutBindings.shortcut(for: profile.id),
                    registrationMessage: shortcutController.statusMessages[profile.id],
                    edit: { editingShortcutProfile = profile }
                )
            }
        }
    }

    // MARK: Permissions

    var permissionsPage: some View {
        SettingsColumn {
            SettingsHero(page: .permissions)
            SettingsCard("Permission status", symbol: "checkmark.shield", tint: MyDockSettingsPage.permissions.islandTint,
                         subtitle: "MyDock asks only when you use a feature that needs access. Automation approval is managed separately for each app MyDock controls.") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10, alignment: .top)], alignment: .leading, spacing: 10) {
                    ForEach(permissionRows) { row in PermissionTile(row: row) }
                }
                HStack {
                    Button("Refresh Status") { Task { await refreshPermissionStatuses() } }
                    Spacer()
                    Text("Refresh after changing a permission.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .task { await refreshPermissionStatuses() }
    }

    // MARK: Integrations

    var integrationsPage: some View {
        SettingsColumn {
            SettingsHero(page: .integrations)
            aiAccountsCard
            ConnectionsCenterView(store: store)
            PrivacyHelpSection()
            marketCard
            copilotCard
        }
        .onAppear {
            updateMarketAPIKeyState()
            updateCopilotCredentialState()
        }
    }

    private var integrationTint: Color { MyDockSettingsPage.integrations.islandTint }

    private var aiAccountsCard: some View {
        SettingsCard("AI accounts on this Mac", symbol: "sparkles", tint: integrationTint,
                     subtitle: "MyDock finds existing Codex and Claude Code accounts automatically. Sign in with the provider to connect a new account.") {
            AIAccountConnectionView(provider: .codex, allowsAccountActions: store.allowsSystemChanges)
                .settingsTile()
            AIAccountConnectionView(provider: .claude, allowsAccountActions: store.allowsSystemChanges, showsLimitsSetup: true)
                .settingsTile()
        }
    }

    private var marketCard: some View {
        SettingsCard("Market data", symbol: "chart.line.uptrend.xyaxis", tint: integrationTint) {
            integrationSummary("Alpha Vantage", symbol: "chart.line.uptrend.xyaxis", connected: marketAPIKeySaved)
            DisclosureGroup("Manage API key", isExpanded: $marketConnectionExpanded) {
                marketKeyForm.padding(.top, 12)
            }
            if let marketAPIKeyMessage {
                Text(marketAPIKeyMessage).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
    }

    private var marketKeyForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsNote("Stock and Watchlist use Alpha Vantage's end-of-day market data. Create a personal API key on their website; free-tier request limits apply. The key is stored in this Mac's Keychain and is never included in backups.")
            SecureField(marketAPIKeySaved ? "Key saved in Keychain" : "Alpha Vantage API key", text: $marketAPIKeyDraft)
                .textFieldStyle(DockTextFieldStyle())
            HStack {
                Button("Save Key") { saveMarketAPIKey() }
                    .disabled(marketAPIKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Remove Key", role: .destructive) { removeMarketAPIKey() }
                    .disabled(!marketAPIKeySaved)
                Spacer()
                if let url = URL(string: "https://www.alphavantage.co/support/#api-key") {
                    Link("Get a key", destination: url)
                }
            }
        }
    }

    private var copilotCard: some View {
        SettingsCard("GitHub Copilot usage", symbol: "person.crop.circle.badge.checkmark", tint: integrationTint) {
            integrationSummary("GitHub Copilot", symbol: "sparkles", connected: copilotCredentialsSaved)
            DisclosureGroup("Manage credentials", isExpanded: $copilotConnectionExpanded) {
                copilotForm.padding(.top, 12)
            }
            if let copilotCredentialsMessage {
                Text(copilotCredentialsMessage).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
    }

    private var copilotForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            SettingsNote("Connect a personal Copilot plan to show AI-credit usage in AI Limits. MyDock uses GitHub's read-only billing endpoint. Organization or enterprise billed usage is not included. The fine-grained token needs Plan: read access; the secret stays in this Mac's Keychain and is excluded from profiles and backups.")
            TextField("GitHub username", text: $copilotUsernameDraft)
                .textFieldStyle(DockTextFieldStyle())
                .textContentType(.username)
                .autocorrectionDisabled()
            SecureField(copilotCredentialsSaved ? "Replace saved fine-grained token" : "Fine-grained personal access token",
                        text: $copilotTokenDraft)
                .textFieldStyle(DockTextFieldStyle())
                .textContentType(.password)
                .autocorrectionDisabled()
            copilotButtons
        }
    }

    private var copilotButtons: some View {
        HStack {
            Button(copilotCredentialsSaved ? "Update Credentials" : "Save Credentials") {
                saveCopilotCredentials()
            }
            .disabled(copilotTokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                      !GitHubCopilotUsernamePolicy.isValid(copilotUsernameDraft))
            Button("Remove Credentials", role: .destructive) { removeCopilotCredentials() }
                .disabled(!copilotCredentialsSaved)
            Spacer()
            if let url = URL(string: "https://github.com/settings/personal-access-tokens/new") {
                Link("Create token", destination: url)
            }
        }
    }

    private func integrationSummary(_ title: String, symbol: String, connected: Bool) -> some View {
        HStack(spacing: 12) {
            SettingsDisc(symbol: symbol, color: connected ? .green : .gray, size: 30)
            Text(title).font(.system(size: 13, weight: .semibold, design: .rounded))
            Spacer()
            DockStatusChip(text: connected ? "Connected" : "Not connected", color: connected ? .green : .gray)
        }.settingsTile()
    }

    // MARK: Actions

    func exportBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "MyDock-Backup.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let profiles = includePersonalBackupData ? store.state.profiles : store.state.profiles.map { ProfileSanitizer.sanitize($0) }
            let data = try BackupManager.makeArchive(from: profiles)
            try data.write(to: url, options: .atomic)
            backupMessage = "Saved \(store.state.profiles.count) profile(s)."
            DiagnosticsService.shared.record(.backupExported)
        } catch {
            backupMessage = error.localizedDescription
            DiagnosticsService.shared.record(.backupOperationFailed)
        }
    }

    func importBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let report = try BackupManager.readArchive(from: url)
            try store.importProfiles(report.importedProfiles)
            var message = "Restored \(report.importedProfiles.count) profile(s)."
            if !report.missingItems.isEmpty {
                message += " Missing apps or paths: " + report.missingItems.joined(separator: "; ")
            }
            backupMessage = message
            DiagnosticsService.shared.record(.backupImported)
        } catch {
            backupMessage = error.localizedDescription
            DiagnosticsService.shared.record(.backupOperationFailed)
        }
    }

    func exportDiagnostics() {
        do {
            diagnosticsPreview = DiagnosticsPreviewPayload(data: try DiagnosticsService.shared.reportData(for: store))
            diagnosticsMessage = nil
        } catch {
            diagnosticsMessage = "Could not prepare diagnostics: \(error.localizedDescription)"
        }
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    @MainActor
    func refreshPermissionStatuses() async {
        let notificationSettings = AppRuntimeEnvironment.allowsNativeEffects
            ? await UNUserNotificationCenter.current().notificationSettings() : nil
        permissionRows = [
            PermissionOverviewRow(name: "Accessibility",
                                  status: WindowAccessibilityService.isTrusted() ? "Allowed — window controls are available." : "Not allowed — minimized-window controls are unavailable.",
                                  settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"),
            PermissionOverviewRow(name: "Screen Recording",
                                  status: CGPreflightScreenCaptureAccess() ? "Allowed — the optional switch effect can capture displays." : "Not allowed — native Dock switches continue without the visual freeze.",
                                  settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"),
            PermissionOverviewRow(name: "Notifications",
                                  status: notificationSettings.map { notificationStatus($0.authorizationStatus) } ?? "Unavailable in this isolated run.",
                                  settingsURL: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"),
            PermissionOverviewRow(name: "Calendar",
                                  status: eventStatus(EKEventStore.authorizationStatus(for: .event)),
                                  settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars"),
            PermissionOverviewRow(name: "Reminders",
                                  status: eventStatus(EKEventStore.authorizationStatus(for: .reminder)),
                                  settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders"),
            PermissionOverviewRow(name: "Location",
                                  status: locationStatus(CLLocationManager().authorizationStatus),
                                  settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"),
            PermissionOverviewRow(name: "Automation",
                                  status: "Per-app approval; MyDock cannot read a universal status. A prompt appears when you use Now Playing or confirm Empty Trash.",
                                  settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
        ]
        DiagnosticsService.shared.record(.permissionStatusRefreshed)
    }

    func notificationStatus(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: "Not requested — alarms, countdowns, and hydration reminders ask when enabled."
        case .denied: "Denied — scheduled alerts will not appear."
        case .authorized, .provisional, .ephemeral: "Allowed — scheduled alerts can appear."
        @unknown default: "Status unavailable."
        }
    }

    func eventStatus(_ status: EKAuthorizationStatus) -> String {
        if #available(macOS 14.0, *) {
            if status == .fullAccess { return "Full access allowed." }
            if status == .writeOnly { return "Write-only access; MyDock needs read access for this widget." }
        }
        return switch status {
        case .notDetermined: "Not requested — access is requested when the widget opens."
        case .restricted: "Restricted by macOS or device policy."
        case .denied: "Denied — open System Settings to allow access."
        default: "Allowed."
        }
    }

    func locationStatus(_ status: CLAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: "Not requested — only the Weather current-location action asks."
        case .restricted: "Restricted by macOS or device policy."
        case .denied: "Denied — city search still works without location access."
        case .authorizedAlways, .authorized: "Allowed."
        case .authorizedWhenInUse: "Allowed while using MyDock."
        @unknown default: "Status unavailable."
        }
    }

    func updateMarketAPIKeyState() {
        do {
            marketAPIKeySaved = try MarketAPIKeyStore.read() != nil
            if marketAPIKeySaved { marketAPIKeyMessage = "The key is saved locally in Keychain." }
        } catch {
            marketAPIKeySaved = false
            marketAPIKeyMessage = error.localizedDescription
        }
    }

    func updateCopilotCredentialState() {
        do {
            let credentials = try GitHubCopilotCredentialStore.read()
            copilotCredentialsSaved = credentials != nil
            copilotUsernameDraft = credentials?.username ?? ""
            if copilotCredentialsSaved {
                copilotCredentialsMessage = "Personal GitHub credentials are saved in this Mac's Keychain."
            }
        } catch {
            copilotCredentialsSaved = false
            copilotCredentialsMessage = error.localizedDescription
        }
    }

    func saveCopilotCredentials() {
        do {
            try GitHubCopilotCredentialStore.write(username: copilotUsernameDraft, token: copilotTokenDraft)
            store.invalidateCopilotLimitReadings()
            copilotTokenDraft = ""
            copilotCredentialsSaved = true
            copilotCredentialsMessage = "Saved in Keychain. AI Limits can now read personal Copilot billing usage."
        } catch {
            copilotCredentialsMessage = error.localizedDescription
        }
    }

    func removeCopilotCredentials() {
        do {
            try GitHubCopilotCredentialStore.delete()
            store.invalidateCopilotLimitReadings()
            copilotTokenDraft = ""
            copilotCredentialsSaved = false
            copilotCredentialsMessage = "Removed from Keychain."
        } catch {
            copilotCredentialsMessage = error.localizedDescription
        }
    }

    var supportsScreenCaptureFreeze: Bool {
        if #available(macOS 14.0, *) { return true }
        return false
    }

    var supportsLiquidGlass: Bool {
        if #available(macOS 26.0, *) { return true }
        return false
    }

    func saveMarketAPIKey() {
        let key = marketAPIKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        do {
            try MarketAPIKeyStore.write(key)
            marketAPIKeyDraft = ""
            marketAPIKeySaved = true
            store.widgetData.connectionsDidChange()
            marketAPIKeyMessage = "Saved in Keychain. The Stock and Watchlist widgets can use it now."
        } catch {
            marketAPIKeyMessage = error.localizedDescription
        }
    }

    func selectNativeProfile(_ id: UUID?) {
        guard store.allowsSystemChanges else { nativeProfileSwitchMessage = "Native Dock changes are disabled in the visual preview."; return }
        guard !isApplyingNativeProfile else { return }
        nativeProfileSwitchMessage = nil
        nativeProfileSwitchFailedID = nil
        guard let id else {
            store.updateSettings { $0.activeNativeProfileID = nil }
            return
        }
        guard let profile = store.nativeProfiles.first(where: { $0.id == id }) else {
            nativeProfileSwitchFailedID = nil
            nativeProfileSwitchMessage = "That macOS Dock profile is no longer available. Refresh the profile list and try again."
            return
        }

        isApplyingNativeProfile = true
        nativeProfileSwitchTargetID = id
        Task { @MainActor in
            defer {
                isApplyingNativeProfile = false
                nativeProfileSwitchTargetID = nil
            }
            do {
                try await NativeDockController.shared.apply(profile)
                store.recordAppliedNativeProfile(id)
                nativeProfileSwitchMessage = "Applied “\(profile.name)”."
            } catch {
                nativeProfileSwitchFailedID = id
                nativeProfileSwitchMessage = "Could not apply “\(profile.name)”: \(error.localizedDescription)"
            }
        }
    }

    func removeMarketAPIKey() {
        do {
            try MarketAPIKeyStore.delete()
            store.widgetData.connectionsDidChange()
            marketAPIKeyDraft = ""
            marketAPIKeySaved = false
            marketAPIKeyMessage = "Removed from Keychain."
        } catch {
            marketAPIKeyMessage = error.localizedDescription
        }
    }

    var displayOptions: [DisplayOption] {
        NSScreen.screens.compactMap { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
            return DisplayOption(id: number.uint32Value, title: screen.localizedName)
        }
    }
}

struct PermissionOverviewRow: Identifiable {
    var name: String
    var status: String
    var settingsURL: String?
    var id: String { name }
    var granted: Bool { status.hasPrefix("Allowed") || status.hasPrefix("Full access") }
    var summary: String {
        if granted { return "Granted" }
        if status.hasPrefix("Not requested") { return "Not requested" }
        if status.hasPrefix("Per-app") { return "Per-app" }
        return "Not granted"
    }
    var explanation: String { status.components(separatedBy: " — ").last ?? status }
    var symbol: String {
        switch name {
        case "Accessibility": "accessibility"; case "Screen Recording": "rectangle.on.rectangle"
        case "Notifications": "bell"; case "Calendar": "calendar"; case "Reminders": "checklist"
        case "Location": "location"; default: "gearshape.2"
        }
    }
}

private struct PermissionTile: View {
    var row: PermissionOverviewRow
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                SettingsDisc(symbol: row.symbol, color: row.granted ? .green : .gray, size: 30)
                Text(row.name).font(.system(size: 13, weight: .bold, design: .rounded))
                Spacer(minLength: 4)
                DockStatusChip(text: row.summary, color: row.granted ? .green : .gray)
            }
            Text(row.explanation).font(DockDesign.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let settingsURL = row.settingsURL, let url = URL(string: settingsURL) {
                Link("Open Settings", destination: url).buttonStyle(DockButtonStyle())
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
        .settingsTile()
    }
}

private struct SettingsShortcutRow: View {
    var profile: DockProfile
    var shortcut: DockShortcut?
    var registrationMessage: String?
    var edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                SettingsDisc(symbol: "dock.rectangle", color: (DockProfileColor(rawValue: profile.color) ?? .blue).displayColor, size: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(profile.name).font(.system(size: 13, weight: .bold, design: .rounded)).lineLimit(1)
                    Text(profile.kind.title).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(shortcut?.displayString ?? "—").font(.system(size: 13, weight: .semibold).monospaced())
                    .foregroundStyle(shortcut == nil ? Color.secondary : Color.primary)
                    .padding(.horizontal, 12).frame(minWidth: 84, minHeight: 30)
                    .background(DockDesign.input, in: Capsule())
                    .overlay(Capsule().strokeBorder(DockDesign.hairline, lineWidth: 1))
                Button(shortcut == nil ? "Set…" : "Change…", action: edit)
                    .accessibilityLabel("\(shortcut == nil ? "Set" : "Edit") keyboard shortcut for \(profile.name)")
            }
            if let registrationMessage {
                Label(registrationMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(DockDesign.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
        }
        .settingsTile()
    }
}

struct DisplayOption: Identifiable {
    var id: UInt32
    var title: String
}
