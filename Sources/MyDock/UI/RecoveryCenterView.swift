import AppKit
import SwiftUI

struct RecoveryCenterView: View {
    @ObservedObject var store: ProfileStore
    @ObservedObject var history: ProfileLibrary
    @State private var selected: ProfileLibraryEntry?
    @State private var message: String?
    @State private var confirmingClear = false

    var body: some View {
        SettingsCard("Recovery & history", symbol: "clock.arrow.circlepath", tint: MyDockSettingsPage.general.islandTint) {
            Text("Previous profile layouts are kept locally for 14 days, up to 25 entries and 8 MB. Credentials, connected account references, cached usage, hydration history, and running sessions are removed. Restoring creates a new profile.")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Include private text for this session", isOn: $history.includeNotes)
            Text("Includes Sticky Note text, Quick Checklist tasks, and Text Snippets in new history entries until MyDock quits. File Shelf references and Quick Links are always omitted. Turning this off does not remove text from existing history entries.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let error = history.errorMessage { Text(error).font(.caption).foregroundStyle(.orange) }
            if history.entries.isEmpty { Text("No previous layouts yet.").foregroundStyle(.secondary) }
            ForEach(history.entries) { entry in
                entryRow(entry)
            }
            Button("Clear History…", role: .destructive) { confirmingClear = true }.disabled(history.entries.isEmpty)
            if let message { Text(message).font(.caption).textSelection(.enabled) }
        }
        .confirmationDialog("Clear local profile history?", isPresented: $confirmingClear) {
            Button("Clear History", role: .destructive) { history.clear() }
        }
        .sheet(item: $selected) { entry in
            inspection(entry)
        }
    }
    private func entryRow(_ entry: ProfileLibraryEntry) -> some View {
        HStack(spacing: 12) {
            DockSymbolTile(symbol: "clock.arrow.circlepath", color: (DockProfileColor(rawValue: entry.profile.color) ?? .blue).displayColor, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.profile.name).font(.islandCardTitle)
                Text("\(entry.reason) · \(entry.recordedAt.formatted(date: .abbreviated, time: .shortened)) · \(entry.profile.items.count) items")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Inspect") { selected = entry }
            Button("Restore as New") { restore(entry) }
        }
        .padding(10)
        .background(DockDesign.fill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    private func inspection(_ entry: ProfileLibraryEntry) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            IslandSheetHeader(title: entry.profile.name,
                              subtitle: "\(entry.reason) · \(entry.recordedAt.formatted(date: .abbreviated, time: .shortened))")
            if entry.profile.kind == .custom {
                DockLayoutPreview(store: store, profile: entry.profile)
                    .islandCard(radius: DockDesign.Radius.stage, padding: 8)
            }
            DockScrollView {
                VStack(alignment: .leading, spacing: 6) { ForEach(entry.profile.items) { Text($0.displayName) } }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 250)
            .islandCard()
            HStack {
                Button("Close") { selected = nil }
                Spacer()
                Button("Restore as New") { restore(entry); selected = nil }.buttonStyle(DockButtonStyle(primary: true))
            }
        }.padding(24).frame(width: 600).background(DockDesign.page).buttonStyle(DockButtonStyle())
    }
    private func restore(_ entry: ProfileLibraryEntry) {
        do {
            let id = try store.createProfile(ProfileSanitizer.newIdentity(entry.profile))
            message = "Restored \(store.state.profiles.first(where: { $0.id == id })?.name ?? "profile")."
        } catch { message = error.localizedDescription }
    }
}
