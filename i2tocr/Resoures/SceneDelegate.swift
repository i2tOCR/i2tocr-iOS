import LocalAuthentication
import SwiftUI
import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var router: AppRouter?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        self.window = window

        do {
            var router = AppRouter()
            var authenticator: any DeviceAuthenticating = LocalDeviceAuthenticator()
            var inMemory = false
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--ui-testing") {
                inMemory = true
                router = AppRouter(
                    defaults: UserDefaults(suiteName: "i2tocr-ui-tests") ?? .standard,
                    initialRoute: arguments.contains("--ui-home") ? .home : .onboarding
                )
                authenticator = UITestAuthenticator()
            }
            #endif
            self.router = router
            if let url = connectionOptions.urlContexts.first?.url {
                router.openImage(url)
            }

            let container = try DIContainer(inMemory: inMemory)
            #if DEBUG
            if inMemory && arguments.contains("--ui-history") {
                container.modelContainer.mainContext.insert(OCRItemModel(
                    extractedText: "Sample OCR text", ocrType: OCRItem.OCRType.vision.rawValue
                ))
                try container.modelContainer.mainContext.save()
            }
            #endif
            let rootView = RootView(homeViewModel: container.homeViewModel, authenticator: authenticator)
                .environmentObject(router)
            window.rootViewController = UIHostingController(rootView: rootView)
        } catch {
            window.rootViewController = UIHostingController(rootView: ContentUnavailableView(
                "Couldn’t open scan history",
                systemImage: "exclamationmark.triangle",
                description: Text("Close and reopen the app to try again.")
            ))
        }
        window.makeKeyAndVisible()
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        if let url = contexts.first?.url {
            router?.openImage(url)
        }
    }
}

#if DEBUG
private struct UITestAuthenticator: DeviceAuthenticating {
    let biometricType = LABiometryType.none
    func authenticate() async throws {}
}
#endif
