import AppKit
import SwiftUI

struct NowPlayingWidgetProvider: DockWidgetProvider {
    func compactView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(NowPlayingCompactWidgetView(item: item))
    }

    func popoutView(store: ProfileStore, item: DockItem, profileID: UUID) -> AnyView {
        AnyView(NowPlayingPopoutWidgetView(store: store, item: item, profileID: profileID))
    }
}

private struct NowPlayingCompactWidgetView: View {
    @Environment(\.dockWidgetContentWidth) private var contentWidth
    @Environment(\.widgetLayout) private var dockLayout
    var item: DockItem
    @ObservedObject private var monitor = NowPlayingMonitor.shared
    @State private var subscriptionIDs: [NowPlayingSource: UUID] = [:]

    private var configuration: WidgetConfiguration { item.widgetConfiguration ?? WidgetConfiguration() }
    private var enabledSources: Set<NowPlayingSource> { Set(configuration.nowPlayingEnabledSources) }
    private var activeSource: NowPlayingSource? {
        NowPlayingSourcePolicy.activeSource(preferred: configuration.nowPlayingSource,
                                            enabledSources: enabledSources,
                                            snapshots: monitor.snapshots)
    }
    private var snapshot: NowPlayingSnapshot? { activeSource.flatMap { monitor.snapshots[$0] } }
    private var isMini: Bool { dockLayout == .compact }

    var body: some View {
        MediaDockFace(title: snapshot?.title ?? (enabledSources.isEmpty ? "No players" : "Nothing playing"), artist: snapshot?.artist,
                      artwork: activeSource.flatMap { monitor.artwork[$0] }, isPlaying: snapshot?.isPlaying ?? false)
        .frame(width: contentWidth, height: 54)
        .help(snapshot.map { "\($0.title) · \($0.artist) · \(activeSource?.title ?? "Now Playing")" }
            ?? (enabledSources.isEmpty ? "No players enabled · Open Now Playing to configure" : "Open Now Playing to connect to an enabled player"))
        .accessibilityLabel(snapshot.map { "Now Playing: \($0.title), by \($0.artist)" }
            ?? (enabledSources.isEmpty ? "Now Playing. No players enabled." : "Now Playing. No track information."))
        .onAppear(perform: synchronizeSubscriptions)
        .onDisappear {
            subscriptionIDs.values.forEach(monitor.unsubscribe)
            subscriptionIDs.removeAll()
        }
        .onChange(of: configuration.nowPlayingEnabledSources) { _ in synchronizeSubscriptions() }
    }

    private func synchronizeSubscriptions() {
        for source in Array(subscriptionIDs.keys) where !enabledSources.contains(source) {
            if let id = subscriptionIDs.removeValue(forKey: source) { monitor.unsubscribe(id) }
        }
        for source in enabledSources where subscriptionIDs[source] == nil {
            let id = UUID()
            subscriptionIDs[source] = id
            monitor.subscribe(id, to: source, kind: .compact)
        }
    }
}

private struct NowPlayingPopoutWidgetView: View {
    @ObservedObject var store: ProfileStore
    var item: DockItem
    var profileID: UUID
    @ObservedObject private var monitor = NowPlayingMonitor.shared
    @State private var sourceSelection = NowPlayingSource.appleMusic.rawValue
    @State private var layoutSelection = NowPlayingLayout.full.rawValue
    @State private var skipSeconds = 15
    @State private var hideWhenClosed = false
    @State private var showsTrackControls = true
    @State private var showsSeekControls = true
    @State private var subscriptionIDs: [NowPlayingSource: UUID] = [:]

    private var configuration: WidgetConfiguration { item.widgetConfiguration ?? WidgetConfiguration() }
    private var preferredSource: NowPlayingSource { NowPlayingSource(rawValue: sourceSelection) ?? .appleMusic }
    private var enabledSources: Set<NowPlayingSource> { Set(configuration.nowPlayingEnabledSources) }
    private var activeSource: NowPlayingSource? {
        NowPlayingSourcePolicy.activeSource(preferred: preferredSource,
                                            enabledSources: enabledSources,
                                            snapshots: monitor.snapshots)
    }
    private var source: NowPlayingSource { activeSource ?? preferredSource }
    private var layout: NowPlayingLayout { NowPlayingLayout(rawValue: layoutSelection) ?? .full }
    private var snapshot: NowPlayingSnapshot? { activeSource.flatMap { monitor.snapshots[$0] } }
    private var errorMessage: String? { activeSource.flatMap { monitor.errors[$0] } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("Preferred when paused", selection: $sourceSelection) {
                    ForEach(NowPlayingSource.allCases.filter(enabledSources.contains)) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }
                .frame(maxWidth: 190)
                .disabled(enabledSources.count < 2)
                Spacer()
                Picker("Popover controls", selection: $layoutSelection) {
                    ForEach(NowPlayingLayout.allCases) { option in Text(option.title).tag(option.rawValue) }
                }
                .labelsHidden().frame(maxWidth: 90)
            }

