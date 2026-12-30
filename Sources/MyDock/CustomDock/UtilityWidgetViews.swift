import AppKit
import SwiftUI

struct DiskSpaceSnapshot: Equatable, Sendable {
    var name: String
    var totalBytes: Int64
    var availableBytes: Int64
    var usedFraction: Double { totalBytes > 0 ? Double(totalBytes - min(totalBytes, max(0, availableBytes))) / Double(totalBytes) : 0 }
    var availableText: String { ByteCountFormatter.string(fromByteCount: availableBytes, countStyle: .file) }
    var totalText: String { ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file) }
    static func read() -> Self? {
        let url = FileManager.default.homeDirectoryForCurrentUser
        guard let values = try? url.resourceValues(forKeys: [.volumeLocalizedNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey]),
              let total = values.volumeTotalCapacity, total > 0, let available = values.volumeAvailableCapacity else { return nil }
        return Self(name: values.volumeLocalizedName ?? "Startup disk", totalBytes: Int64(total), availableBytes: Int64(max(0, available)))
    }
}

struct DiskSpaceWidgetProvider: DockWidgetProvider {
    func compactView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView { AnyView(DiskSpaceView(compact: true)) }
    func popoutView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView { AnyView(DiskSpaceView()) }
}

private struct DiskSpaceView: View {
    var compact = false
    @State private var snapshot: DiskSpaceSnapshot?
    @State private var sampledAt: Date?
    @State private var refreshFailed = false
    @Environment(\.dockWidgetContentWidth) private var width
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if compact {
                DiskDockFace(snapshot: snapshot).frame(width: width, height: 54)
            } else {
                diskCard
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        if let sampledAt {
                            TimelineView(.periodic(from: .now, by: 60)) { context in
                                Text(WidgetTimingPresentation.readingStatus(fetchedAt: sampledAt, now: context.date, maximumAge: 120))
                            }
                        }
                        Text(refreshFailed ? "Refresh failed. The last successful reading is retained." : "Samples the volume containing your home folder every minute while open.")
                    }.font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Refresh") { Task { await refresh() } }
                }
            }
        }
        .task {
            await refresh()
            for await _ in RefreshScheduler.shared.ticks(every: 60) {
                guard !Task.isCancelled else { return }
                await refresh()
            }
        }
    }
    private var diskCard: some View {
        let used = snapshot?.usedFraction ?? 0
        let tint: Color = used > 0.9 ? .orange : .teal
        return WidgetIslandCard(title: snapshot?.name ?? "Startup disk", tint: tint) {
            IslandRingHero(fraction: used, color: tint, size: 200) {
                Text(snapshot?.availableText ?? "—").font(WidgetStyle.numeral(36)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                Text("available").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            if let snapshot {
                HStack {
                    WidgetIslandChip(text: "\(Int((snapshot.usedFraction * 100).rounded()))% used", color: tint, size: 12)
                    Spacer()
                    Text("\(snapshot.totalText) capacity").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("Disk reading unavailable. Try refreshing.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func refresh() async {
        let reading = await Task.detached(priority: .utility) { DiskSpaceSnapshot.read() }.value
        guard !Task.isCancelled else { return }
        if let reading { snapshot = reading; sampledAt = .now; refreshFailed = false }
        else { refreshFailed = true }
    }
}

struct CalculatorWidgetProvider: DockWidgetProvider {
    func compactView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(LocalWidgetDockFace(item: item))
    }
    func popoutView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView { AnyView(QuickCalculatorView()) }
}

struct QuickCalculatorView: View {
    @State private var expression = ""
    @State private var message: String?
    @State private var history: [String] = []
    @FocusState private var expressionFocused: Bool
    private var result: Double? { try? QuickCalculator.calculate(expression) }
    private var resultText: String { result.map { $0.formatted(.number.precision(.significantDigits(1...12))) } ?? "—" }
    private let keys = ["C", "(", ")", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ".", "%", "="]
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            display
            keypad
            if !history.isEmpty {
                WidgetIslandCard(title: "This session") {
                    ForEach(Array(history.enumerated()), id: \.offset) { _, value in Text(value).font(.system(size: 13, weight: .semibold, design: .rounded)).textSelection(.enabled) }
                }
            }
            Text("Type an expression and press Return to calculate. Percent divides a number by 100: 200 × 15% = 30. Expression and history clear when this popout closes.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { expressionFocused = true }
    }

    private var display: some View {
        WidgetIslandCard {
            TextField("e.g. (120 + 35) × 2", text: Binding(get: { expression }, set: { expression = String($0.prefix(256)); message = nil }))
                .onSubmit(calculate).focused($expressionFocused).accessibilityLabel("Calculation expression")
            HStack(alignment: .firstTextBaseline) {
                Text(resultText).font(WidgetStyle.numeral(52)).monospacedDigit().lineLimit(2).minimumScaleFactor(0.4)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Button { message = copyUtilityText(resultText) ? "Result copied. Paste with ⌘V." : utilityCopyFailureMessage } label: { Image(systemName: "doc.on.doc") }
                    .disabled(result == nil).accessibilityLabel("Copy result")
            }
            if let message { Text(message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }

    private var keypad: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(keys, id: \.self) { key in
                Button { enter(key) } label: { Text(key).font(.system(size: 20, weight: .bold, design: .rounded)) }
                    .buttonStyle(IslandButtonStyle(primary: key == "=", height: 50))
                    .accessibilityLabel(key == "C" ? "Clear expression" : key == "=" ? "Calculate" : key)
            }
        }
    }

    private func calculate() {
        do {
            _ = try QuickCalculator.calculate(expression)
            history.insert("\(expression) = \(resultText)", at: 0)
            history = Array(history.prefix(3)); message = nil
        } catch { message = error.localizedDescription }
    }
    private func enter(_ key: String) {
        if key == "C" { expression = ""; message = nil }
        else if key == "=" { calculate() }
        else { expression = String((expression + key).prefix(256)); message = nil }
    }
}

struct QuickChecklistWidgetProvider: DockWidgetProvider {
    func compactView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(LocalWidgetDockFace(item: item))
    }
    func popoutView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(QuickChecklistView(store: store, item: item, profileID: profileID))
    }
}

struct QuickChecklistView: View {
    @ObservedObject var store: ProfileStore
    var item: DockItem
    var profileID: UUID
    @State private var newEntry = ""
    @State private var undoPending: RemovedEntries<QuickChecklistEntry>?
    private var entries: [QuickChecklistEntry] { item.widgetConfiguration?.checklistEntries ?? [] }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            progressHero
            HStack(spacing: 8) {
                TextField("Add a task…", text: Binding(get: { newEntry }, set: { newEntry = String($0.prefix(400)) })).onSubmit(add)
                Button(action: add) { Image(systemName: "plus") }.buttonStyle(DockButtonStyle(primary: true))
                    .disabled(newEntry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || entries.count >= 100)
                    .accessibilityLabel("Add checklist task")
            }
            if entries.isEmpty {
                WidgetEmptyState(symbol: "checklist", title: "No tasks yet", detail: "Add a task above. Your checklist stays in this Dock.", minHeight: 120)
            } else {
                VStack(spacing: 6) {
                    ForEach(entries) { entry in entryRow(entry) }
                }
            }
            UndoNotice(pending: $undoPending) { removed in
                store.updateWidgetConfiguration(itemID: item.id, in: profileID) { removed.restore(into: &$0.checklistEntries, capacity: 100) }
            }
            Text(entries.count >= 100 ? "Checklist full · remove a task to add another." : "Saved locally with your profile. No account required.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private var progressHero: some View {
        let remaining = entries.filter { !$0.isComplete }.count
        let fraction = entries.isEmpty ? 0 : Double(entries.count - remaining) / Double(entries.count)
        return VStack(spacing: 8) {
            IslandRingHero(fraction: fraction, color: .green, size: 170, lineWidth: 14) {
                Text("\(remaining)").font(WidgetStyle.numeral(56)).monospacedDigit()
                Text("remaining").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            if entries.contains(where: \.isComplete) {
                Button("Clear Completed") { remove(entries.filter(\.isComplete).map(\.id), message: "Cleared completed tasks.") }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func entryRow(_ entry: QuickChecklistEntry) -> some View {
        HStack(spacing: 12) {
            Button { edit { list in if let index = list.firstIndex(where: { $0.id == entry.id }) { list[index].isComplete.toggle() } } } label: {
                Image(systemName: entry.isComplete ? "checkmark.circle.fill" : "circle").font(.system(size: 22, weight: .semibold)).foregroundStyle(entry.isComplete ? Color.green : .secondary)
            }.buttonStyle(.plain).accessibilityLabel("\(entry.isComplete ? "Reopen" : "Complete") \(entry.title)")
            TextField("Task", text: Binding(get: { entry.title }, set: { value in
                edit { list in if let index = list.firstIndex(where: { $0.id == entry.id }) { list[index].title = String(value.prefix(400)) } }
            })).textFieldStyle(.plain).font(.system(size: 15, weight: .semibold, design: .rounded))
                .strikethrough(entry.isComplete).foregroundStyle(entry.isComplete ? .secondary : .primary)
            Button { remove([entry.id], message: "Removed \(entry.title).") } label: { Image(systemName: "minus.circle") }
                .buttonStyle(WidgetRowButtonStyle()).accessibilityLabel("Remove \(entry.title)")
        }
        .widgetInset(padding: 10)
    }

    private func edit(_ change: (inout [QuickChecklistEntry]) -> Void) {
        store.updateWidgetConfiguration(itemID: item.id, in: profileID) { change(&$0.checklistEntries) }
    }
    private func remove(_ ids: [UUID], message: String) {
        let pending = RemovedEntries.capture(Set(ids), from: entries, message: message)
        let set = Set(ids)
        if case .accepted = store.updateWidgetConfiguration(itemID: item.id, in: profileID, update: { $0.checklistEntries.removeAll { set.contains($0.id) } }) { undoPending = pending }
    }
    private func add() {
        let title = newEntry.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, entries.count < 100 else { return }
        edit { $0.append(QuickChecklistEntry(title: title)) }; newEntry = ""
    }
}
