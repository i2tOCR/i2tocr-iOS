import UIKit
import XCTest
@testable import i2tocr

final class HomeViewModelTests: XCTestCase {
    @MainActor
    func testScanStoresImageAndNavigatesToItsResult() async throws {
        let repository = MemoryOCRRepository()
        let viewModel = HomeViewModel(service: StubOCRService(), repository: repository)
        await viewModel.processCameraImage(testImage())

        let result = try XCTUnwrap(viewModel.navigateToDetail)
        XCTAssertEqual(result.extractedText, "Vision text")
        XCTAssertEqual(result.ocrType, .vision)
        XCTAssertNotNil(result.imageData)
        XCTAssertFalse(viewModel.isLoading)
        let stored = try await repository.fetchAll()
        XCTAssertEqual(stored.map(\.id), [result.id])
        XCTAssertEqual(viewModel.items.map(\.id), [result.id])
    }

    @MainActor
    func testFileImportUsesSelectedModeAndDeleteRemovesHistory() async throws {
        let repository = MemoryOCRRepository()
        let viewModel = HomeViewModel(service: StubOCRService(), repository: repository)
        viewModel.ocrMode = .server
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        try XCTUnwrap(testImage().jpegData(compressionQuality: 0.8)).write(to: url)

        await viewModel.processSelectedFile(url)
        let item = try XCTUnwrap(viewModel.items.first)
        XCTAssertEqual(item.extractedText, "متن OCR")
        XCTAssertEqual(item.ocrType, .server)
        await viewModel.loadItems()
        XCTAssertEqual(viewModel.items.map(\.id), [item.id])
        await viewModel.deleteItem(item)
        XCTAssertTrue(viewModel.items.isEmpty)
        let stored = try await repository.fetchAll()
        XCTAssertTrue(stored.isEmpty)
    }

    @MainActor
    func testInvalidFileClearsLoadingAndReportsError() async throws {
        let viewModel = HomeViewModel(service: StubOCRService(), repository: MemoryOCRRepository())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not an image".utf8).write(to: url)
        await viewModel.processSelectedFile(url)
        XCTAssertEqual(viewModel.errorMessage, OCRError.imageConversionFailed.localizedDescription)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertTrue(viewModel.items.isEmpty)
    }

    @MainActor
    func testRecognitionAndStorageFailuresDoNotCreateHistory() async {
        let failedEngine = HomeViewModel(service: StubOCRService(vision: .failure(.noTextFound)), repository: MemoryOCRRepository())
        await failedEngine.processCameraImage(testImage())
        XCTAssertEqual(failedEngine.errorMessage, OCRError.noTextFound.localizedDescription)
        XCTAssertFalse(failedEngine.isLoading)
        XCTAssertNil(failedEngine.navigateToDetail)

        let failedStorage = HomeViewModel(service: StubOCRService(), repository: MemoryOCRRepository(failing: true))
        await failedStorage.loadItems()
        XCTAssertNotNil(failedStorage.errorMessage)
        await failedStorage.processCameraImage(testImage())
        XCTAssertNotNil(failedStorage.errorMessage)
        XCTAssertTrue(failedStorage.items.isEmpty)
        XCTAssertNil(failedStorage.navigateToDetail)
    }

    @MainActor
    func testPreventsAnOverlappingScanAndKeepsTheOriginalEngine() async throws {
        let service = DeferredOCRService()
        let repository = MemoryOCRRepository()
        let viewModel = HomeViewModel(service: service, repository: repository)
        let first = Task { await viewModel.processCameraImage(testImage()) }
        await service.waitForRequest()
        XCTAssertTrue(viewModel.isLoading)
        viewModel.ocrMode = .server
        await viewModel.processCameraImage(testImage())
        await service.completeRequest()
        await first.value

        let items = try await repository.fetchAll()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.ocrType, .vision)
        XCTAssertFalse(viewModel.isLoading)
    }
}

private actor DeferredOCRService: OCRServiceProtocol {
    private var request: CheckedContinuation<String, Never>?
    private var requestObserver: CheckedContinuation<Void, Never>?

    func extractTextVision(from image: UIImage) async throws -> String {
        await withCheckedContinuation { continuation in
            request = continuation
            requestObserver?.resume()
            requestObserver = nil
        }
    }

    func extractTextServer(from image: UIImage) async throws -> String { "Server text" }

    func waitForRequest() async {
        guard request == nil else { return }
        await withCheckedContinuation { requestObserver = $0 }
    }

    func completeRequest() {
        request?.resume(returning: "Vision text")
        request = nil
    }
}
