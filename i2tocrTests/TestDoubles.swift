import UIKit
@testable import i2tocr

struct StubOCRService: OCRServiceProtocol {
    var vision: Result<String, OCRError> = .success("Vision text")
    var server: Result<String, OCRError> = .success("متن OCR")

    func extractTextVision(from image: UIImage) async throws -> String { try vision.get() }
    func extractTextServer(from image: UIImage) async throws -> String { try server.get() }
}

actor MemoryOCRRepository: OCRRepositoryProtocol {
    var items: [OCRItem]
    let failing: Bool

    init(items: [OCRItem] = [], failing: Bool = false) {
        self.items = items
        self.failing = failing
    }

    func save(item: OCRItem) async throws {
        try checkFailure()
        items.insert(item, at: 0)
    }

    func fetchAll() async throws -> [OCRItem] {
        try checkFailure()
        return items
    }

    func delete(id: UUID) async throws {
        try checkFailure()
        items.removeAll { $0.id == id }
    }

    private func checkFailure() throws {
        if failing { throw CocoaError(.fileWriteUnknown) }
    }
}

@MainActor
func testImage(text: String? = nil) -> UIImage {
    UIGraphicsImageRenderer(size: CGSize(width: 720, height: 240)).image { context in
        UIColor.white.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 720, height: 240))
        if let text {
            (text as NSString).draw(at: CGPoint(x: 40, y: 70), withAttributes: [
                .font: UIFont.systemFont(ofSize: 64, weight: .semibold),
                .foregroundColor: UIColor.black
            ])
        }
    }
}
