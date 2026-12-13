//
//  i2tocrTests.swift
//  i2tocrTests
//
//  Created by bardouei on 7/12/24.
//

import XCTest
import Foundation
@testable import i2tocr

final class i2tocrTests: XCTestCase {
    func testCloudOCRUsesNewHTTPSHostAndAuthenticatedPNGUploader() throws {
        let request = try OCRCloudAPI.request(imageData: Data("sample".utf8), apiKey: "test-key")
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)

        XCTAssertEqual(request.url?.absoluteString, "https://ocr.bardouei.space/ocr/sync")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-API-Key"), "test-key")
        XCTAssertTrue(body.contains("filename=\"image.png\""))
        XCTAssertTrue(body.contains("Content-Type: image/png"))
        XCTAssertTrue(body.contains("fas+eng"))
        XCTAssertTrue(body.contains("--psm 6"))
        XCTAssertFalse(body.contains("test-key"))
    }

    func testCloudOCRRequiresAKeyAndRejectsOversizedImages() {
        XCTAssertThrowsError(try OCRCloudAPI.request(imageData: Data([1]), apiKey: nil)) { error in
            guard case OCRError.missingCloudKey = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertThrowsError(try OCRCloudAPI.request(imageData: Data(count: 10 * 1024 * 1024 + 1), apiKey: "test-key")) { error in
            guard case OCRError.imageTooLarge = error else { return XCTFail("Unexpected error: \(error)") }
        }
    }

    func testCloudOCRDecodesPersianAndHandlesAuthorizationErrors() throws {
        let data = Data(#"{"status":"success","data":{"text":" سلام دنیا "},"detail":null}"#.utf8)
        let ok = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: 200, httpVersion: nil, headerFields: nil))
        let unauthorized = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: 401, httpVersion: nil, headerFields: nil))

        XCTAssertEqual(try OCRCloudAPI.text(from: data, response: ok), "سلام دنیا")
        XCTAssertThrowsError(try OCRCloudAPI.text(from: Data(), response: unauthorized)) { error in
            guard case OCRError.invalidCloudKey = error else { return XCTFail("Unexpected error: \(error)") }
        }
    }

    func testUppercaseConversion() throws {
        // 1️⃣ Arrange
        let input = "hello"
        let expectedOutput = "HELLO"

        // 2️⃣ Act
        let result = StringHelper.uppercase(input)

        // 3️⃣ Assert
        XCTAssertEqual(result, expectedOutput, "uppercase() should convert text to upper case")
    }
}

struct StringHelper {
    static func uppercase(_ value: String) -> String {
        return value.uppercased()
    }
}
