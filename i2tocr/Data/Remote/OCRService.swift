import Foundation
import ImageIO
import UIKit
import Vision

enum OCRError: LocalizedError {
    case imageConversionFailed
    case noTextFound
    case cameraUnavailable
    case cameraAccessDenied
    case networkError(String)
    case serverError(String)

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed: return "Could not read the selected image."
        case .noTextFound: return "No text found in the image."
        case .cameraUnavailable: return "The camera is unavailable on this device."
        case .cameraAccessDenied: return "Allow camera access in Settings to take a photo."
        case .networkError(let message): return "Network error: \(message)"
        case .serverError(let message): return "OCR error: \(message)"
        }
    }
}

final class OCRService: OCRServiceProtocol {
    private let endpoint: URL
    private let send: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    init(
        endpoint: URL = URL(string: "https://i2tocr.onrender.com/ocr/sync")!,
        send: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse) = {
            try await URLSession.shared.data(for: $0)
        }
    ) {
        self.endpoint = endpoint
        self.send = send
    }

    func extractTextVision(from image: UIImage) async throws -> String {
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        let handler: VNImageRequestHandler
        if let cgImage = image.cgImage {
            handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
        } else if let ciImage = image.ciImage {
            handler = VNImageRequestHandler(ciImage: ciImage, orientation: orientation)
        } else {
            throw OCRError.imageConversionFailed
        }

        let task = Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let supported = try request.supportedRecognitionLanguages()
            let preferred = ["fa", "en", "ar"].compactMap { language in
                supported.first { $0 == language || $0.hasPrefix("\(language)-") }
            }
            if !preferred.isEmpty {
                request.recognitionLanguages = preferred
            }
            try handler.perform([request])
            try Task.checkCancellation()
            let text = (request.results ?? [])
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: "\n")
            return try Self.requireText(text)
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    func extractTextServer(from image: UIImage) async throws -> String {
        guard let jpeg = image.jpegData(compressionQuality: 0.85) else {
            throw OCRError.imageConversionFailed
        }
        let boundary = UUID().uuidString
        var request = URLRequest(url: endpoint, timeoutInterval: 90)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        for (name, value) in [("lang", "fas"), ("config", "--psm 6")] {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n".utf8))
        }
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"image.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8))
        body.append(jpeg)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        request.httpBody = body

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await send(request)
        } catch {
            try Task.checkCancellation()
            throw OCRError.networkError(error.localizedDescription)
        }
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else {
            throw OCRError.serverError("The server returned an invalid response.")
        }
        let result = try? JSONDecoder().decode(OCRResponse.self, from: data)
        guard (200...299).contains(http.statusCode) else {
            throw OCRError.serverError(result?.detail ?? "HTTP \(http.statusCode)")
        }
        guard let result else {
            throw OCRError.serverError("The server returned an unreadable response.")
        }
        guard result.status == "success", let text = result.data?.text else {
            throw OCRError.serverError(result.detail ?? "Text recognition failed.")
        }
        return try Self.requireText(text)
    }

    private static func requireText(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw OCRError.noTextFound }
        return trimmed
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
