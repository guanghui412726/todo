import Foundation
import SwiftData

enum TaskStoreError: Error, Equatable {
    case emptyTitle
    case titleTooLong
}

@MainActor
final class TaskStore {
    private let modelContext: ModelContext
    private let saveContext: (ModelContext) throws -> Void
    private let now: () -> Date

    init(
        modelContext: ModelContext,
        saveContext: @escaping (ModelContext) throws -> Void = { try $0.save() },
        now: @escaping () -> Date = Date.init
    ) {
        self.modelContext = modelContext
        self.saveContext = saveContext
        self.now = now
    }

    @discardableResult
    func add(title: String, dueAt: Date?) throws -> TaskItem {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TaskStoreError.emptyTitle }
        guard trimmed.count <= 80 else { throw TaskStoreError.titleTooLong }

        let item = TaskItem(title: trimmed, createdAt: now(), dueAt: dueAt)
        modelContext.insert(item)
        try save { modelContext.delete(item) }
        return item
    }

    func toggleCompletion(_ item: TaskItem) throws {
        let wasCompleted = item.isCompleted
        let previousCompletion = item.completedAt
        item.isCompleted.toggle()
        item.completedAt = item.isCompleted ? now() : nil
        try save {
            item.isCompleted = wasCompleted
            item.completedAt = previousCompletion
        }
    }

    func delete(_ item: TaskItem) throws {
        guard item.modelContext != nil, !item.isDeleted else { return try save() }
        modelContext.processPendingChanges()
        let pendingFields = item.hasChanges ? (
            title: item.title,
            createdAt: item.createdAt,
            dueAt: item.dueAt,
            isCompleted: item.isCompleted,
            completedAt: item.completedAt
        ) : nil

        let undo = modelContext.undoManager
        undo?.disableUndoRegistration()
        do {
            defer { undo?.enableUndoRegistration() }
            modelContext.delete(item)
            modelContext.processPendingChanges()
            try save {
                modelContext.insert(item)
                // Finish cancelling the deletion before SwiftData starts tracking edits again.
                modelContext.processPendingChanges()
                if let pendingFields {
                    item.title = pendingFields.title
                    item.createdAt = pendingFields.createdAt
                    item.dueAt = pendingFields.dueAt
                    item.isCompleted = pendingFields.isCompleted
                    item.completedAt = pendingFields.completedAt
                    modelContext.processPendingChanges()
                }
            }
        }

        // Register the deletion after the save, when it may safely replace an earlier redo.
        if let undo, undo.isUndoRegistrationEnabled {
            undo.beginUndoGrouping()
            undo.registerUndo(withTarget: modelContext) { context in
                context.insert(item)
                context.processPendingChanges()
            }
            undo.endUndoGrouping()
        }
    }

    func save() throws {
        try saveContext(modelContext)
    }

    private func save(onFailure restore: () -> Void) throws {
        do {
            try save()
        } catch {
            restore()
            throw error
        }
    }

    nonisolated static func sortedActive(_ items: [TaskItem], now _: Date = Date()) -> [TaskItem] {
        // Ascending due dates already put every overdue item before every upcoming one.
        items.sorted { lhs, rhs in
            switch (lhs.dueAt, rhs.dueAt) {
            case let (left?, right?) where left != right:
                return left < right
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            default:
                return lhs.createdAt < rhs.createdAt
            }
        }
    }

    nonisolated static func sortedCompleted(_ items: [TaskItem]) -> [TaskItem] {
        items.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }
}
