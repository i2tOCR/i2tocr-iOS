import SwiftData
import XCTest
@testable import i2tocr

final class OCRRepositoryTests: XCTestCase {
    private func makeStore() throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: OCRItemModel.self, configurations: config)
    }

    private func scan(at time: TimeInterval, text: String) -> OCRItem {
        OCRItem(id: UUID(), createdAt: Date(timeIntervalSince1970: time),
                extractedText: text, ocrType: .server, imageData: Data([1, 2, 3]))
    }

    func testFetchFromNewContextPreservesAllFieldsAndSortsNewestFirst() async throws {
        let store = try makeStore()
        let writer = OCRRepository(modelContainer: store)
        let newer = scan(at: 200, text: "سلام دنیا")
        let older = scan(at: 100, text: "Invoice")
        try await writer.save(item: newer)
        try await writer.save(item: older)

        let reader = OCRRepository(modelContainer: store)
        let items = try await FetchAllItemsUseCase(repository: reader).execute()
        XCTAssertEqual(items.map(\.id), [newer.id, older.id])
        let first = try XCTUnwrap(items.first)
        XCTAssertEqual(first.extractedText, newer.extractedText)
        XCTAssertEqual(first.createdAt, newer.createdAt)
        XCTAssertEqual(first.ocrType, .server)
        XCTAssertEqual(first.imageData, newer.imageData)
    }

    func testDeleteIsIdempotentAndPreservesOtherScans() async throws {
        let store = try makeStore()
        let repository = OCRRepository(modelContainer: store)
        let removed = scan(at: 100, text: "same text")
        let kept = scan(at: 200, text: "same text")
        try await repository.save(item: removed)
        try await repository.save(item: kept)
        let delete = DeleteItemUseCase(repository: repository)
        try await delete.execute(id: removed.id)
        try await delete.execute(id: removed.id)

        let saved = try await OCRRepository(modelContainer: store).fetchAll()
        XCTAssertEqual(saved.map(\.id), [kept.id])
    }

    @MainActor
    func testLegacyScanWithoutImageOrKnownEngineIsReadable() async throws {
        let store = try makeStore()
        let model = OCRItemModel(extractedText: "Legacy scan", ocrType: "legacy")
        store.mainContext.insert(model)
        try store.mainContext.save()
        let scans = try await OCRRepository(modelContainer: store).fetchAll()
        let scan = try XCTUnwrap(scans.first)
        XCTAssertEqual(scan.id, model.id)
        XCTAssertEqual(scan.ocrType, .vision)
        XCTAssertNil(scan.imageData)
    }
}
