import PhotosUI
import SwiftUI

extension OCRItem.OCRType {
    var label: String {
        switch self {
        case .vision: return "Vision AI"
        case .server: return "OCR"
        }
    }

    var icon: String {
        switch self {
        case .vision: return "eye.fill"
        case .server: return "server.rack"
        }
    }
}

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var items: [OCRItem] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published var ocrMode: OCRItem.OCRType = .vision
    @Published var showSideMenu = false
    @Published var showImagePicker = false
    @Published var showFilePicker = false
    @Published var selectedPhotoItem: PhotosPickerItem?
    @Published var navigateToDetail: OCRItem?

    private let extractTextUseCase: ExtractTextUseCase
    private let saveOCRItemUseCase: SaveOCRItemUseCase
    private let fetchAllItemsUseCase: FetchAllItemsUseCase
    private let deleteItemUseCase: DeleteItemUseCase
    private var historyRevision = 0

    init(service: any OCRServiceProtocol, repository: any OCRRepositoryProtocol) {
        extractTextUseCase = ExtractTextUseCase(ocrService: service)
        saveOCRItemUseCase = SaveOCRItemUseCase(repository: repository)
        fetchAllItemsUseCase = FetchAllItemsUseCase(repository: repository)
        deleteItemUseCase = DeleteItemUseCase(repository: repository)
    }

    func loadItems() async {
        let revision = historyRevision
        do {
            let savedItems = try await fetchAllItemsUseCase.execute()
            guard revision == historyRevision, !Task.isCancelled else { return }
            items = savedItems
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    func processSelectedFile(_ url: URL) async {
        await process {
            let data = try await Task.detached(priority: .userInitiated) {
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                return try Data(contentsOf: url)
            }.value
            guard let image = UIImage(data: data) else { throw OCRError.imageConversionFailed }
            return image
        }
    }

    func processSelectedPhoto(_ item: PhotosPickerItem) async {
        await process {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                throw OCRError.imageConversionFailed
            }
            return image
        }
    }

    func processCameraImage(_ image: UIImage) async {
        await process { image }
    }

    private func process(_ getImage: () async throws -> UIImage) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        let mode = ocrMode
        defer { isLoading = false }

        do {
            let image = try await getImage()
            try Task.checkCancellation()
            let text = try await extractTextUseCase.execute(image: image, type: mode)
            try Task.checkCancellation()
            let newItem = try await saveOCRItemUseCase.execute(text: text, image: image, type: mode)
            historyRevision += 1
            if !items.contains(where: { $0.id == newItem.id }) {
                items.insert(newItem, at: 0)
            }
            navigateToDetail = newItem
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    func deleteItem(_ item: OCRItem) async {
        do {
            try await deleteItemUseCase.execute(id: item.id)
            historyRevision += 1
            items.removeAll { $0.id == item.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
