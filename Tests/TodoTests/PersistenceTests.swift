import SwiftData
import SwiftUI
import XCTest
@testable import Todo

@MainActor
final class PersistenceTests: XCTestCase {
    private enum DiskFailure: Error { case unavailable }

    func testSavedTaskCanBeReadFromAnotherContext() throws {
        let writer = try TestModelContainer.makeContext()
        let due = Date(timeIntervalSinceReferenceDate: 123)
        try TaskStore(modelContext: writer).add(title: "  本地任务  ", dueAt: due)

        let rows = try ModelContext(writer.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(rows.map(\.title), ["本地任务"])
        XCTAssertEqual(rows.first?.dueAt, due)
    }

    func testExplicitSaveExposesLocalizedPersistenceFailure() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context, saveContext: { _ in throw DiskFailure.unavailable })

        XCTAssertThrowsError(try store.save()) { error in
            let failure = error as? TaskPersistenceError
            XCTAssertEqual(failure?.underlying as? DiskFailure, .unavailable)
            XCTAssertNotNil(failure?.errorDescription)
        }
    }

    func testFailedAddPreservesDraftAndRetrySavesEditedTitleAndDateOnce() throws {
        let context = try TestModelContainer.makeContext()
        var diskAvailable = false
        let store = TaskStore(modelContext: context, saveContext: {
            guard diskAvailable else { throw DiskFailure.unavailable }
            try $0.save()
        })
        let draft = TaskComposerDraft()
        let due = Date(timeIntervalSinceReferenceDate: 456)
        draft.title = "  草稿  "
        draft.dueAt = due
        let action = TaskPanelMutation.add(draft)

        XCTAssertThrowsError(try action.perform(in: store))
        XCTAssertEqual(draft.title, "  草稿  ")
        XCTAssertEqual(draft.dueAt, due)
        XCTAssertTrue(try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>()).isEmpty)

        diskAvailable = true
        draft.title = "编辑后的草稿"
        try action.perform(in: store)

        let rows = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(rows.map(\.title), ["编辑后的草稿"])
        XCTAssertEqual(rows.first?.dueAt, due)
        XCTAssertTrue(draft.title.isEmpty)
        XCTAssertNil(draft.dueAt)
    }

    func testFailedContainerOpensStorageErrorPanel() {
        let factory = ModelContainerFactory { throw DiskFailure.unavailable }
        let delegate = TodoAppDelegate(containerFactory: factory)

        let controller = delegate.makePanelController(shortcutStatus: .stopped)

        XCTAssertTrue(controller is NSHostingController<StorageUnavailableView>)
    }

    func testStoreCountsOnlyPersistedActiveTasksAtStartup() throws {
        let context = try TestModelContainer.makeContext()
        let writer = TaskStore(modelContext: context)
        try writer.add(title: "待办一", dueAt: nil)
        try writer.add(title: "待办二", dueAt: nil)
        let finished = try writer.add(title: "已完成", dueAt: nil)
        try writer.toggleCompletion(finished)

        let reader = TaskStore(modelContext: ModelContext(context.container))
        XCTAssertEqual(try reader.activeCount(), 2)
    }

    func testStartupCountReadErrorOpensStorageErrorPanel() throws {
        let context = try TestModelContainer.makeContext()
        let delegate = TodoAppDelegate(containerFactory: ModelContainerFactory { context.container },
                                       readActiveCount: { _ in throw DiskFailure.unavailable })

        let controller = delegate.makePanelController(shortcutStatus: .stopped)

        XCTAssertTrue(controller is NSHostingController<StorageUnavailableView>)
    }

    func testSuccessfulToggleLeavesFailedDeleteAvailableForRetry() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let first = try store.add(title: "第一项", dueAt: nil)
        let second = try store.add(title: "第二项", dueAt: nil)
        let failing = TaskStore(modelContext: context, saveContext: { _ in throw DiskFailure.unavailable })
        var saves = TaskPanelSaves()

        XCTAssertThrowsError(try saves.perform(.delete(first), in: failing))
        try saves.perform(.toggle(second), in: store)
        let retry = try XCTUnwrap(saves.pendingFailure)
        try saves.perform(retry, in: store)

        let rows = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(rows.map(\.title), ["第二项"])
        XCTAssertEqual(rows.first?.isCompleted, true)
        XCTAssertNil(saves.pendingFailure)
    }

    func testDismissingOneFailedDeletionKeepsTheOtherTaskAvailableForRetry() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let first = try store.add(title: "第一项", dueAt: nil)
        let second = try store.add(title: "第二项", dueAt: nil)
        let failing = TaskStore(modelContext: context, saveContext: { _ in throw DiskFailure.unavailable })
        var saves = TaskPanelSaves()

        XCTAssertThrowsError(try saves.perform(.delete(first), in: failing))
        XCTAssertThrowsError(try saves.perform(.delete(first), in: failing))
        XCTAssertThrowsError(try saves.perform(.delete(second), in: failing))
        saves.dismissPendingFailure()
        try saves.perform(XCTUnwrap(saves.pendingFailure), in: store)

        let rows = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(rows.map(\.title), ["第一项"])
        XCTAssertNil(saves.pendingFailure)
    }
}
