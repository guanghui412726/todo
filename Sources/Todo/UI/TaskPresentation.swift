import Foundation

struct DeadlinePresentation {
    let text: String
    let isOverdue: Bool
}

enum TaskVisualState {
    case active
    case completed
}

enum TaskPresentation {
    static func deadline(for task: TaskItem, now: Date, calendar: Calendar) -> DeadlinePresentation? {
        guard let due = task.dueAt else { return nil }

        let day: String
        if calendar.isDate(due, inSameDayAs: now) {
            day = "今天"
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                  calendar.isDate(due, inSameDayAs: tomorrow) {
            day = "明天"
        } else {
            let monthDay = "\(calendar.component(.month, from: due))月\(calendar.component(.day, from: due))日"
            day = calendar.isDate(due, equalTo: now, toGranularity: .year)
                ? monthDay : "\(calendar.component(.year, from: due))年" + monthDay
        }

        let time = String(format: "%02d:%02d", calendar.component(.hour, from: due), calendar.component(.minute, from: due))
        return DeadlinePresentation(text: "\(day) \(time)", isOverdue: !task.isCompleted && due < now)
    }

    static func visualState(for task: TaskItem) -> TaskVisualState {
        task.isCompleted ? .completed : .active
    }
}
