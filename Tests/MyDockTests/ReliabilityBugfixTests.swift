import Foundation
import Testing
@testable import MyDock

@MainActor
struct ReliabilityBugfixTests {
    private func temporary() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("MyDock.Bugfix.\(UUID().uuidString)", isDirectory: true)
    }

    @Test func threeDecimalCurrenciesUseThousandthMinorUnits() {
        #expect(FinancialCurrencyFormatter.majorUnits(from: 12_345, currency: "KWD") == Decimal(string: "12.345"))
        #expect(FinancialCurrencyFormatter.majorUnits(from: 12_345, currency: "usd") == Decimal(string: "123.45"))
        #expect(FinancialCurrencyFormatter.majorUnits(from: 12_345, currency: "JPY") == 12_345)
    }

    @Test func historyRecoversAfterATransientSaveFailure() throws {
        let directory = temporary(); defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // A file where the library folder should be makes the first save fail.
        let folder = directory.appendingPathComponent("library")
        try Data().write(to: folder)
        let file = folder.appendingPathComponent("history.json")
        let library = ProfileLibrary(fileURL: file)
        library.record(DockProfile(name: "First", kind: .custom), reason: "test")
        #expect(library.errorMessage != nil)

        try FileManager.default.removeItem(at: folder)
        library.record(DockProfile(name: "Second", kind: .custom), reason: "test")
        #expect(library.errorMessage == nil)
        #expect(ProfileLibrary(fileURL: file).entries.count == 2)
    }

    @Test func repeatedDuplicationKeepsProfileNamesDistinct() throws {
        let directory = temporary(); defer { try? FileManager.default.removeItem(at: directory) }
        let store = ProfileStore(fileURL: directory.appendingPathComponent("state.json"), allowsSystemChanges: false)
        let id = try store.createProfileAndPersist(kind: .custom, name: "Work")
        let first = try store.duplicateProfile(id)
        let second = try store.duplicateProfile(id)
        let names = [first, second].map { copyID in store.state.profiles.first { $0.id == copyID }?.name }
        #expect(names == ["Work Copy", "Work Copy 2"])
    }

    @Test func timerFinishesWhenTheSleepEndsBeforeTheWallClockDeadline() async throws {
        let directory = temporary(); defer { try? FileManager.default.removeItem(at: directory) }
        let store = ProfileStore(fileURL: directory.appendingPathComponent("state.json"), allowsSystemChanges: false)
        let profileID = try store.createProfileAndPersist(kind: .custom, name: "Timers")
        let focus = DockItem.widget("Focus Timer")
        store.add(focus, to: profileID)
        let started = Date.now
        store.updateWidgetConfiguration(itemID: focus.id, in: profileID) {
            $0.focusElapsedBeforeStart = Double($0.focusDurationSeconds) - 0.2
            $0.focusStartedAt = started
        }
        // A wall clock running at half speed leaves time remaining when the first sleep ends.
        let coordinator = WidgetLifecycleCoordinator(store: store, now: {
            started.addingTimeInterval(Date.now.timeIntervalSince(started) / 2)
        })
        coordinator.rescheduleTimers()
        for _ in 0..<300 {
            if store.state.profiles.first?.items.first?.widgetConfiguration?.focusStartedAt == nil { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(store.state.profiles.first?.items.first?.widgetConfiguration?.focusStartedAt == nil)
        withExtendedLifetime(coordinator) {}
    }

    @Test func nowPlayingReadsCommaDecimalsAndSpotifyMilliseconds() throws {
        let response = "Title\u{1f}Artist\u{1f}Album\u{1f}playing\u{1f}42,5\u{1f}215000\u{1f}"
        let spotify = try NowPlayingResponseParser.snapshot(from: response, source: .spotify)
        #expect(spotify?.position == 42.5)
        #expect(spotify?.duration == 215)
        let music = "Title\u{1f}Artist\u{1f}Album\u{1f}paused\u{1f}1,5\u{1f}2,15E+2\u{1f}"
        #expect(try NowPlayingResponseParser.snapshot(from: music, source: .appleMusic)?.duration == 215)
    }

    @Test func nowPlayingArtworkReloadsWhenTheURLArrivesLate() {
        let url = URL(string: "https://i.scdn.co/image/abc")!
        #expect(NowPlayingArtwork.needsReload(cachedTrack: "a", track: "a", cachedURL: nil, url: url))
        #expect(!NowPlayingArtwork.needsReload(cachedTrack: "a", track: "a", cachedURL: url, url: url))
        #expect(!NowPlayingArtwork.needsReload(cachedTrack: "a", track: "a", cachedURL: url, url: nil))
        #expect(NowPlayingArtwork.needsReload(cachedTrack: "a", track: "b", cachedURL: url, url: url))
    }

    @Test func recurringCalendarOccurrencesHaveDistinctIDs() {
        let first = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(CalendarEventOrdering.occurrenceID(eventIdentifier: "standup", startDate: first)
            != CalendarEventOrdering.occurrenceID(eventIdentifier: "standup", startDate: first.addingTimeInterval(86_400)))
    }

    @Test func cancelledNativeApplyStillRestoresTheDock() async throws {
        let original: [[String: Any]] = [["tile-type": "small-spacer-tile"]]
        let backend = BugfixDockBackend(tiles: original)
        let journal = BugfixDockJournal()
        let controller = NativeDockController(backend: backend, relauncher: CancellingDockRelauncher(), journal: journal)
        let task = Task { @MainActor in
            try await controller.apply(DockProfile(name: "Next", kind: .native, items: [.spacer(.regular)]))
        }
        do { try await task.value; Issue.record("The cancelled apply should fail") }
        catch { #expect(error is CancellationError) }
        #expect(NativeDockSerializer.plistArraysEqual(backend.tiles, original))
        #expect(try journal.pendingSnapshot() == nil)
        #expect(controller.health == .ready)
    }
}

@MainActor
private final class BugfixDockBackend: DockPreferencesBackend {
    var tiles: [[String: Any]]
    init(tiles: [[String: Any]]) { self.tiles = tiles }
    func readCurrentTiles() throws -> [[String: Any]] { tiles }
    func writeTiles(_ tiles: [[String: Any]]) throws { self.tiles = tiles }
}

@MainActor
private final class BugfixDockJournal: DockTransactionJournal {
    private var snapshot: [[String: Any]]?
    func begin(snapshot: [[String: Any]], profileID: UUID) throws { self.snapshot = snapshot }
    func pendingSnapshot() throws -> [[String: Any]]? { snapshot }
    func clear() throws { snapshot = nil }
}

/// Cancels the calling task on the first restart, like a caller that gives up mid-transaction.
@MainActor
private final class CancellingDockRelauncher: DockRelaunching {
    private var restarts = 0
    func restartDock() async throws {
        restarts += 1
        if restarts == 1 { withUnsafeCurrentTask { $0?.cancel() } }
        try Task.checkCancellation()
    }
}
