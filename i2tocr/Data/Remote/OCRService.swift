//
//  OCRService.swift
//  i2tocr
//
//  Created by baner on 5/14/26.
//

import Foundation
import SwiftUI
import Vision

final class OCRService: OCRServiceProtocol {
    
    // MARK: - Vision OCR (Apple built-in)
    func extractTextVision(from image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw OCRError.imageConversionFailed
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: OCRError.networkError(error.localizedDescription))
                    return
                }
                
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let text = observations
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: "\n")
                
                if text.isEmpty {
                    continuation.resume(throwing: OCRError.noTextFound)
                } else {
                    continuation.resume(returning: text)
                }
            }
            
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["fa", "en", "ar"]
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: OCRError.networkError(error.localizedDescription))
            }
        }
    }
    
    func extractTextServer(from image: UIImage) async throws -> String {
        guard let imageData = image.pngData() else { throw OCRError.imageConversionFailed }

        let request = try OCRCloudAPI.request(imageData: imageData)
        let (data, response) = try await URLSession.shared.data(for: request)
        return try OCRCloudAPI.text(from: data, response: response)
    }
}
