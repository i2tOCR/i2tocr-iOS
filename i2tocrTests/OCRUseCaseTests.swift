import UIKit
import XCTest
@testable import i2tocr

struct StubOCRService: OCRServiceProtocol {
    func extractTextVision(from image: UIImage) async throws -> String {
        guard image.cgImage != nil else { throw OCRError.imageConversionFailed }
        return "Vision result"
    }

    func extractTextServer(from image: UIImage) async throws -> String {
        guard image.cgImage != nil else { throw OCRError.imageConversionFailed }
        return "سلام Cloud"
    }
}

@MainActor
func makeScanImage() -> UIImage {
    let size = CGSize(width: 420, height: 110)
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { context in
        UIColor.white.setFill()
        context.fill(CGRect(origin: .zero, size: size))
        NSString(string: "INVOICE 123").draw(at: CGPoint(x: 20, y: 20), withAttributes: [
            .font: UIFont.systemFont(ofSize: 50, weight: .bold),
            .foregroundColor: UIColor.black
        ])
    }
}

final class OCRUseCaseTests: XCTestCase {
    @MainActor
    func testEachModeUsesItsOwnEngine() async throws {
        let extract = ExtractTextUseCase(ocrService: StubOCRService())
        let image = makeScanImage()
        let local = try await extract.execute(image: image, type: .vision)
        let cloud = try await extract.execute(image: image, type: .server)
        XCTAssertEqual(local, "Vision result")
        XCTAssertEqual(cloud, "سلام Cloud")
    }

    @MainActor
    func testSaveCreatesDistinctScansWithDecodableImages() async throws {
        let container = DIContainer(inMemory: true)
        let image = makeScanImage()
        let save = container.saveOCRItemUseCase
        let first = try await save.execute(text: "سلام", image: image, type: .server)
        let second = try await save.execute(text: "سلام", image: image, type: .vision)
        let items = try await container.fetchAllItemsUseCase.execute()
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertEqual(items.count, 2)
        let cloud = try XCTUnwrap(items.first { $0.id == first.id })
        XCTAssertEqual(cloud.extractedText, "سلام")
        XCTAssertEqual(cloud.ocrType, .server)
        let savedImage = try XCTUnwrap(UIImage(data: XCTUnwrap(cloud.imageData)))
        XCTAssertEqual(savedImage.cgImage?.width, image.cgImage?.width)
    }

    func testVisionRejectsMissingPixels() async {
        do {
            _ = try await OCRService().extractTextVision(from: UIImage())
            XCTFail("Expected an image conversion error")
        } catch {
            guard case OCRError.imageConversionFailed = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    @MainActor
    func testVisionRecognizesPrintedEnglish() async throws {
        let text = try await OCRService().extractTextVision(from: makeScanImage())
        XCTAssertTrue(text.uppercased().contains("INVOICE"), text)
    }
}
