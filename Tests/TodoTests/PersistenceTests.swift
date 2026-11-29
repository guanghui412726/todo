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
}
