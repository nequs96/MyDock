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
}
