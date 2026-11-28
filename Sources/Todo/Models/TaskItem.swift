import Foundation
import SwiftData

@Model
final class TaskItem {
    @Attribute(.unique) private(set) var id: UUID
    var title: String
    var createdAt: Date
    var dueAt: Date?
    var isCompleted: Bool
    var completedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = Date(),
        dueAt: Date? = nil,
        isCompleted: Bool = false,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.dueAt = dueAt
        self.isCompleted = isCompleted
        self.completedAt = isCompleted ? (completedAt ?? createdAt) : nil
    }
}
