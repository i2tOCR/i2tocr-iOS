import Foundation

struct OCRResponse: Decodable {
    struct Result: Decodable {
        let text: String
    }

    let status: String?
    let data: Result?
    let detail: String?
}
