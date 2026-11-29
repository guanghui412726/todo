import Foundation
import OSLog
import SwiftData

enum TaskStoreError: Error, Equatable {
    case emptyTitle
    case titleTooLong
}

struct TaskPersistenceError: LocalizedError {
    let underlying: Error
    var errorDescription: String? { "无法保存任务，请重试。" }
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

    func activeCount() throws -> Int {
        let active = FetchDescriptor<TaskItem>(predicate: #Predicate { !$0.isCompleted })
        return try modelContext.fetchCount(active)
    }

    @discardableResult
    func add(title: String, dueAt: Date?) throws -> TaskItem {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TaskStoreError.emptyTitle }
        guard trimmed.count <= 80 else { throw TaskStoreError.titleTooLong }

        let item = TaskItem(title: trimmed, createdAt: now(), dueAt: dueAt)
        modelContext.insert(item)
        try saveMutation { modelContext.delete(item) }
        return item
    }

    func toggleCompletion(_ item: TaskItem) throws {
        let wasCompleted = item.isCompleted
        let previousCompletion = item.completedAt
        item.isCompleted.toggle()
        item.completedAt = item.isCompleted ? now() : nil
        try saveMutation {
            item.isCompleted = wasCompleted
            item.completedAt = previousCompletion
        }
    }

    func delete(_ item: TaskItem) throws {
        guard item.modelContext != nil, !item.isDeleted else { return try saveMutation() }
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
            try saveMutation {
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
            let restore: @MainActor @Sendable () -> Void = { [weak modelContext] in
                guard let modelContext else { return }
                modelContext.insert(item)
                modelContext.processPendingChanges()
            }
            undo.beginUndoGrouping()
            undo.registerUndo(withTarget: modelContext) { _ in
                // Undo invokes the handler synchronously on the main context's actor.
                MainActor.assumeIsolated(restore)
            }
            undo.endUndoGrouping()
        }
    }

    func save() throws(TaskPersistenceError) {
        do {
            try saveContext(modelContext)
        } catch {
            Logger(subsystem: "Todo", category: "Storage").error("Task save failed: \(error.localizedDescription, privacy: .private)")
            throw TaskPersistenceError(underlying: error)
        }
    }

    private func saveMutation(onFailure restore: () -> Void = {}) throws {
        do {
            try save()
        } catch {
            restore()
            // CRUD callers receive the original failure after their mutation has been restored.
            throw error.underlying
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
