import SwiftData
@testable import Todo

enum TestModelContainer {
    @MainActor
    static func makeContext() throws -> ModelContext {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: TaskItem.self, configurations: configuration)
        return ModelContext(container)
    }
}
