//
//  OCRNetworkModels.swift
//  i2tocr
//
//  Created by baner on 5/14/26.
//

import Foundation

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
        case .imageTooLarge: return "Cloud OCR accepts images up to 10 MB."
        case .noTextFound: return "No text found in the image."
        case .cloudUnavailable: return "Cloud OCR is temporarily unavailable. Try again later or use Vision AI."
        case .networkError(let message): return "Network error: \(message)"
        case .serverError(let message): return "Server error: \(message)"
        }
    }
}

enum OCRCloudAPI {
    static let endpoint = URL(string: "https://217.179.5.30/i2t/api/ocr/sync")!
    private static let maxImageBytes = 10 * 1024 * 1024

    static func request(imageData: Data) throws -> URLRequest {
        guard !imageData.isEmpty else { throw OCRError.imageConversionFailed }
        guard imageData.count <= maxImageBytes else { throw OCRError.imageTooLarge }

        let boundary = UUID().uuidString
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        for (name, value) in [("lang", "fas+eng"), ("config", "--psm 6")] {
            body.append(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8)
        }
        body.append(contentsOf: "--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"image.png\"\r\nContent-Type: image/png\r\n\r\n".utf8)
        body.append(imageData)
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
