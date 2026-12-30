import CoreGraphics
import SwiftUI

extension SettingsView {
    private var behaviorTint: Color { MyDockSettingsPage.behavior.islandTint }

    var behaviorPage: some View {
        SettingsColumn {
            SettingsHero(page: .behavior)
            customDockBehaviorCard
            appsAndWindowsCard
            dockItemsCard
            interactionCard
            animationsCard
        }
    }

    private func toggle(_ title: String, _ keyPath: WritableKeyPath<AppSettings, Bool>) -> some View {
        Toggle(title, isOn: Binding(get: { store.state.settings[keyPath: keyPath] },
                                    set: { value in store.updateSettings { $0[keyPath: keyPath] = value } }))
    }

    private var customDockBehaviorCard: some View {
        SettingsCard("Custom Dock behavior", symbol: "rectangle.bottomthird.inset.filled", tint: behaviorTint) {
            toggle("Use as desktop widget (behind windows)", \.customDockDesktopMode)
            toggle("Automatically hide", \.automaticallyHideCustomDock)
                .disabled(store.state.settings.customDockDesktopMode)
            toggle("Show reveal handle while hidden", \.showRevealHandle)
                .disabled(!store.state.settings.automaticallyHideCustomDock || store.state.settings.customDockDesktopMode)
            SettingsNote("Turning off the handle keeps the screen edge active so the Dock can still be revealed.")
            toggle("Hide when Apple Dock appears", \.hideCustomDockWhenSystemDockAppears)
            SettingsNote("When an on-screen Apple Dock overlaps MyDock, hide MyDock until the Apple Dock retracts. This reads window position only and does not capture screen contents.")
            if store.state.settings.customDockDesktopMode {
                SettingsNote("Desktop-widget mode stays behind application windows and is not revealed over fullscreen apps. Auto-hide is paused while this mode is on.")
            }
        }
    }

    private var appsAndWindowsCard: some View {
        SettingsCard("Apps and windows", symbol: "macwindow.on.rectangle", tint: behaviorTint) {
            toggle("Show running apps", \.showRunningApps)
            toggle("Show minimized windows", \.showMinimizedWindows)
                .onChange(of: store.state.settings.showMinimizedWindows) { enabled in
                    if enabled { _ = WindowAccessibilityService.requestAccessPrompt() }
                }
            toggle("Cache window previews", \.showWindowPreviews)
                .disabled(!store.state.settings.showMinimizedWindows || !supportsScreenCaptureFreeze)
                .onChange(of: store.state.settings.showWindowPreviews) { enabled in
                    windowPreviewsChanged(enabled)
                }
            SettingsNote("Optional on macOS 14 and later. Unique window previews are stored locally for up to 24 hours, never uploaded, and deleted when this setting is disabled. Duplicate, expired, or unavailable previews use the app icon.")
            if let windowPreviewMessage {
                SettingsNote(windowPreviewMessage)
            }
        }
    }

    private func windowPreviewsChanged(_ enabled: Bool) {
        guard enabled else { windowPreviewMessage = nil; return }
        if !CGPreflightScreenCaptureAccess() {
            if AppRuntimeEnvironment.allowsNativeEffects { _ = CGRequestScreenCaptureAccess() }
            windowPreviewMessage = "Allow MyDock in System Settings → Privacy & Security → Screen Recording, then relaunch it."
        } else {
            windowPreviewMessage = "Visible windows will be captured while the Custom Dock is shown."
        }
    }

    private var dockItemsCard: some View {
        SettingsCard("Dock items", symbol: "square.grid.3x1.below.line.grid.1x2", tint: behaviorTint) {
            toggle("Show Trash", \.showTrash)
            toggle("Show app badges", \.showAppBadges)
                .disabled(!DockBadgeReader.isSupported)
                .onChange(of: store.state.settings.showAppBadges) { enabled in
                    if enabled && !WindowAccessibilityService.isTrusted() {
                        _ = WindowAccessibilityService.requestAccessPrompt()
                    }
                }
            SettingsNote(DockBadgeReader.isSupported
                         ? "Reads only badge labels exposed by the Apple Dock through Accessibility. Some apps or macOS versions may not expose a label. Notification contents are never read."
                         : "App badge labels require macOS 14 or later.")
            if DockBadgeReader.isSupported, store.state.settings.showAppBadges,
               !WindowAccessibilityService.isTrusted() {
                HStack {
                    SettingsNote("Allow MyDock under Privacy & Security → Accessibility to show badge labels.")
                    Spacer()
                    Button("Accessibility Settings…", action: openAccessibilitySettings)
                        .controlSize(.small)
                }
            }
        }
    }

    private var interactionCard: some View {
        SettingsCard("Interaction", symbol: "cursorarrow.click", tint: behaviorTint) {
            toggle("Click focused app to minimize", \.clickFocusedAppToMinimize)
                .onChange(of: store.state.settings.clickFocusedAppToMinimize) { enabled in
                    if enabled { _ = WindowAccessibilityService.requestAccessPrompt() }
                }
            HStack {
                SettingsNote(WindowAccessibilityService.isTrusted() ? "Accessibility access is enabled." : "Accessibility access is needed for window controls.")
                Spacer()
                Button("Accessibility Settings…", action: openAccessibilitySettings)
            }
            toggle("Magnification", \.magnificationEnabled)
        }
    }

    private var animationsCard: some View {
        SettingsCard("Dock animations", symbol: "wand.and.rays", tint: behaviorTint) {
            toggle("Animate Dock appearance", \.dockAnimationsEnabled)
            SettingsGroupTitle("Reveal effect")
            SettingsChoiceGrid(label: "Reveal effect", options: DockAnimationStyle.allCases,
                               selection: store.state.settings.dockAnimationStyle, title: { $0.title },
                               select: { value in store.updateSettings { $0.dockAnimationStyle = value } },
                               picture: { RevealPicture(style: $0) })
                .disabled(!store.state.settings.dockAnimationsEnabled)
            SettingsNote("Used when the Dock appears or hides. Reduce Motion in macOS turns these effects off.")
            animationSpeedControl
            Button("Preview animation", systemImage: "play.fill") {
                NotificationCenter.default.post(name: CustomDockWindowController.animationPreviewNotification, object: store)
            }
            .disabled(!store.state.settings.dockAnimationsEnabled || store.state.settings.setupMode == .nativeOnly || store.activeCustomProfile == nil)
        }
    }

    private var animationSpeedControl: some View {
        SettingsSliderRow(title: "Animation speed",
                          valueLabel: String(format: "%.2f×", store.state.settings.dockAnimationSpeed),
                          value: Binding(get: { store.state.settings.dockAnimationSpeed },
                                         set: { value in store.updateSettings { $0.dockAnimationSpeed = value } }),
                          range: DockAppearanceBounds.animationSpeed, step: 0.25)
            .disabled(!store.state.settings.dockAnimationsEnabled)
    }
}
