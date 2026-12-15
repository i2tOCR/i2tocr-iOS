//
//  i2tocrTests.swift
//  i2tocrTests
//
//  Created by bardouei on 7/12/24.
//

import XCTest
import Foundation
import UIKit
@testable import i2tocr

final class i2tocrTests: XCTestCase {
    func testCloudOCRUsesWebEndpointWithoutCredentials() throws {
        let request = try OCRCloudAPI.request(jpegData: Data("sample".utf8))
        let body = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)

        XCTAssertEqual(request.url?.absoluteString, "https://bardouei.space/i2t/api/ocr/sync")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertNil(request.value(forHTTPHeaderField: "X-API-Key"))
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(body.contains("filename=\"image.jpg\""))
        XCTAssertTrue(body.contains("Content-Type: image/jpeg"))
        XCTAssertTrue(body.contains("fas+eng"))
        XCTAssertTrue(body.contains("--psm 6"))
        XCTAssertFalse(body.lowercased().contains("api_key"))
    }

    private func uploadedJPEG(for image: UIImage) throws -> Data {
        let request = try OCRCloudAPI.request(image: image)
        let body = try XCTUnwrap(request.httpBody)
        let start = try XCTUnwrap(body.range(of: Data("Content-Type: image/jpeg\r\n\r\n".utf8))).upperBound
        let end = try XCTUnwrap(body.range(of: Data("\r\n--".utf8), options: .backwards)).lowerBound
        let data = body.subdata(in: start..<end)
        XCTAssertTrue(data.starts(with: [0xff, 0xd8]))
        XCTAssertLessThanOrEqual(data.count, 10 * 1024 * 1024)
        return data
    }

    func testCloudOCRFitsCameraPhotoExceedingPNGUploadLimit() throws {
        let width = 4032, height = 3024
        var pixels = Data(count: width * height * 4)
        pixels.withUnsafeMutableBytes { buffer in
            arc4random_buf(buffer.baseAddress!, buffer.count)
        }
        let provider = try XCTUnwrap(CGDataProvider(data: pixels as CFData))
        let cgImage = try XCTUnwrap(CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        ))
        let photo = UIImage(cgImage: cgImage)
        let pngSize = try autoreleasepool { try XCTUnwrap(photo.pngData()).count }
        XCTAssertGreaterThan(pngSize, 10 * 1024 * 1024)
        let upload = try XCTUnwrap(UIImage(data: uploadedJPEG(for: photo)))
        XCTAssertEqual(upload.size.width / upload.size.height, 4.0 / 3.0, accuracy: 0.001)
        XCTAssertLessThanOrEqual(upload.size.width, 3000)
    }

    func testCloudOCRBoundsPixelCountAndPreservesOrientation() throws {
        let large = UIImage(ciImage: CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 8192, height: 4096)))
        let resized = try XCTUnwrap(UIImage(data: uploadedJPEG(for: large)))
        XCTAssertEqual(resized.size, CGSize(width: 3000, height: 1500))

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let original = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 60), format: format).image { _ in }
        let rotated = UIImage(cgImage: try XCTUnwrap(original.cgImage), scale: 2, orientation: .right)
        let upright = try XCTUnwrap(UIImage(data: uploadedJPEG(for: rotated)))
        XCTAssertEqual(upright.size, CGSize(width: 120, height: 200))
        XCTAssertEqual(upright.imageOrientation, .up)
        XCTAssertThrowsError(try OCRCloudAPI.request(image: UIImage()))
    }

    func testCloudOCRRejectsEmptyAndOversizedImages() {
        XCTAssertThrowsError(try OCRCloudAPI.request(jpegData: Data())) { error in
            guard case OCRError.imageConversionFailed = error else { return XCTFail("Unexpected error: \(error)") }
        }
        XCTAssertThrowsError(try OCRCloudAPI.request(jpegData: Data(count: 10 * 1024 * 1024 + 1))) { error in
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

    func testCloudOCRRejectsBlankTextAndUnexpectedResponses() throws {
        let response = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: 200, httpVersion: nil, headerFields: nil))
        let blank = Data(#"{"status":"success","data":{"text":"  "}}"#.utf8)
        XCTAssertThrowsError(try OCRCloudAPI.text(from: blank, response: response)) { error in
            guard case OCRError.noTextFound = error else { return XCTFail("Expected a no-text error") }
        }
        XCTAssertThrowsError(try OCRCloudAPI.text(from: Data("invalid".utf8), response: response)) { error in
            guard case OCRError.serverError = error else { return XCTFail("Expected an invalid response error") }
        }
    }

    func testCloudOCRHandlesSizeAndAvailabilityErrors() throws {
        for code in [403, 429, 502, 503, 504] {
            let response = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: code, httpVersion: nil, headerFields: nil))
            XCTAssertThrowsError(try OCRCloudAPI.text(from: Data(), response: response)) { error in
                guard case OCRError.cloudUnavailable = error else { return XCTFail("Expected an availability error") }
            }
        }
        let tooLarge = try XCTUnwrap(HTTPURLResponse(url: OCRCloudAPI.endpoint, statusCode: 413, httpVersion: nil, headerFields: nil))
        XCTAssertThrowsError(try OCRCloudAPI.text(from: Data(), response: tooLarge)) { error in
            guard case OCRError.imageTooLarge = error else { return XCTFail("Expected a size error") }
        }
    }
}
