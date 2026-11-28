import XCTest
@testable import Todo

final class TaskSortingTests: XCTestCase {
    func testActiveSortsOverdueThenDueThenUndated() {
        let now = Date(timeIntervalSince1970: 10_000)
        let overdue = TaskItem(title: "逾期", createdAt: now, dueAt: now.addingTimeInterval(-60))
        let soon = TaskItem(title: "较近", createdAt: now, dueAt: now.addingTimeInterval(60))
        let later = TaskItem(title: "较远", createdAt: now, dueAt: now.addingTimeInterval(120))
        let undated = TaskItem(title: "无日期", createdAt: now.addingTimeInterval(-300))

        let result = TaskStore.sortedActive([undated, later, overdue, soon], now: now)
        XCTAssertEqual(result.map(\.title), ["逾期", "较近", "较远", "无日期"])
    }

    func testActiveUsesCreationTimeWhenDueDatesMatch() {
        let now = Date(timeIntervalSince1970: 10_000)
        let earlier = now.addingTimeInterval(-60)
        let datedNewer = TaskItem(title: "较晚创建", createdAt: now, dueAt: now)
        let datedOlder = TaskItem(title: "较早创建", createdAt: earlier, dueAt: now)
        let undatedNewer = TaskItem(title: "较晚无日期", createdAt: now)
        let undatedOlder = TaskItem(title: "较早无日期", createdAt: earlier)

        let result = TaskStore.sortedActive([undatedNewer, datedNewer, undatedOlder, datedOlder], now: now)
        XCTAssertEqual(result.map(\.title), ["较早创建", "较晚创建", "较早无日期", "较晚无日期"])
    }

    func testCompletedSortsNewestCompletionFirst() {
        let older = TaskItem(title: "较早完成", isCompleted: true, completedAt: Date(timeIntervalSince1970: 1_000))
        let newer = TaskItem(title: "较晚完成", isCompleted: true, completedAt: Date(timeIntervalSince1970: 2_000))

        XCTAssertEqual(TaskStore.sortedCompleted([older, newer]).map(\.title), ["较晚完成", "较早完成"])
    }
}
