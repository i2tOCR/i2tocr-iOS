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
    func testCloudOCRUsesWebEndpointWithoutCredentials() throws {
        let request = try OCRCloudAPI.request(imageData: Data("sample".utf8))
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)

        XCTAssertEqual(request.url?.absoluteString, "https://217.179.5.30/i2t/api/ocr/sync")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.value(forHTTPHeaderField: "X-API-Key"))
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(body.contains("filename=\"image.png\""))
        XCTAssertTrue(body.contains("Content-Type: image/png"))
        XCTAssertTrue(body.contains("fas+eng"))
        XCTAssertTrue(body.contains("--psm 6"))
        XCTAssertFalse(body.lowercased().contains("api_key"))
    }

    func testCloudOCRRejectsEmptyAndOversizedImages() {
        XCTAssertThrowsError(try OCRCloudAPI.request(imageData: Data())) { error in
            guard case OCRError.imageConversionFailed = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertThrowsError(try OCRCloudAPI.request(imageData: Data(count: 10 * 1024 * 1024 + 1))) { error in
            guard case OCRError.imageTooLarge = error else { return XCTFail("Unexpected error: \(error)") }
        }
    }

    func testCloudOCRDecodesPersianAndHandlesServiceErrors() throws {
        let data = Data(#"{"status":"success","data":{"text":" سلام دنیا "},"detail":null}"#.utf8)
        let ok = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: 200, httpVersion: nil, headerFields: nil))
        let unauthorized = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: 401, httpVersion: nil, headerFields: nil))

        XCTAssertEqual(try OCRCloudAPI.text(from: data, response: ok), "سلام دنیا")
        XCTAssertThrowsError(try OCRCloudAPI.text(from: Data(), response: unauthorized)) { error in
            guard case OCRError.cloudUnavailable = error else { return XCTFail("Unexpected error: \(error)") }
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
