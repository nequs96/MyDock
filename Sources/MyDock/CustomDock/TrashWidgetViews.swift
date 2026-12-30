import SwiftUI

struct TrashWidgetProvider: DockWidgetProvider {
    func compactView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(TrashCompactWidgetView())
    }

    func popoutView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(TrashPopoutWidgetView())
    }
}

private struct TrashCompactWidgetView: View {
    @ObservedObject private var status = TrashStatus.shared
    @Environment(\.dockWidgetContentWidth) private var width

    var body: some View {
        TrashDockFace(count: status.itemCount, unavailable: status.errorMessage != nil)
        .frame(width: width, height: 54)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Trash")
        .accessibilityValue(status.errorMessage ?? (status.itemCount == 0 ? "Empty" : "\(status.itemCount) items in home Trash"))
        .help(status.errorMessage ?? (status.itemCount == 0 ? "Home Trash is empty" : TrashCopy.countLabel(status.itemCount)))
    }
}

private struct TrashPopoutWidgetView: View {
    @ObservedObject private var status = TrashStatus.shared
    @State private var confirmingEmpty = false
    @State private var actionError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            trashHero

            if let errorMessage = status.errorMessage {
                WidgetNotice(message: errorMessage)
            }

            IslandActionRow {
                Button("Open Trash", action: TrashActions.openTrash)
                Button("Empty Trash…", role: .destructive) { confirmingEmpty = true }
                    .help(TrashCopy.emptyHelp)
                    .disabled(status.itemCount == 0 || status.errorMessage != nil)
            }
        }
        .padding(.bottom, 4)
        .frame(width: 300)
        .task { status.refresh() }
        .confirmationDialog(TrashCopy.emptyConfirmationTitle, isPresented: $confirmingEmpty, titleVisibility: .visible) {
            Button(TrashCopy.emptyButton, role: .destructive, action: emptyTrash)
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(TrashCopy.emptyConfirmationMessage)
        }
        .alert("Trash", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK", role: .cancel) { actionError = nil }
        } message: { Text(actionError ?? "") }
    }

    private var trashHero: some View {
        VStack(spacing: 8) {
            IslandGlyph(symbol: status.errorMessage != nil ? "exclamationmark.triangle" : status.itemCount == 0 ? "trash" : "trash.fill",
                        color: status.errorMessage != nil ? .orange : status.itemCount == 0 ? .secondary : .primary, size: 110)
            Text(status.errorMessage != nil ? "Trash Unavailable" : status.itemCount == 0 ? "Home Trash is Empty" : "\(status.itemCount) Items")
                .font(WidgetStyle.numeral(28)).multilineTextAlignment(.center)
            Text(TrashCopy.countScope)
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private func emptyTrash() {
        Task { @MainActor in
            do { try await TrashActions.emptyTrash(); status.refresh() }
            catch { actionError = error.localizedDescription }
        }
    }
}
