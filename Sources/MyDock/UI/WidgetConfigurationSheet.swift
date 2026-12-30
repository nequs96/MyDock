import SwiftUI

/// Fits short widget editors to their content and keeps longer ones within the
/// workspace, with native scrolling and an always reachable dismiss control.
struct WidgetConfigurationSheet: View {
    @ObservedObject var store: ProfileStore
    @ObservedObject private var runtimeCache: WidgetRuntimeCache
    var item: DockItem
    var profileID: UUID
    var maximumHeight: CGFloat = 640
    @Environment(\.dismiss) private var dismiss
    @State private var contentHeight: CGFloat = 360
    @State private var showsAppearance = false
    @State private var editorDemand = RefreshDemandHolder(kind: .editor)

    init(store: ProfileStore, item: DockItem, profileID: UUID, maximumHeight: CGFloat = 640) {
        self.store = store; self.item = item; self.profileID = profileID; self.maximumHeight = maximumHeight
        _runtimeCache = ObservedObject(wrappedValue: store.runtimeCache)
    }
    private var currentItem: DockItem {
        store.presentationItem(store.state.profiles.first { $0.id == profileID }?.items.first { $0.id == item.id } ?? item)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DockDesign.Space.medium) {
            header
            WidgetAppearanceControls(store: store, item: currentItem, profileID: profileID, part: .preview)
                .frame(maxWidth: .infinity)
                .islandCard(radius: DockDesign.Radius.stage, padding: 10)
            settingsIsland
        }
        .padding(DockDesign.Space.large)
        .frame(width: 512)
        .background(DockDesign.page)
        .buttonStyle(DockButtonStyle())
        .textFieldStyle(DockTextFieldStyle())
        .onExitCommand { dismiss() }
        // Live previews keep refreshing while the Dock is hidden; the token is released when the editor goes away.
        .onAppear { editorDemand.begin() }
        .onDisappear { editorDemand.end() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            WidgetEmblem(kind: currentItem.widgetKind ?? currentItem.title, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(currentItem.displayName).font(.islandTitle).lineLimit(2)
                Text((WidgetRegistry.all.first { $0.name == currentItem.widgetKind }?.category.rawValue ?? "Dock") + " widget").font(.caption).foregroundStyle(.secondary)
                accessNote
            }
            Spacer(minLength: 0)
            Button { dismiss() } label: { Image(systemName: "xmark") }
                .buttonStyle(DockButtonStyle(icon: true))
                .help("Close widget settings").accessibilityLabel("Close widget settings")
        }.padding(.horizontal, 4)
    }

    @ViewBuilder private var accessNote: some View {
        if let note = WidgetRegistry.definition(named: currentItem.widgetKind ?? currentItem.title)?.capabilities.accessNote {
            Label(note, systemImage: "hand.raised")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Access: " + note)
        }
    }

    private var settingsIsland: some View {
        DockScrollView {
            VStack(alignment: .leading, spacing: DockDesign.Space.large) {
                // Task and setup content first; appearance is optional and follows it.
                WidgetPopout(store: store, item: currentItem, profileID: profileID, showsCustomize: false, showsHeader: false)
                Divider()
                DisclosureGroup(isExpanded: $showsAppearance) {
                    WidgetAppearanceControls(store: store, item: currentItem, profileID: profileID, part: .options).padding(.top, 10)
                } label: {
                    Text("Appearance").font(DockDesign.sectionTitle).foregroundStyle(.secondary)
                }.accessibilityLabel("Appearance, layout and icon")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { geometry in
                Color.clear.preference(key: WidgetConfigurationHeightKey.self, value: geometry.size.height)
            })
        }
        .frame(height: min(contentHeight, max(200, maximumHeight - 220)))
        .onPreferenceChange(WidgetConfigurationHeightKey.self) { height in
            if height > 0 { contentHeight = height }
        }
        .background(WidgetDesign.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .islandCard(radius: DockDesign.Radius.stage, padding: 12)
    }
}

/// Holds one typed refresh-demand token for exactly as long as a visible consumer asks for it.
@MainActor
final class RefreshDemandHolder {
    private let kind: RefreshDemandKind
    private let scheduler: RefreshScheduler
    private var token: RefreshDemandToken?
    var isHolding: Bool { token != nil }

    init(kind: RefreshDemandKind, scheduler: RefreshScheduler = .shared) {
        self.kind = kind; self.scheduler = scheduler
    }

    func begin() { scheduler.setDemand(&token, kind: kind, active: true) }
    func end() { scheduler.setDemand(&token, kind: kind, active: false) }
}

private struct WidgetConfigurationHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
