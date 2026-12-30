import AppKit
import SwiftUI

struct CommandLibrary: View {
    @ObservedObject var store: ProfileStore
    let profile: DockProfile
    var commandMode = false
    var allowsAdding = true
    let add: (DockItem) -> Void
    let switchProfile: (UUID) -> Void
    let newDock: () -> Void
    let settings: () -> Void
    let browse: (String) -> Void
    let close: () -> Void
    @State private var query = ""
    @State private var category = "All"
    @State private var apps: [DockItem] = []
    @State private var selected = 0
    @State private var recentlyAdded = Set<String>()

    init(store: ProfileStore, profile: DockProfile, commandMode: Bool = false, allowsAdding: Bool = true,
         initialQuery: String = "", initialCategory: String = "All",
         add: @escaping (DockItem) -> Void, switchProfile: @escaping (UUID) -> Void,
         newDock: @escaping () -> Void, settings: @escaping () -> Void,
         browse: @escaping (String) -> Void, close: @escaping () -> Void) {
        self.store = store; self.profile = profile; self.commandMode = commandMode; self.allowsAdding = allowsAdding
        self.add = add; self.switchProfile = switchProfile; self.newDock = newDock
        self.settings = settings; self.browse = browse; self.close = close
        _query = State(initialValue: initialQuery)
        _category = State(initialValue: initialCategory)
    }

    private struct Entry: Identifiable {
        let id: String
        let title: String
        let detail: String
        let symbol: String
        var item: DockItem?
        var enabled = true
        let action: () -> Void
    }
    private var entries: [Entry] {
        var result: [Entry] = []
        if commandMode && (category == "All" || category == "Docks") {
            result += store.state.profiles.map { p in
                Entry(id: p.id.uuidString, title: "Switch to " + p.name, detail: "Dock", symbol: "dock.rectangle", action: { switchProfile(p.id); close() })
            }
            result += [Entry(id: "new", title: "Create New Dock", detail: "⌘N", symbol: "plus", action: { close(); newDock() }),
                       Entry(id: "settings", title: "Open Settings", detail: "⌘,", symbol: "gearshape", action: { close(); settings() })]
        }
        if allowsAdding && (category == "All" || category == "Apps") {
            result += apps.map { item in
                Entry(id: WidgetDiscovery.applicationKey(item) ?? item.id.uuidString, title: item.displayName,
                      detail: applicationAlreadyAdded(item) ? "Application · Already added" : "Application · " + (item.url?.deletingLastPathComponent().path ?? ""),
                      symbol: "app", item: item, enabled: !applicationAlreadyAdded(item),
                      action: { guard !applicationAlreadyAdded(item) else { return }; if let key = WidgetDiscovery.applicationKey(item) { recentlyAdded.insert(key) }; add(item); close() })
            }
        }
        if allowsAdding && profile.kind == .custom && (category == "All" || category == "Widgets") {
            result += WidgetRegistry.all.map { widget in
                let item = DockItem.widget(widget.name)
                return Entry(id: widget.name, title: (profile.items.contains { $0.widgetKind == widget.name } ? "Add another " : "Add ") + widget.name, detail: widget.description, symbol: widget.symbol, item: item, action: { add(item); close() })
            }
        }
        if allowsAdding && (category == "All" || category == "System") {
            result += SpacerKind.allCases.map { kind in
                Entry(id: kind.rawValue, title: kind.title + " spacer", detail: "Separate groups of items", symbol: "rectangle.split.2x1", action: { add(.spacer(kind)); close() })
            }
            for name in profile.kind == .custom ? ["Choose Application…", "Folder…", "File…", "Link…"] : ["Choose Application…"] {
                result.append(Entry(id: name, title: name, detail: "Browse", symbol: "plus", action: { close(); browse(name) }))
            }
        }
        return result.filter { entry in
            if let kind = entry.item?.widgetKind, let definition = WidgetRegistry.definition(named: kind) {
                return WidgetDiscovery.matches(definition, query: query) || entry.title.localizedStandardContains(query)
            }
            return query.isEmpty || (entry.title + " " + entry.detail).localizedStandardContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            searchIsland
            results
            HStack {
                Text("↑ ↓ to navigate").font(DockDesign.caption)
                Spacer()
                Text("Return to choose · Esc to close").font(DockDesign.caption)
            }.foregroundStyle(.secondary).padding(.horizontal, 8)
        }
        .padding(16)
        .frame(width: 660, height: 580).background(DockDesign.page)
        .task { apps = await InstalledAppCatalog.load() }
        .onChange(of: query) { _ in selected = 0 }
        .onChange(of: category) { _ in selected = 0 }
        .onChange(of: entries.count) { count in selected = min(selected, max(0, count - 1)) }
        .onMoveCommand { direction in
            if direction == .down { selected = min(max(0, entries.count - 1), selected + 1) }
            if direction == .up { selected = max(0, selected - 1) }
        }
        .onExitCommand(perform: close)
    }