            HStack(spacing: 12) {
                ForEach(NowPlayingSource.allCases) { option in
                    Toggle(isOn: enabledSourceBinding(for: option)) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(monitor.runningSources.contains(option) ? Color.green : Color.secondary.opacity(0.55))
                                .frame(width: 6, height: 6)
                            Text("\(option.title) · \(monitor.runningSources.contains(option) ? "Open" : "Closed")")
                        }
                    }
                        .toggleStyle(.checkbox)
                        .font(.caption)
                        .help("\(option.title) is \(monitor.runningSources.contains(option) ? "open" : "closed")")
                }
            }

            if enabledSources.isEmpty {
                VStack(spacing: 8) {
                    WidgetEmptyState(symbol: "music.note", title: "No players enabled", detail: "Enable Apple Music or Spotify to show and control playback.", minHeight: 100)
                }
            } else if let snapshot {
                Text("Playback source: " + source.title).font(.caption).foregroundStyle(.secondary)
                trackDetails(snapshot)
                playbackControls(snapshot)
            } else {
                VStack(spacing: 8) {
                    WidgetEmptyState(symbol: "music.note", title: errorMessage == nil ? "Nothing is playing" : "Player access needs attention", minHeight: 70)
                    Button("Open \(source.title)", action: openPlayer)
                        .buttonStyle(DockButtonStyle())
                }
                .frame(maxWidth: .infinity, minHeight: 110)
            }

            if let errorMessage { WidgetNotice(message: errorMessage) }

            DisclosureGroup("Player options") {
                VStack(alignment: .leading, spacing: 8) {
                    if showsSeekControls {
                        HStack {
                            Text("Seek interval").font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Stepper("\(skipSeconds) sec", value: $skipSeconds, in: 5...60, step: 5)
                                .font(.caption).frame(maxWidth: 150)
                        }
                    }
                    Toggle("Show previous/next controls", isOn: $showsTrackControls).font(.caption)
                    Toggle("Show seek controls", isOn: $showsSeekControls).font(.caption)
                    Toggle("Hide tile when all enabled players are closed", isOn: $hideWhenClosed)
                        .font(.caption)
                    if hideWhenClosed {
                        Text("The tile reappears when any enabled player opens. If all players are closed, use Manage Docks to change this setting.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 8)
            }
            .font(.caption)
        }
        .padding(.bottom, 4)
        .frame(width: 350)
        .onAppear {
            sourceSelection = configuration.nowPlayingSource.rawValue
            layoutSelection = configuration.nowPlayingLayout.rawValue
            skipSeconds = configuration.nowPlayingSkipSeconds
            hideWhenClosed = configuration.nowPlayingHidesWhenClosed
            showsTrackControls = configuration.nowPlayingShowsTrackControls
            showsSeekControls = configuration.nowPlayingShowsSeekControls
            synchronizeSubscriptions()
        }
        .onDisappear {
            subscriptionIDs.values.forEach(monitor.unsubscribe)
            subscriptionIDs.removeAll()
        }
        .onChange(of: sourceSelection) { rawValue in
            guard let value = NowPlayingSource(rawValue: rawValue) else { return }
            updateConfiguration { $0.nowPlayingSource = value }
        }
        .onChange(of: layoutSelection) { rawValue in
            guard let value = NowPlayingLayout(rawValue: rawValue) else { return }
            updateConfiguration { $0.nowPlayingLayout = value }
        }
        .onChange(of: skipSeconds) { value in
            updateConfiguration { $0.nowPlayingSkipSeconds = min(max(value, 5), 60) }
        }
        .onChange(of: hideWhenClosed) { value in
            updateConfiguration { $0.nowPlayingHidesWhenClosed = value }
        }
        .onChange(of: showsTrackControls) { value in
            updateConfiguration { $0.nowPlayingShowsTrackControls = value }
        }
        .onChange(of: showsSeekControls) { value in
            updateConfiguration { $0.nowPlayingShowsSeekControls = value }
        }
        .onChange(of: item.widgetConfiguration?.nowPlayingEnabledSources) { _ in synchronizeSubscriptions() }
        .onChange(of: item.widgetConfiguration?.nowPlayingSource) { value in sourceSelection = (value ?? .appleMusic).rawValue }
        .onChange(of: item.widgetConfiguration?.nowPlayingLayout) { value in layoutSelection = (value ?? .full).rawValue }
        .onChange(of: item.widgetConfiguration?.nowPlayingSkipSeconds) { value in skipSeconds = value ?? 15 }
        .onChange(of: item.widgetConfiguration?.nowPlayingHidesWhenClosed) { value in hideWhenClosed = value ?? false }
        .onChange(of: item.widgetConfiguration?.nowPlayingShowsTrackControls) { value in showsTrackControls = value ?? true }
        .onChange(of: item.widgetConfiguration?.nowPlayingShowsSeekControls) { value in showsSeekControls = value ?? true }
    }

    private func synchronizeSubscriptions() {
        for source in Array(subscriptionIDs.keys) where !enabledSources.contains(source) {
            if let id = subscriptionIDs.removeValue(forKey: source) { monitor.unsubscribe(id) }
        }
        for source in enabledSources where subscriptionIDs[source] == nil {
            let id = UUID()
            subscriptionIDs[source] = id
            monitor.subscribe(id, to: source, kind: .popout)
        }
        if !enabledSources.contains(preferredSource), let fallback = NowPlayingSource.allCases.first(where: enabledSources.contains) {
            sourceSelection = fallback.rawValue
        }
    }

    private func enabledSourceBinding(for source: NowPlayingSource) -> Binding<Bool> {
        Binding(get: { enabledSources.contains(source) }, set: { isEnabled in
            var updated = enabledSources
            if isEnabled { updated.insert(source) }
            else { updated.remove(source) }
            let orderedSources = NowPlayingSource.allCases.filter(updated.contains)
            updateConfiguration { configuration in
                configuration.nowPlayingEnabledSources = orderedSources
                if !updated.contains(configuration.nowPlayingSource), let fallback = orderedSources.first {
                    configuration.nowPlayingSource = fallback
                }
            }
        })
    }

    private func trackDetails(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(spacing: 10) {
            artworkStage
            VStack(spacing: 2) {
                Text(snapshot.title).font(.system(size: 20, weight: .bold, design: .rounded)).multilineTextAlignment(.center).lineLimit(2)
                Text(snapshot.artist).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    .help(snapshot.artist).accessibilityLabel("Artist: \(snapshot.artist)")
                if layout == .full, !snapshot.album.isEmpty {
                    Text(snapshot.album).font(.caption).foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .help(snapshot.album).accessibilityLabel("Album: \(snapshot.album)")
                }
            }
            if layout == .full { progressBlock(snapshot) }
        }
        .frame(maxWidth: .infinity)
    }

    private var artworkStage: some View {
        Group {
            if let artwork = monitor.artwork[source] {
                Image(nsImage: artwork).resizable().scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.pink.opacity(0.16))
                    .overlay(Image(systemName: "music.note").font(.system(size: 64, weight: .bold)).foregroundStyle(.pink))
            }
        }
        .frame(width: 176, height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func progressBlock(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(spacing: 4) {
            UsageBar(fraction: min(snapshot.position, max(snapshot.duration, 1)) / max(snapshot.duration, 1), color: .pink, height: 10)
            HStack {
                Text(timeString(snapshot.position))
                Spacer()
                Text(timeString(snapshot.duration))
            }
            .font(.caption.monospacedDigit().weight(.semibold)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4)
    }

    private func playbackControls(_ snapshot: NowPlayingSnapshot) -> some View {
        HStack(spacing: 14) {
            if showsSeekControls {
                Button { perform(.seekBackward(TimeInterval(skipSeconds))) } label: {
                    Label("Back \(skipSeconds) seconds", systemImage: "gobackward")
                }
                .help("Seek backward \(skipSeconds) seconds")
                .buttonStyle(DockButtonStyle(icon: true))
            }
            if showsTrackControls {
                Button { perform(.previousTrack) } label: { Image(systemName: "backward.end.fill") }
                    .help("Previous track").accessibilityLabel("Previous track")
                    .buttonStyle(DockButtonStyle(icon: true))
            }
            Button { perform(.togglePlayback) } label: {
                Image(systemName: snapshot.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 24, weight: .bold)).frame(width: 56, height: 44)
            }
            .buttonStyle(DockButtonStyle(primary: true)).help(snapshot.isPlaying ? "Pause" : "Play")
            .accessibilityLabel(snapshot.isPlaying ? "Pause" : "Play")
            if showsTrackControls {
                Button { perform(.nextTrack) } label: { Image(systemName: "forward.end.fill") }
                    .help("Next track").accessibilityLabel("Next track")
                    .buttonStyle(DockButtonStyle(icon: true))
            }
            if showsSeekControls {
                Button { perform(.seekForward(TimeInterval(skipSeconds))) } label: {
                    Label("Forward \(skipSeconds) seconds", systemImage: "goforward")
                }
                .help("Seek forward \(skipSeconds) seconds")
                .buttonStyle(DockButtonStyle(icon: true))
            }
        }
        .labelStyle(.iconOnly)
        .frame(maxWidth: .infinity)
    }

    private func perform(_ command: NowPlayingCommand) {
        monitor.perform(command, source: source)
    }

    private func openPlayer() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: source.bundleIdentifier) else { return }
        NSWorkspace.shared.open(url)
    }

    private func updateConfiguration(_ update: (inout WidgetConfiguration) -> Void) {
        store.updateWidgetConfiguration(itemID: item.id, in: profileID, update: update)
    }

    private func timeString(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(time.rounded()))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
