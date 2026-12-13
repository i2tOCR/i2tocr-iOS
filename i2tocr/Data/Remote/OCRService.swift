//
//  OCRService.swift
//  i2tocr
//
//  Created by baner on 5/14/26.
//

import Foundation
import Security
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
        let apiKey = try OCRCloudKeychain.read()
        guard apiKey != nil else { throw OCRError.missingCloudKey }
        guard let imageData = image.pngData() else { throw OCRError.imageConversionFailed }

        let request = try OCRCloudAPI.request(imageData: imageData, apiKey: apiKey)
        let (data, response) = try await URLSession.shared.data(for: request)
        return try OCRCloudAPI.text(from: data, response: response)
    }
}

enum OCRCloudKeychain {
    private static let service = "space.bardouei.i2tocr.cloud"
    private static let account = "ocr-api-key"

    private static var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func read() throws -> String? {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data,
              let key = String(data: data, encoding: .utf8) else {
            throw OCRError.cloudKeyUnavailable
        }
        return key
    }

    static func save(_ value: String) throws {
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, key.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw OCRError.invalidCloudKey
        }
        let data = Data(key.utf8)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        if status == errSecSuccess { return }
        guard status == errSecDuplicateItem,
              SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary) == errSecSuccess else {
            throw OCRError.cloudKeyUnavailable
        }
    }

    static func remove() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw OCRError.cloudKeyUnavailable
        }
    }
}
