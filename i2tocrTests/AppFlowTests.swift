import LocalAuthentication
import XCTest
@testable import i2tocr

final class AppFlowTests: XCTestCase {
    @MainActor
    func testRouterPersistsOnboardingAndHoldsImageUntilAuthenticated() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let router = AppRouter(defaults: defaults)
        let imageURL = URL(fileURLWithPath: "/sample.jpg")
        router.openImage(imageURL)
        router.authenticationSuccess()
        XCTAssertEqual(router.currentRoute, .onboarding)
        XCTAssertNil(router.takePendingImage())
        router.finishOnboarding()
        XCTAssertEqual(router.currentRoute, .biometricAuth)
        XCTAssertEqual(AppRouter(defaults: defaults).currentRoute, .biometricAuth)
        XCTAssertNil(router.takePendingImage())
        router.authenticationSuccess()
        XCTAssertEqual(router.currentRoute, .home)
        XCTAssertEqual(router.takePendingImage(), imageURL)
        XCTAssertNil(router.takePendingImage())
    }

    @MainActor
    func testOnboardingStopsAtLastPage() {
        let model = OnboardingViewModel()
        XCTAssertFalse(model.isLastPage)
        for _ in 0...model.pages.count { model.nextPage() }
        XCTAssertTrue(model.isLastPage)
        XCTAssertEqual(model.currentPage, model.pages.count - 1)
    }

    @MainActor
    func testAuthenticationSuccessClearsLoading() async {
        let model = BiometricAuthViewModel(authenticator: StubAuthenticator(biometricType: .faceID))
        XCTAssertEqual(model.biometricLabel, "Face ID")
        let success = await model.startAuthentication()
        XCTAssertTrue(success)
        XCTAssertFalse(model.isAuthenticating)
        XCTAssertFalse(model.showRetryButton)
        XCTAssertNil(model.authError)
    }

    @MainActor
    func testAuthenticationCancellationAndMissingPasscodeCanRetry() async {
        for error in [LAError.Code.userCancel, .passcodeNotSet] {
            let model = BiometricAuthViewModel(authenticator: StubAuthenticator(error: error))
            let success = await model.startAuthentication()
            XCTAssertFalse(success)
            XCTAssertFalse(model.isAuthenticating)
            XCTAssertTrue(model.showRetryButton)
            XCTAssertNotNil(model.authError)
        }
    }
}

private struct StubAuthenticator: DeviceAuthenticating {
    var biometricType: LABiometryType = .none
    var error: LAError.Code?

    func authenticate() async throws {
        if let error { throw LAError(error) }
    }
}
