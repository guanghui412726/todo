import SwiftData
import XCTest
@testable import Todo

final class TaskStoreTests: XCTestCase {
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
        let now = Date(timeIntervalSince1970: 2_000)
        let store = TaskStore(modelContext: context, now: { now })
        let task = try store.add(title: "完成测试", dueAt: nil)

        try store.toggleCompletion(task)
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.completedAt, now)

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
