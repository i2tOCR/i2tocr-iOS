import SwiftUI

struct RootView: View {
    @EnvironmentObject private var router: AppRouter
    let homeViewModel: HomeViewModel
    let authenticator: any DeviceAuthenticating

    var body: some View {
        ZStack {
            switch router.currentRoute {
            case .onboarding:
                OnboardingView()
                    .transition(.opacity)
            case .biometricAuth:
                BiometricAuthView(authenticator: authenticator)
                    .transition(.opacity)
            case .home:
                HomeView(viewModel: homeViewModel)
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.4), value: router.currentRoute)
    }
}
