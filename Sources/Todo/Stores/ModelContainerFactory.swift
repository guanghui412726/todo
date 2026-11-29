import SwiftData

@MainActor
struct ModelContainerFactory {
    let make: () throws -> ModelContainer

    init(_ make: @escaping () throws -> ModelContainer = { try ModelContainer(for: TaskItem.self) }) {
        self.make = make
    }
}
