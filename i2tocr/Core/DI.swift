import SwiftData

@MainActor
final class DIContainer {
    let modelContainer: ModelContainer
    let homeViewModel: HomeViewModel

    init(inMemory: Bool = false) throws {
        let schema = Schema([OCRItemModel.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        modelContainer = container
        homeViewModel = HomeViewModel(
            service: OCRService(),
            repository: OCRRepository(modelContainer: container)
        )
    }
}
