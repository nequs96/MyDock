import SwiftUI

struct DockAppearanceInspector: View {
    @ObservedObject var store: ProfileStore
    let profile: DockProfile
    let close: () -> Void
    private var settings: AppSettings { store.effectiveSettings(for: profile) }
    private func edit(_ change: (inout ProfileAppearance) -> Void) {
        var appearance = profile.appearance ?? ProfileAppearance(settings: settings)
        change(&appearance)
        store.setAppearance(appearance, for: profile.id, immediately: false, recordHistory: false)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                Text("Dock appearance").font(.islandTitle).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(DockButtonStyle(icon: true)).help("Close inspector").accessibilityLabel("Close inspector")
            }
            if profile.kind == .custom {
                sizeControl
                spacingControl
                pickers
                scopeNote
            } else {
                Text("This layout is applied to Apple’s Dock. Widgets and appearance belong to custom Docks.")
                    .font(DockDesign.caption).foregroundStyle(.secondary)
            }
        }
        .font(DockDesign.body)
        .frame(maxWidth: .infinity, alignment: .leading)
        .islandCard(radius: DockDesign.Radius.stage, padding: 18)
    }

    private var sizeControl: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Size").font(DockDesign.sectionTitle)
                Spacer()
                Text("\(Int((settings.customDockSize * 100).rounded()))%").monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: Binding(get: { settings.customDockSize }, set: { value in edit { $0.size = value } }), in: 0.65...1.5, onEditingChanged: { if !$0 { store.flush() } })
                .accessibilityLabel("Dock size")
                .accessibilityValue("\(Int((settings.customDockSize * 100).rounded())) percent")
        }
    }

    private var spacingControl: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Spacing").font(DockDesign.sectionTitle)
                Spacer()
                Text("\(Int(settings.customDockItemSpacing.rounded())) pt")
                    .monospacedDigit().foregroundStyle(.secondary).accessibilityHidden(true)
            }
            Slider(value: Binding(get: { settings.customDockItemSpacing }, set: { value in edit { $0.spacing = value } }), in: DockAppearanceBounds.itemSpacing, onEditingChanged: { if !$0 { store.flush() } })
                .accessibilityLabel("Item spacing")
                .accessibilityValue("\(Int(settings.customDockItemSpacing.rounded())) points")
        }
    }

    private var pickers: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Position on this Mac", selection: Binding(get: { settings.customDockPosition }, set: { value in store.updateSettings { $0.customDockPosition = value } })) {
                ForEach(DockPosition.allCases) { Text($0.title).tag($0) }
            }
            Picker("Material", selection: Binding(get: { settings.customDockMaterial }, set: { value in edit { $0.material = value }; store.flush() })) {
                ForEach(CustomDockMaterial.allCases) { Text($0.title).tag($0) }
            }
            Picker("Theme", selection: Binding(get: { settings.customDockTheme }, set: { value in edit { $0.theme = value }; store.flush() })) {
                ForEach(CustomDockTheme.allCases) { Text($0.title).tag($0) }
            }
        }
    }

    private var scopeNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(profile.appearance == nil ? "Follows the global appearance in Settings" : "This Dock has its own appearance; global changes won't affect it")
                .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if profile.appearance != nil {
                Button("Reset to Global") { store.setAppearance(nil, for: profile.id) }
                    .help("Remove this Dock's own appearance and follow the global appearance in Settings again")
            }
        }
    }
}

struct DockItemInspector: View {
    let item: DockItem
    let update: (DockItem) -> Void
    let replace: () -> Void
    let close: () -> Void
    @State private var draft: DockItem
    init(item: DockItem, update: @escaping (DockItem) -> Void, replace: @escaping () -> Void, close: @escaping () -> Void) {
        self.item = item; self.update = update; self.replace = replace; self.close = close
        _draft = State(initialValue: item)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            IslandSheetHeader(title: item.displayName, subtitle: DockItemAccessibility.kindName(item.type))
            VStack(alignment: .leading, spacing: 14) { fields }
                .frame(maxWidth: .infinity, alignment: .leading)
                .islandCard(padding: 18)
            HStack {
                if [.application, .file, .folder].contains(item.type) {
                    Button(AppLauncher.isMissingTarget(item) ? "Locate Missing Item…" : "Replace…", action: replace)
                }
                Spacer()
                Button("Done", action: close).keyboardShortcut(.defaultAction)
                    .buttonStyle(DockButtonStyle(primary: true))
            }
        }.padding(24).frame(width: 440).background(DockDesign.page)
            .onChange(of: draft) { update($0) }
    }

    @ViewBuilder private var fields: some View {
        if item.type == .folder {
            folderFields
        } else if item.type == .spacer {
            Picker("Width", selection: Binding(get: { draft.spacerKind ?? .small }, set: { draft.spacerKind = $0 })) {
                ForEach(SpacerKind.allCases) { Text($0.title).tag($0) }
            }
        } else {
            if let path = item.url?.path { Text(path).font(DockDesign.caption).foregroundStyle(.secondary).textSelection(.enabled) }
            Text("Select this item in the Dock to move it. Activate the Dock to open it.")
                .foregroundStyle(.secondary).font(DockDesign.body)
        }
    }

    @ViewBuilder private var folderFields: some View {
        TextField("Folder name", text: Binding(get: { draft.folderCustomName ?? "" }, set: { draft.folderCustomName = $0 }))
        Toggle("Show name in Dock", isOn: Binding(get: { draft.showFolderLabel ?? false }, set: { draft.showFolderLabel = $0 }))
        Picker("Icon color", selection: Binding(get: { draft.folderIconColor?.rawValue ?? "" }, set: { draft.folderIconColor = DockProfileColor(rawValue: $0) })) {
            Text("Original icon").tag("")
            ForEach(DockProfileColor.allCases) { Text($0.title).tag($0.rawValue) }
        }
        TextField("Icon letter", text: Binding(get: { draft.folderIconLetter ?? "" }, set: { draft.folderIconLetter = String($0.prefix(1)) }))
        TextField("Icon number", text: Binding(get: { draft.folderIconNumber ?? "" }, set: { draft.folderIconNumber = String($0.prefix(3)) }))
    }
}
