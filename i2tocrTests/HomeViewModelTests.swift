import XCTest
@testable import i2tocr

@MainActor
final class HomeViewModelTests: XCTestCase {
    func testCameraScanOpensDetailAndCanBeDeletedAfterReload() async throws {
        let container = DIContainer(inMemory: true, ocrService: StubOCRService())
        let home = HomeViewModel(container: container)
        await home.loadItems()
        XCTAssertTrue(home.items.isEmpty)
        await home.processCameraImage(makeScanImage())
        let item = try XCTUnwrap(home.navigateToDetail)
        XCTAssertEqual(item.extractedText, "Vision result")
        XCTAssertEqual(item.ocrType, .vision)
        XCTAssertEqual(home.items.first?.id, item.id)
        XCTAssertNil(home.errorMessage)
        XCTAssertFalse(home.isLoading)

        let reopened = HomeViewModel(container: container)
        await reopened.loadItems()
        XCTAssertEqual(reopened.items.map(\.id), [item.id])
        await reopened.deleteItem(item)
        XCTAssertTrue(reopened.items.isEmpty)
        await home.loadItems()
        XCTAssertTrue(home.items.isEmpty)
    }

    func testFileImportRecoversFromInvalidImageAndUsesCloudMode() async throws {
        let container = DIContainer(inMemory: true, ocrService: StubOCRService())
        let home = HomeViewModel(container: container)
        home.ocrMode = .server
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("invalid".utf8).write(to: url)
        await home.processSelectedFile(url)
        XCTAssertNotNil(home.errorMessage)
        XCTAssertFalse(home.isLoading)
        XCTAssertNil(home.navigateToDetail)
        XCTAssertTrue(home.items.isEmpty)

        try XCTUnwrap(makeScanImage().pngData()).write(to: url)
        await home.processSelectedFile(url)
        XCTAssertNil(home.errorMessage)
        XCTAssertFalse(home.isLoading)
        XCTAssertEqual(home.items.count, 1)
        XCTAssertEqual(home.navigateToDetail?.ocrType, .server)
        XCTAssertEqual(home.navigateToDetail?.extractedText, "سلام Cloud")
    }

    func testCancelledSelectionDoesNotCreateHistory() async {
        let home = HomeViewModel(container: DIContainer(inMemory: true))
        await home.processSelectedFile(nil)
        await home.processSelectedPhoto(nil)
        XCTAssertFalse(home.isLoading)
        XCTAssertNil(home.errorMessage)
        XCTAssertTrue(home.items.isEmpty)
        XCTAssertNil(home.navigateToDetail)
    }
}
