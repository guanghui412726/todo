import SwiftData
import XCTest
@testable import Todo

final class TaskStoreTests: XCTestCase {
    private enum SaveFailure: Error { case injected }

    @MainActor
    private func failingStore(_ context: ModelContext) -> TaskStore {
        TaskStore(modelContext: context, saveContext: { _ in throw SaveFailure.injected })
    }

    @MainActor
    func testFailedAddThenRetryInsertsOnlyOneTaskAndPreservesPendingInsert() throws {
        let context = try TestModelContainer.makeContext()
        context.insert(TaskItem(title: "pending"))

        XCTAssertThrowsError(try failingStore(context).add(title: "retry", dueAt: nil))
        XCTAssertEqual(try context.fetch(FetchDescriptor<TaskItem>()).map(\.title), ["pending"])

        try TaskStore(modelContext: context).add(title: "retry", dueAt: nil)
        let saved = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(saved.map(\.title).sorted(), ["pending", "retry"])
    }

    @MainActor
    func testFailedToggleRestoresCompletionTimestampAndPreservesPendingEdit() throws {
        let context = try TestModelContainer.makeContext()
        let completedAt = Date(timeIntervalSince1970: 4_000)
        let task = TaskItem(title: "original", isCompleted: true, completedAt: completedAt)
        context.insert(task)
        try context.save()
        task.title = "edited"

        XCTAssertThrowsError(try failingStore(context).toggleCompletion(task))
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.completedAt, completedAt)
        XCTAssertEqual(task.title, "edited")

        try TaskStore(modelContext: context).toggleCompletion(task)
        let saved = try XCTUnwrap(ModelContext(context.container).fetch(FetchDescriptor<TaskItem>()).first)
        XCTAssertFalse(saved.isCompleted)
        XCTAssertNil(saved.completedAt)
        XCTAssertEqual(saved.title, "edited")
    }

    @MainActor
    func testFailedDeleteKeepsTaskAndPreservesPendingEditsWhenSavingAgain() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let task = try store.add(title: "original", dueAt: nil)
        let undo = UndoManager()
        context.undoManager = undo
        task.title = "edited"
        context.insert(TaskItem(title: "pending"))

        XCTAssertThrowsError(try failingStore(context).delete(task))
        XCTAssertFalse(task.isDeleted)
        XCTAssertTrue(context.undoManager === undo)

        try store.save()
        let saved = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(saved.map(\.title).sorted(), ["edited", "pending"])
        try store.delete(task)
        let remaining = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(remaining.map(\.title), ["pending"])
    }

    @MainActor
    func testRedoAfterFailedDeleteReappliesEarlierTitleEdit() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let task = try store.add(title: "original", dueAt: nil)
        let id = task.id
        let undo = UndoManager()
        context.undoManager = undo
        task.title = "edited"
        try store.save()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        undo.undo()
        XCTAssertEqual(task.title, "original")
        XCTAssertTrue(undo.canRedo)

        XCTAssertThrowsError(try failingStore(context).delete(task)) {
            XCTAssertEqual($0 as? SaveFailure, .injected)
        }
        XCTAssertFalse(task.isDeleted)
        undo.redo()
        let restored = try XCTUnwrap(context.fetch(FetchDescriptor<TaskItem>()).first)
        XCTAssertEqual(restored.id, id)
        XCTAssertEqual(restored.title, "edited")
    }

    @MainActor
    func testFailedDeletePreservesAnAlreadyPendingDeletion() throws {
        let context = try TestModelContainer.makeContext()
        let task = try TaskStore(modelContext: context).add(title: "to delete", dueAt: nil)
        context.delete(task)

        XCTAssertThrowsError(try failingStore(context).delete(task))
        XCTAssertTrue(task.isDeleted)

        try context.save()
        XCTAssertTrue(try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>()).isEmpty)
    }

    @MainActor
    func testUndoSuccessfulDeleteRestoresTaskAndKeepsEarlierEditUndoable() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let task = try store.add(title: "original", dueAt: nil)
        let id = task.id
        let undo = UndoManager()
        context.undoManager = undo
        task.title = "edited"
        try store.save()
        // Let the edit's event group close before simulating the next user action.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.01))
        XCTAssertEqual(undo.groupingLevel, 0)

        try store.delete(task)
        undo.undo()
        let restored = try XCTUnwrap(context.fetch(FetchDescriptor<TaskItem>()).first)
        XCTAssertEqual(restored.id, id)
        XCTAssertEqual(restored.title, "edited")

        undo.undo()
        XCTAssertEqual(restored.title, "original")
    }

    @MainActor
    func testAddTrimsTitleAndRejectsBlank() throws {
        let context = try TestModelContainer.makeContext()
        let now = Date(timeIntervalSince1970: 1_000)
        let store = TaskStore(modelContext: context, now: { now })

        let task = try store.add(title: "  写周报  ", dueAt: nil)
        XCTAssertEqual(task.title, "写周报")
        XCTAssertEqual(task.createdAt, now)
        XCTAssertThrowsError(try store.add(title: "   ", dueAt: nil)) {
            XCTAssertEqual($0 as? TaskStoreError, .emptyTitle)
        }
    }

    @MainActor
    func testAddEnforcesEightyCharacterLimitAfterTrimming() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let title = String(repeating: "👩‍💻", count: 80)

        XCTAssertEqual(try store.add(title: " \(title) ", dueAt: nil).title, title)
        XCTAssertThrowsError(try store.add(title: title + "字", dueAt: nil)) {
            XCTAssertEqual($0 as? TaskStoreError, .titleTooLong)
        }
    }

    @MainActor
    func testCompletingSetsCompletedAtAndUndoClearsIt() throws {
        let context = try TestModelContainer.makeContext()
        let createdAt = Date(timeIntervalSince1970: 2_000)
        let completedAt = createdAt.addingTimeInterval(60)
        var now = createdAt
        let store = TaskStore(modelContext: context, now: { now })
        let task = try store.add(title: "完成测试", dueAt: nil)
        XCTAssertEqual(task.createdAt, createdAt)

        now = completedAt
        try store.toggleCompletion(task)
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.completedAt, completedAt)

        try store.toggleCompletion(task)
        XCTAssertFalse(task.isCompleted)
        XCTAssertNil(task.completedAt)
    }

    @MainActor
    func testMutationsPersistAcrossContexts() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let deadline = Date(timeIntervalSince1970: 3_000)
        let task = try store.add(title: "持久化测试", dueAt: deadline)
        let descriptor = FetchDescriptor<TaskItem>()

        let inserted = try XCTUnwrap(ModelContext(context.container).fetch(descriptor).first)
        XCTAssertEqual(inserted.id, task.id)
        XCTAssertEqual(inserted.dueAt, deadline)

        try store.toggleCompletion(task)
        let completed = try XCTUnwrap(ModelContext(context.container).fetch(descriptor).first)
        XCTAssertTrue(completed.isCompleted)

        try store.delete(task)
        XCTAssertTrue(try ModelContext(context.container).fetch(descriptor).isEmpty)
    }

    @MainActor
    func testSavePersistsPendingChanges() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        let task = TaskItem(title: "待保存")
        context.insert(task)

        try store.save()

        let savedTasks = try ModelContext(context.container).fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(savedTasks.map(\.id), [task.id])
    }
}
