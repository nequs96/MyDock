import AppKit
import SwiftUI

struct AppLifecycleSettingsView: View {
    @ObservedObject private var login = LaunchAtLoginController.shared
    @StateObject private var updates = UpdateCheckService()
    @State private var updateSourceExpanded = false
    @AppStorage(MyDockInterfaceAppearance.preferenceKey, store: AppRuntimeEnvironment.defaults) private var interfaceAppearance = "system"
    @AppStorage("app.mydock.release-repository", store: AppRuntimeEnvironment.defaults) private var repositoryURL = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SettingsCard("Application", symbol: "app", tint: MyDockSettingsPage.general.islandTint) {
                SettingsGroupTitle("MyDock appearance")
                SettingsChoiceGrid(label: "MyDock appearance", options: MyDockInterfaceAppearance.allCases,
                                   selection: MyDockInterfaceAppearance(rawValue: interfaceAppearance) ?? .system,
                                   title: { $0.title },
                                   select: { interfaceAppearance = $0.rawValue },
                                   picture: { InterfacePicture(theme: CustomDockTheme(rawValue: $0.rawValue) ?? .system) })
                Toggle("Launch at login", isOn: Binding(get: { login.state.registrationRequested }, set: { login.setEnabled($0) })).disabled(!login.isAvailable)
                Text(login.state.message).font(DockDesign.caption).foregroundStyle(.secondary)
                if login.requiresApproval { Button("Approve in Login Items…") { login.openApprovalSettings() } }
                if login.state == .notFound || login.state == .unknown { Button("Open Login Items…") { login.openApprovalSettings() } }
                if let error = login.errorMessage { Text(error).font(DockDesign.caption).foregroundStyle(.orange) }
            }
            SettingsCard("Updates", symbol: "arrow.down.circle", tint: MyDockSettingsPage.general.islandTint) {
                SettingsControlRow(title: "Installed version") { Text(Product.marketingVersion).foregroundStyle(.secondary) }
                HStack {
                    if updates.checking { ProgressView().controlSize(.small) }
                    if let url = updates.releaseURL { Link("Review Release", destination: url) }
                    Spacer()
                    Button("Check for Updates") { Task { await updates.check(repositoryURL: repositoryURL) } }
                        .disabled(updates.checking || repositoryURL.isEmpty)
                }
                DisclosureGroup("Update source", isExpanded: $updateSourceExpanded) {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Publisher’s GitHub repository URL", text: $repositoryURL)
                            .textFieldStyle(DockTextFieldStyle()).disabled(updates.checking)
                        Text("Choose the publisher's release repository. Checks run when requested, and new versions open on the release page.")
                            .font(DockDesign.caption).foregroundStyle(.secondary)
                    }.padding(.top, 8)
                }
                if let message = updates.message { Text(message).font(DockDesign.caption).textSelection(.enabled) }
            }
        }.onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in login.refresh() }
        .onChange(of: repositoryURL) { _ in updates.clearResult() }
    }
}
