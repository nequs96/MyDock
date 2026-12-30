import AppKit

@MainActor
enum AppLauncher {
    private static let icons: NSCache<NSString, NSImage> = { let cache = NSCache<NSString, NSImage>(); cache.countLimit = 256; return cache }()
    private static let linkIcons: NSCache<NSData, NSImage> = { let cache = NSCache<NSData, NSImage>(); cache.countLimit = 64; return cache }()

    /// Shared Launch Services icon for a path. Callers must not mutate the result.
    static func fileIcon(at url: URL, variant: String = "") -> NSImage {
        let key = "\(url.path)|\(variant)" as NSString
        if let cached = icons.object(forKey: key) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons.setObject(icon, forKey: key)
        return icon
    }

    private static func favicon(_ data: Data) -> NSImage? {
        if let cached = linkIcons.object(forKey: data as NSData) { return cached.copy() as? NSImage ?? cached }
        guard let image = NSImage(data: data) else { return nil }
        linkIcons.setObject(image, forKey: data as NSData)
        return image.copy() as? NSImage ?? image
    }

    static func resolvedURL(for item: DockItem) -> URL? {
        // Keep the selected installed copy/version. Bundle-ID resolution is a
        // relocation fallback, never a reason to substitute another live bundle.
        if item.type == .application, let saved = item.url,
           FileManager.default.fileExists(atPath: saved.path) { return saved }
        if AppRuntimeEnvironment.allowsNativeEffects, item.type == .application, let identifier = item.bundleIdentifier,
           let installed = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier),
           InstalledAppCatalog.validatedApplication(at: installed) != nil { return installed }
        return item.url
    }

    static func isMissingTarget(_ item: DockItem) -> Bool {
        guard [.application, .folder, .file].contains(item.type) else { return false }
        guard let url = resolvedURL(for: item), url.isFileURL else { return true }
        return !FileManager.default.fileExists(atPath: url.path)
    }

    static func open(_ item: DockItem) {
        guard AppRuntimeEnvironment.allowsNativeEffects else { return }
        guard let url = resolvedURL(for: item), !isMissingTarget(item) else {
            showFailure("The saved location for \(item.displayName) is unavailable. Use Locate… in its Dock menu to choose its current location.")
            return
        }
        if item.type == .application {
            NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, error in
                guard let error else { return }
                Task { @MainActor in showFailure("Could not open \(item.displayName): \(error.localizedDescription)") }
            }
        } else if !NSWorkspace.shared.open(url) {
            showFailure("macOS could not open \(item.displayName). Check the file, address, and its access permissions.")
        }
    }

    static func runningApplication(for item: DockItem) -> NSRunningApplication? {
        guard AppRuntimeEnvironment.allowsNativeEffects, item.type == .application, let url = resolvedURL(for: item) else { return nil }
        let matches = NSWorkspace.shared.runningApplications.filter {
            !$0.isTerminated && $0.bundleURL.map(InstalledApplicationIdentity.normalizedURL) == InstalledApplicationIdentity.normalizedURL(url)
        }
        // Multiple processes from one installed copy require an explicit choice.
        return matches.count == 1 ? matches[0] : nil
    }

    static func identity(for app: NSRunningApplication) -> NativeApplicationIdentity? {
        NativeApplicationIdentity.observing(app)
    }

    static func runningIdentity(for item: DockItem) -> NativeApplicationIdentity? {
        runningApplication(for: item).flatMap { identity(for: $0) }
    }

    static func quit(_ identity: NativeApplicationIdentity) {
        guard AppRuntimeEnvironment.allowsNativeEffects else { return }
        guard let app = NSRunningApplication(processIdentifier: identity.processID),
              let current = self.identity(for: app), identity.matches(current) else {
            showFailure("This application is no longer the selected running instance. Open its current menu and try again.")
            return
        }
        // terminate() requests normal Quit. It does not prove exit or reveal the
        // outcome of another app's unsaved-document prompt. Never force terminate.
        if !app.terminate() {
            showFailure("Could not request Quit for \(app.localizedName ?? identity.bundleIdentifier). Open the app and choose Quit from its menu.")
        }
    }

    static func chooseReplacement(for item: DockItem) -> DockItem? {
        guard AppRuntimeEnvironment.allowsNativeEffects else { return nil }
        let panel = NSOpenPanel()
        panel.title = "Locate \(item.displayName)"
        panel.prompt = "Use Location"
        panel.canChooseDirectories = item.type == .folder
        panel.canChooseFiles = item.type != .folder
        panel.allowsMultipleSelection = false
        if item.type == .application { panel.allowedContentTypes = [.applicationBundle] }
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        var repaired = item
        repaired.url = url
        if item.type == .application { repaired.bundleIdentifier = Bundle(url: url)?.bundleIdentifier }
        return repaired
    }

    private static func showFailure(_ message: String) {
        guard AppRuntimeEnvironment.allowsNativeEffects else { return }
        let alert = NSAlert()
        alert.messageText = "Could not open item"
        alert.informativeText = message
        alert.runModal()
    }

    static func icon(for item: DockItem, size: CGFloat = 48) -> NSImage {
        if item.type == .link {
            let image: NSImage
            if let symbol = item.linkIcon,
               let chosen = NSImage(systemSymbolName: symbol.rawValue, accessibilityDescription: item.title) { image = chosen }
            else if let data = item.linkFaviconData, let saved = favicon(data) { image = saved }
            else { image = NSImage(systemSymbolName: "globe", accessibilityDescription: item.title) ?? NSImage() }
            image.size = NSSize(width: size, height: size)
            return image
        }
        if let url = resolvedURL(for: item), url.isFileURL {
            let day = item.bundleIdentifier == "com.apple.iCal" ? String(Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0) : ""
            // Cache the source image, not every fractional size during a resize.
            let original = fileIcon(at: url, variant: day)
            let icon = original.copy() as? NSImage ?? original
            icon.size = NSSize(width: size, height: size)
            return icon
        }
        let symbol = item.type == .widget ? "square.grid.2x2" : "questionmark.app"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: item.title) ?? NSImage(size: NSSize(width: size, height: size))
        image.size = NSSize(width: size, height: size)
        return image
    }
}
