//
//  OCRNetworkModels.swift
//  i2tocr
//
//  Created by baner on 5/14/26.
//

import Foundation
import UIKit

enum OCRError: LocalizedError {
    case imageConversionFailed
    case imageTooLarge
    case noTextFound
    case cloudUnavailable
    case networkError(String)
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed: return "Image conversion failed."
        case .imageTooLarge: return "The image is still too large for Cloud OCR. Crop it and try again."
        case .noTextFound: return "No text found in the image."
        case .cloudUnavailable: return "Cloud OCR is temporarily unavailable. Try again later or use Vision AI."
        case .networkError(let message): return "Network error: \(message)"
        case .serverError(let message): return "Server error: \(message)"
        }
    }
}

enum OCRCloudAPI {
    static let endpoint = URL(string: "https://bardouei.space/i2t/api/ocr/sync")!
    private static let maxImageBytes = 10 * 1024 * 1024

    static func request(image: UIImage) throws -> URLRequest {
        let width = image.size.width * image.scale
        let height = image.size.height * image.scale
        guard width.isFinite, height.isFinite, width > 0, height > 0 else {
            throw OCRError.imageConversionFailed
        }

        // Match the OCR server's longest edge before uploading.
        var scale = min(1, 3000 / max(width, height))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard

        for _ in 0..<4 {
            let size = CGSize(width: max(1, floor(width * scale)), height: max(1, floor(height * scale)))
            let jpeg = autoreleasepool {
                UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.9) { context in
                    let bounds = CGRect(origin: .zero, size: size)
                    UIColor.white.setFill()
                    context.fill(bounds)
                    image.draw(in: bounds)
                }
            }
            if jpeg.count <= maxImageBytes {
                return try request(jpegData: jpeg)
            }
            // Redraw from the original so retries don't compound JPEG artifacts.
            scale *= 0.8
        }
        throw OCRError.imageTooLarge
    }

    static func request(jpegData: Data) throws -> URLRequest {
        guard !jpegData.isEmpty else { throw OCRError.imageConversionFailed }
        guard jpegData.count <= maxImageBytes else { throw OCRError.imageTooLarge }

        let boundary = UUID().uuidString
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        for (name, value) in [("lang", "fas+eng"), ("config", "--psm 6")] {
            body.append(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8)
        }
        body.append(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"image.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
        body.append(jpegData)
        body.append(contentsOf: "\r\n--\(boundary)--\r\n".utf8)
        request.httpBody = body
        return request
    }

    static func text(from data: Data, response: URLResponse) throws -> String {
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if [401, 403, 429, 502, 503, 504].contains(http.statusCode) { throw OCRError.cloudUnavailable }
        if http.statusCode == 413 { throw OCRError.imageTooLarge }

        let result = try? JSONDecoder().decode(OCRResponse.self, from: data)
        guard (200...299).contains(http.statusCode), result?.status == "success",
              let text = result?.data?.text.trimmingCharacters(in: .whitespacesAndNewlines) else {
            throw OCRError.serverError(result?.detail ?? "Unexpected OCR response (HTTP \(http.statusCode)).")
        }
        guard !text.isEmpty else { throw OCRError.noTextFound }
        return text
    }
}

private struct OCRResponse: Decodable {
    let status: String
    let data: OCRData?
    let detail: String?
}

private struct OCRData: Decodable {
    let text: String
}
