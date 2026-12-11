import SwiftUI

enum AppRoute: Equatable {
    case onboarding
    case biometricAuth
    case home
}

@MainActor
final class AppRouter: ObservableObject {
    @Published private(set) var currentRoute: AppRoute
    @Published private(set) var pendingImageURL: URL?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, initialRoute: AppRoute? = nil) {
        self.defaults = defaults
        currentRoute = initialRoute ?? (defaults.bool(forKey: "hasSeenOnboarding") ? .biometricAuth : .onboarding)
    }

    func finishOnboarding() {
        guard currentRoute == .onboarding else { return }
        defaults.set(true, forKey: "hasSeenOnboarding")
        currentRoute = .biometricAuth
    }

    func authenticationSuccess() {
        guard currentRoute == .biometricAuth else { return }
        currentRoute = .home
    }

    func openImage(_ url: URL) {
        pendingImageURL = url
    }

    func takePendingImage() -> URL? {
        guard currentRoute == .home else { return nil }
        defer { pendingImageURL = nil }
        return pendingImageURL
    }
}
