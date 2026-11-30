import AppKit
import SwiftUI
import XCTest
@testable import Todo

final class TaskPanelFormattingTests: XCTestCase {
    func testElegantRowsHaveGenerousHeight() {
        XCTAssertEqual(TaskTheme.rowHeight, 56, "Task rows should breathe instead of looking like default compact controls")
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        return calendar
    }

    private func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func presentation(dueAt: Date?, completed: Bool = false) -> DeadlinePresentation? {
        let task = TaskItem(title: "整理清单", dueAt: dueAt, isCompleted: completed)
        return TaskPresentation.deadline(for: task, now: date(day: 28, hour: 23), calendar: calendar)
    }

    func testSameDayDeadlineShowsTodayAndTime() {
        let result = presentation(dueAt: date(day: 28, hour: 23, minute: 30))
        XCTAssertEqual(result?.text, "今天 23:30")
        XCTAssertEqual(result?.isOverdue, false)
    }

    func testTomorrowAcrossLocalMidnightShowsTomorrowAndTime() {
        let result = presentation(dueAt: date(day: 29, hour: 0, minute: 5))
        XCTAssertEqual(result?.text, "明天 00:05")
        XCTAssertEqual(result?.isOverdue, false)
    }

    func testLaterDeadlineShowsMonthDayAndTime() {
        let result = presentation(dueAt: date(day: 30, hour: 8, minute: 15))
        XCTAssertEqual(result?.text, "11月30日 08:15")
    }

    func testOnlyIncompleteTasksStrictlyPastTheirDeadlineAreOverdue() {
        let earlier = date(day: 28, hour: 22)
        XCTAssertEqual(presentation(dueAt: earlier)?.isOverdue, true)
        XCTAssertEqual(presentation(dueAt: earlier, completed: true)?.isOverdue, false)
        XCTAssertEqual(presentation(dueAt: date(day: 28, hour: 23))?.isOverdue, false)
    }

    func testUndatedTaskOmitsDeadline() {
        XCTAssertNil(presentation(dueAt: nil))
    }

    func testVisualStateFollowsCompletion() {
        let task = TaskItem(title: "整理清单")
        XCTAssertEqual(TaskPresentation.visualState(for: task), .active)
        task.isCompleted = true
        XCTAssertEqual(TaskPresentation.visualState(for: task), .completed)
    }

    @MainActor
    func testTwentyFourTasksScrollInsideCompactPanel() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        for index in 1...24 {
            try store.add(title: "任务 \(index)", dueAt: nil)
        }
        let root = TaskPanelView(store: store).modelContainer(context.container)
        let host = NSHostingView(rootView: root)
        let size = host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        XCTAssertEqual(size.width, 380, accuracy: 1)
        XCTAssertLessThanOrEqual(size.height, 600)
        let list = try XCTUnwrap(firstScrollView(in: host))
        let document = try XCTUnwrap(list.documentView)
        XCTAssertLessThan(list.bounds.height, size.height)
        XCTAssertGreaterThan(document.bounds.height, list.contentSize.height)
        let top = list.documentVisibleRect.minY
        document.scroll(NSPoint(x: 0, y: top + 100))
        XCTAssertNotEqual(list.documentVisibleRect.minY, top)
        XCTAssertEqual(host.frame.size, size)
    }

    @MainActor
    func testListShrinksWhenPanelHasLessRoom() throws {
        let context = try TestModelContainer.makeContext()
        let store = TaskStore(modelContext: context)
        for index in 1...24 {
            try store.add(title: "任务 \(index)", dueAt: nil)
        }
        let root = TaskPanelView(store: store).modelContainer(context.container)
        let host = NSHostingView(rootView: root.frame(height: 240))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let list = try XCTUnwrap(firstScrollView(in: host))
        let document = try XCTUnwrap(list.documentView)
        XCTAssertGreaterThan(list.bounds.height, 48)
        XCTAssertLessThan(list.bounds.height, 240)
        XCTAssertGreaterThan(document.bounds.height, list.contentSize.height)
    }

    @MainActor
    private func firstScrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        for child in view.subviews {
            if let scroll = firstScrollView(in: child) { return scroll }
        }
        return nil
    }
}
