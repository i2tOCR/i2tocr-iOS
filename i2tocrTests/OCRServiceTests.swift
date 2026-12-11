import XCTest
@testable import i2tocr

final class OCRServiceTests: XCTestCase {
    @MainActor
    func testCloudSendsJPEGMultipartAndDecodesUnicode() async throws {
        let endpoint = URL(string: "https://ocr.example.test/ocr/sync")!
        let service = OCRService(endpoint: endpoint) { request in
            XCTAssertEqual(request.url, endpoint)
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.timeoutInterval, 90)
            let contentType = try XCTUnwrap(request.value(forHTTPHeaderField: "Content-Type"))
            let boundary = try XCTUnwrap(contentType.components(separatedBy: "boundary=").last)
            let body = try XCTUnwrap(request.httpBody)
            let jpegHeader = Data("Content-Type: image/jpeg\r\n\r\n".utf8)
            let headerRange = try XCTUnwrap(body.range(of: jpegHeader))
            XCTAssertEqual(body[headerRange.upperBound...].prefix(3), Data([0xff, 0xd8, 0xff]))
            XCTAssertNotNil(body.range(of: Data("name=\"lang\"\r\n\r\nfas".utf8)))
            XCTAssertNotNil(body.range(of: Data("filename=\"image.jpg\"".utf8)))
            XCTAssertEqual(body.suffix(boundary.utf8.count + 8), Data("\r\n--\(boundary)--\r\n".utf8))
            return Self.response(request, status: 200, json: #"{"status":"success","data":{"text":"  سلام OCR  "}}"#)
        }
        let text = try await service.extractTextServer(from: testImage())
        XCTAssertEqual(text, "سلام OCR")
    }

    @MainActor
    func testCloudPreservesServerErrorDetail() async throws {
        let service = OCRService { Self.response($0, status: 413, json: #"{"detail":"File exceeds the upload limit."}"#) }
        await expectError("OCR error: File exceeds the upload limit.") {
            try await service.extractTextServer(from: testImage())
        }
    }

    @MainActor
    func testCloudHandlesUnreadableResponseAndEmptyText() async {
        let invalid = OCRService { Self.response($0, status: 200, json: "<html></html>") }
        await expectError("OCR error: The server returned an unreadable response.") {
            try await invalid.extractTextServer(from: testImage())
        }
        let empty = OCRService { Self.response($0, status: 200, json: #"{"status":"success","data":{"text":"   "}}"#) }
        await expectError(OCRError.noTextFound.localizedDescription) {
            try await empty.extractTextServer(from: testImage())
        }
    }

    @MainActor
    func testCloudHandlesNetworkFailureAndInvalidImage() async {
        let service = OCRService { _ in throw URLError(.notConnectedToInternet) }
        await expectError(OCRError.networkError(URLError(.notConnectedToInternet).localizedDescription).localizedDescription) {
            try await service.extractTextServer(from: testImage())
        }
        await expectError(OCRError.imageConversionFailed.localizedDescription) {
            try await service.extractTextServer(from: UIImage())
        }
    }

    @MainActor
    func testVisionRecognizesRenderedText() async throws {
        let text = try await OCRService().extractTextVision(from: testImage(text: "Hello OCR"))
        XCTAssertTrue(text.localizedCaseInsensitiveContains("Hello"), text)
    }

    @MainActor
    func testVisionReportsBlankImages() async {
        await expectError(OCRError.noTextFound.localizedDescription) {
            try await OCRService().extractTextVision(from: testImage())
        }
    }

    @MainActor
    private func expectError(_ expected: String, _ operation: () async throws -> String) async {
        do {
            _ = try await operation()
            XCTFail("Expected an OCR error")
        } catch {
            XCTAssertEqual(error.localizedDescription, expected)
        }
    }

    private static func response(_ request: URLRequest, status: Int, json: String) -> (Data, URLResponse) {
        (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}
