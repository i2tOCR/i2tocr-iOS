import SwiftData
import XCTest
@testable import i2tocr

final class OCRRepositoryTests: XCTestCase {
    @MainActor
    func testSwiftDataRoundTripOrderAndDelete() async throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: OCRItemModel.self, configurations: configuration)
        let repository = OCRRepository(modelContainer: container)
        let older = OCRItem(id: UUID(), createdAt: .distantPast, extractedText: "متن قدیمی", ocrType: .server, imageData: nil)
        let newer = OCRItem(id: UUID(), createdAt: .now, extractedText: "New text", ocrType: .vision, imageData: Data([1, 2, 3]))
        try await repository.save(item: older)
        try await repository.save(item: newer)

        let reader = OCRRepository(modelContainer: container)
        let items = try await reader.fetchAll()
        XCTAssertEqual(items.map(\.id), [newer.id, older.id])
        XCTAssertEqual(items.last?.extractedText, older.extractedText)
        XCTAssertEqual(items.last?.ocrType, .server)
        XCTAssertEqual(items.first?.imageData, newer.imageData)

        try await reader.delete(id: older.id)
        try await reader.delete(id: older.id)
        let remaining = try await reader.fetchAll()
        XCTAssertEqual(remaining.map(\.id), [newer.id])
    }

    @MainActor
    func testUnknownStoredModeFallsBackToVision() async throws {
        let container = try ModelContainer(for: OCRItemModel.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        container.mainContext.insert(OCRItemModel(extractedText: "Legacy scan", ocrType: "legacy"))
        try container.mainContext.save()
        let items = try await OCRRepository(modelContainer: container).fetchAll()
        XCTAssertEqual(items.first?.ocrType, .vision)
    }
}