    private var categories: [String] {
        var result = ["All"]
        if commandMode { result.append("Docks") }
        if allowsAdding {
            result.append("Apps")
            if profile.kind == .custom { result.append("Widgets") }
            result.append("System")
        }
        return result
    }
    private var placeholder: String {
        if commandMode { return "Search MyDock…" }
        return profile.kind == .custom ? "Search apps, widgets, and actions…" : "Search apps and spacers…"
    }
    private var searchIsland: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(commandMode ? "Command Library" : "Add to Dock").font(.islandTitle)
                Spacer()
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(DockButtonStyle(icon: true)).help("Close").accessibilityLabel("Close library")
            }
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                LibrarySearchField(placeholder: placeholder,
                                   text: $query, move: { offset in selected = min(max(0, entries.count - 1), max(0, selected + offset)) },
                                   choose: performSelected, cancel: close).frame(height: 24)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(DockDesign.fill, in: Capsule())
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { name in
                    IslandChip(title: name, selected: category == name) { category = name }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .islandCard(radius: DockDesign.Radius.stage, padding: 16)
    }

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if entries.isEmpty {
                    Text(profile.kind == .custom ? "No matches. Try an app or widget name." : "No matches. Try an app name or spacer.").foregroundStyle(.secondary).padding(32)
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        entryButton(entry, highlighted: index == selected)
                    }
                }.padding(2)
            }.onChange(of: selected) { value in
                if entries.indices.contains(value) { proxy.scrollTo(entries[value].id) }
            }
        }.frame(maxHeight: .infinity)
    }

    private func entryButton(_ entry: Entry, highlighted: Bool) -> some View {
        Button(action: entry.action) {
            entryCard(entry, highlighted: highlighted)
        }.buttonStyle(.plain).disabled(!entry.enabled).id(entry.id)
            .contextMenu { layoutMenu(for: entry) }
    }

    private func entryCard(_ entry: Entry, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                entryIcon(entry)
                Spacer(minLength: 0)
                entryPreview(entry)
                if highlighted { Image(systemName: "return").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary) }
            }.frame(height: 40)
            Text(entry.title).font(.islandCardTitle).lineLimit(1)
            Text(entry.detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
        }
        .opacity(entry.enabled ? 1 : 0.5)
        .islandCard(padding: 12, selected: highlighted, hoverable: true)
    }

    @ViewBuilder private func entryIcon(_ entry: Entry) -> some View {
        if let item = entry.item, item.type == .application {
            Image(nsImage: AppLauncher.icon(for: item, size: 32)).resizable().scaledToFit().frame(width: 32, height: 32)
        } else {
            DockSymbolTile(symbol: entry.symbol, color: entry.item?.type == .widget ? WidgetPalette.accent(entry.item?.widgetKind ?? "") : .secondary, size: 32)
        }
    }

    @ViewBuilder private func entryPreview(_ entry: Entry) -> some View {
        if let item = entry.item, item.type == .widget {
            HStack(spacing: 6) {
                Text("Example").font(.caption2).foregroundStyle(.tertiary)
                    .accessibilityLabel("Example preview for \(entry.title)")
                WidgetCardPreview(kind: item.widgetKind ?? "", width: 144, displayScale: 0.7)
                    .frame(width: 108, height: 40).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private func layoutMenu(for entry: Entry) -> some View {
        if let item = entry.item, item.type == .widget {
            ForEach(WidgetPresentationCatalog.options(for: item.widgetKind ?? item.title)) { option in
                Button((profile.items.contains { $0.widgetKind == item.widgetKind } ? "Add another · " : "Add · ") + option.title) {
                    var configured = item
                    configured.widgetConfiguration?.widgetLayout = option.layout
                    add(configured); close()
                }
            }
        }
    }
    private func applicationAlreadyAdded(_ item: DockItem) -> Bool {
        WidgetDiscovery.containsApplication(item, in: profile.items)
            || WidgetDiscovery.applicationKey(item).map { recentlyAdded.contains($0) } == true
    }
    private func performSelected() { if entries.indices.contains(selected), entries[selected].enabled { entries[selected].action() } }
}

