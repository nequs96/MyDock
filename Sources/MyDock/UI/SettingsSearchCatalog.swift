import SwiftUI

struct SettingsSearchEntry: Identifiable {
    var title: String
    var section: String
    var page: MyDockSettingsPage
    var keywords: String
    var id: String { page.rawValue + title }
}

enum SettingsSearchCatalog {
    static func pages(matching query: String) -> [MyDockSettingsPage] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return MyDockSettingsPage.allCases }
        let matchingEntries = matches(query)
        return MyDockSettingsPage.allCases.filter { page in
            page.title.localizedStandardContains(query) || page.searchTerms.localizedStandardContains(query)
                || matchingEntries.contains { $0.page == page }
        }
    }
    static let entries: [SettingsSearchEntry] = [
        .init(title: "Mode", section: "Dock setup", page: .dock, keywords: "native custom main apple"),
        .init(title: "Display and edge", section: "Screen & position", page: .dock, keywords: "monitor screen bottom left right position"),
        .init(title: "Profiles", section: "Profiles", page: .dock, keywords: "apply switch custom native macos"),
        .init(title: "Automatic saving and desktop freeze", section: "Native Dock switching", page: .dock, keywords: "apple native save restart"),
        .init(title: "Appearance scope", section: "Appearance scope", page: .appearance, keywords: "profile inherit global override undo"),
        .init(title: "Complete Dock styles", section: "Dock styles", page: .appearance, keywords: "look preset islands bar midnight rail paper light glass outline pebbles one click"),
        .init(title: "Color theme and material", section: "Theme & material", page: .appearance, keywords: "light dark system glass frost frosted solid clear transparency clarity liquid opacity"),
        .init(title: "Dock animations", section: "Dock animations", page: .behavior, keywords: "animate animation reveal fade slide grow motion"),
        .init(title: "Widget cards and names", section: "Widgets & clock", page: .appearance, keywords: "widget layout icon appearance width compact standard wide trend"),
        .init(title: "Clock style", section: "Widgets & clock", page: .appearance, keywords: "analog digital stacked classic time face"),
        .init(title: "Widget accent color", section: "Widgets & clock", page: .appearance, keywords: "ring gauge symbol colour"),
        .init(title: "Tile size and spacing", section: "Shape & islands", page: .appearance, keywords: "density resize scale gap"),
        .init(title: "Corner roundness", section: "Shape & islands", page: .appearance, keywords: "radius island"),
        .init(title: "Islands and island gap", section: "Shape & islands", page: .appearance, keywords: "separate capsule bar spacing"),
        .init(title: "Dock padding", section: "Shape & islands", page: .appearance, keywords: "inset margin thickness"),
        .init(title: "Shape presets", section: "Shape & islands", page: .appearance, keywords: "classic pill outlined floating flat look style"),
        .init(title: "Tint color and background opacity", section: "Surface", page: .appearance, keywords: "custom colour background transparency profile corner"),
        .init(title: "Border and shadow", section: "Surface", page: .appearance, keywords: "outline stroke edge drop shadow"),
        .init(title: "Running indicators and item names", section: "Items", page: .appearance, keywords: "dot bar open app labels visibility color"),
        .init(title: "Icon shape and size", section: "Items", page: .appearance, keywords: "plate tile circle inset"),
        .init(title: "Hover effect", section: "Hover & magnification", page: .appearance, keywords: "lift glow highlight pointer"),
        .init(title: "Magnification amount", section: "Hover & magnification", page: .appearance, keywords: "hover zoom strength size"),
        .init(title: "Animation speed", section: "Dock animations", page: .behavior, keywords: "duration faster slower motion"),
        .init(title: "Automatically hide and reveal handle", section: "Custom Dock behavior", page: .behavior, keywords: "autohide dwell edge"),
        .init(title: "Desktop widget mode", section: "Custom Dock behavior", page: .behavior, keywords: "behind windows fullscreen"),
        .init(title: "Hide when Apple Dock appears", section: "Custom Dock behavior", page: .behavior, keywords: "overlap native"),
        .init(title: "Running apps and minimized windows", section: "Apps and windows", page: .behavior, keywords: "applications restore"),
        .init(title: "Window previews", section: "Apps and windows", page: .behavior, keywords: "screen recording cache capture"),
        .init(title: "Magnification", section: "Interaction", page: .behavior, keywords: "hover zoom animation motion"),
        .init(title: "Trash and app badges", section: "Dock items", page: .behavior, keywords: "notifications count"),
        .init(title: "Keyboard shortcuts", section: "Global profile shortcuts", page: .shortcuts, keywords: "hotkey global switch"),
        .init(title: "Backup and restore", section: "Saved Docks", page: .general, keywords: "export import json saved docks"),
        .init(title: "Recovery and history", section: "Recovery & history", page: .general, keywords: "undo snapshot previous revision"),
        .init(title: "MyDock appearance", section: "Application", page: .general, keywords: "interface light dark system theme"),
        .init(title: "Launch at login", section: "Application", page: .general, keywords: "startup"),
        .init(title: "Check for updates", section: "Updates", page: .general, keywords: "version release source repository"),
        .init(title: "Connections", section: "Connections", page: .integrations, keywords: "stripe paddle shopify account key token disconnect replace"),
        .init(title: "Market API key", section: "Market data", page: .integrations, keywords: "stock watchlist alpha vantage"),
        .init(title: "GitHub Copilot credentials", section: "GitHub Copilot usage", page: .integrations, keywords: "ai credits token plan limits"),
        .init(title: "Permissions", section: "Permission status", page: .permissions, keywords: "accessibility automation calendar reminders location notifications screen recording"),
    ]
    static func matches(_ query: String) -> [SettingsSearchEntry] {
        let terms = query.lowercased().split(whereSeparator: \.isWhitespace)
        return entries.filter { entry in terms.allSatisfy { (entry.title + " " + entry.section + " " + entry.keywords).lowercased().contains($0) } }
    }
}

struct SettingsSearchResults: View {
    var query: String
    var select: (SettingsSearchEntry) -> Void
    var body: some View {
        SettingsColumn {
            VStack(alignment: .leading, spacing: 4) {
                Text("Search results").font(.system(size: 32, weight: .heavy, design: .rounded)).accessibilityAddTraits(.isHeader)
                Text("Settings matching “\(query)”").font(DockDesign.body).foregroundStyle(.secondary)
            }
            results
        }
    }

    @ViewBuilder private var results: some View {
        let matches = SettingsSearchCatalog.matches(query)
        if matches.isEmpty { Text("No matching settings. Try a feature or control name.").foregroundStyle(.secondary) }
        ForEach(matches) { entry in
            Button { select(entry) } label: { row(entry) }
                .buttonStyle(.plain)
        }
    }

    private func row(_ entry: SettingsSearchEntry) -> some View {
        HStack(spacing: 12) {
            SettingsDisc(symbol: entry.page.symbol, color: entry.page.islandTint, size: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title).font(.system(size: 13, weight: .bold, design: .rounded))
                Text(entry.page.title + " → " + entry.section).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
        .padding(14)
        .modifier(AppSurface(radius: 20))
        .contentShape(Rectangle())
    }
}
