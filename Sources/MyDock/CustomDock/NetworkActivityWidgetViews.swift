import SwiftUI

struct NetworkActivityWidgetProvider: DockWidgetProvider {
    func compactView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(NetworkActivityCompactWidgetView())
    }

    func popoutView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(NetworkActivityPopoutWidgetView())
    }
}

@MainActor
final class NetworkActivityMonitor: ObservableObject {
    static let shared = NetworkActivityMonitor()

    @Published private(set) var interfaces: [NetworkInterfaceRate] = []
    @Published private(set) var updatedAt: Date?
    @Published private(set) var downloadHistory: [Double] = []
    @Published private(set) var uploadHistory: [Double] = []
    @Published private(set) var hasCompletedRateSample = false

    private var subscribers = Set<UUID>()
    private var visiblePopouts = Set<UUID>()
    private var schedulerDemand: RefreshDemandToken?
    private var previousReading: NetworkCountersReading?
    private var samplingTask: Task<Void, Never>?
    private var dockIsVisible = false

    var aggregateDownloadRate: Double? { completeAggregate(\.receivedBytesPerSecond) }
    var aggregateUploadRate: Double? { completeAggregate(\.sentBytesPerSecond) }

    func subscribe(_ identifier: UUID, popout: Bool = false) {
        subscribers.insert(identifier)
        if popout { visiblePopouts.insert(identifier) }
        updateSamplingState()
    }

    func unsubscribe(_ identifier: UUID) {
        subscribers.remove(identifier)
        visiblePopouts.remove(identifier)
        updateSamplingState()
    }

    func setDockVisible(_ visible: Bool) {
        dockIsVisible = visible
        updateSamplingState()
    }

    func refreshNow() { Task { await sample() } }

    private func updateSamplingState() {
        RefreshScheduler.shared.setDemand(&schedulerDemand, kind: .popout, active: !visiblePopouts.isEmpty)
        let shouldSample = SystemActivitySamplingPolicy.shouldSample(dockIsVisible: dockIsVisible || !visiblePopouts.isEmpty,
                                                                      subscriberCount: subscribers.count)
        guard shouldSample != (samplingTask != nil) else { return }
        if !shouldSample {
            samplingTask?.cancel()
            samplingTask = nil
            previousReading = nil
            interfaces = []
            downloadHistory = []
            uploadHistory = []
            hasCompletedRateSample = false
            return
        }
        samplingTask = Task { [weak self] in
            await self?.sample()
            for await _ in RefreshScheduler.shared.ticks(every: 4) {
                guard !Task.isCancelled else { return }
                await self?.sample()
            }
        }
    }

    private func sample() async {
        let reading = await Task.detached(priority: .utility) { NetworkInterfaceReader.read() }.value
        guard let reading else { return }
        if let previousReading {
            interfaces = NetworkRateCalculator.rates(previous: previousReading, current: reading)
            hasCompletedRateSample = true
            let download = interfaces.compactMap(\.receivedBytesPerSecond).reduce(0, +)
            let upload = interfaces.compactMap(\.sentBytesPerSecond).reduce(0, +)
            downloadHistory = Array((downloadHistory + [download]).suffix(30))
            uploadHistory = Array((uploadHistory + [upload]).suffix(30))
        } else {
            hasCompletedRateSample = false
            interfaces = reading.interfaces.map {
                NetworkInterfaceRate(name: $0.name,
                                     receivedBytesPerSecond: nil,
                                     sentBytesPerSecond: nil,
                                     addresses: $0.addresses)
            }
        }
        previousReading = reading
        updatedAt = .now
    }

    private func completeAggregate(_ keyPath: KeyPath<NetworkInterfaceRate, Double?>) -> Double? {
        guard !interfaces.isEmpty else { return nil }
        let values = interfaces.compactMap { $0[keyPath: keyPath] }
        guard values.count == interfaces.count else { return nil }
        return values.reduce(0, +)
    }
}

private struct NetworkActivityCompactWidgetView: View {
    @Environment(\.dockWidgetContentWidth) private var contentWidth
    @StateObject private var monitor = NetworkActivityMonitor.shared
    @State private var subscriptionID = UUID()

    var body: some View {
        NetworkDockFace(download: monitor.aggregateDownloadRate, upload: monitor.aggregateUploadRate, history: monitor.downloadHistory)
            .frame(width: contentWidth, height: 54)
            .onAppear { monitor.subscribe(subscriptionID) }
            .onDisappear { monitor.unsubscribe(subscriptionID) }
            .accessibilityElement(children: .ignore).accessibilityLabel("Network Activity")
            .accessibilityValue("Download \(rateText(monitor.aggregateDownloadRate)), upload \(rateText(monitor.aggregateUploadRate))")
    }
}


private struct NetworkActivityPopoutWidgetView: View {
    @StateObject private var monitor = NetworkActivityMonitor.shared
    @State private var subscriptionID = UUID()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            rateCard(title: "Download", value: aggregate(\.receivedBytesPerSecond), history: monitor.downloadHistory, color: .blue, symbol: "arrow.down")
            rateCard(title: "Upload", value: aggregate(\.sentBytesPerSecond), history: monitor.uploadHistory, color: .green, symbol: "arrow.up")
            HStack {
                if let updatedAt = monitor.updatedAt {
                    Text("Sampled \(updatedAt.formatted(date: .omitted, time: .shortened)) · 4-second interval while visible")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Refresh") { monitor.refreshNow() }
            }
            IslandLabel("Interfaces")
            if monitor.interfaces.isEmpty {
                WidgetEmptyState(symbol: "network.slash", title: "No active network interfaces", minHeight: 70)
            } else {
                DockScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(monitor.interfaces) { interface in
                            interfaceRow(interface)
                        }
                    }
                }
                .frame(maxHeight: 250)
            }
        }
        .frame(width: 420).frame(minHeight: 230, alignment: .topLeading)
        .onAppear { monitor.subscribe(subscriptionID, popout: true) }
        .onDisappear { monitor.unsubscribe(subscriptionID) }
    }

    private func rateCard(title: String, value: String, history: [Double], color: Color, symbol: String) -> some View {
        WidgetIslandCard(tint: color) {
            HStack(spacing: 12) {
                IslandGlyph(symbol: symbol, color: color, size: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Text(value).font(WidgetStyle.numeral(34)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                    Text(title).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            IslandColumns(values: history, color: color, count: 30).frame(height: 36)
        }
        .accessibilityElement(children: .combine)
    }

    private func interfaceRow(_ interface: NetworkInterfaceRate) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Label(interface.name, systemImage: "cable.connector")
                    .font(.callout.weight(.medium))
                Spacer()
                Text("↓ \(rateText(interface.receivedBytesPerSecond))   ↑ \(rateText(interface.sentBytesPerSecond))")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            if !interface.addresses.isEmpty {
                Text(interface.addresses.joined(separator: " · "))
                    .font(.caption2.monospaced()).foregroundStyle(.tertiary).lineLimit(1).truncationMode(.middle)
            }
        }
        .widgetInset(padding: 10)
    }

    private func aggregate(_ keyPath: KeyPath<NetworkInterfaceRate, Double?>) -> String {
        guard !monitor.interfaces.isEmpty else { return "No interfaces" }
        let values = monitor.interfaces.compactMap { $0[keyPath: keyPath] }
        guard values.count == monitor.interfaces.count else { return monitor.hasCompletedRateSample ? "Unavailable" : "Warming up" }
        return rateText(values.reduce(0, +))
    }
}

private func rateText(_ bytesPerSecond: Double?) -> String {
    guard let bytesPerSecond, bytesPerSecond.isFinite, bytesPerSecond >= 0 else { return "—" }
    let bytes = Int64(min(bytesPerSecond, Double(Int64.max)))
    return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) + "/s"
}
