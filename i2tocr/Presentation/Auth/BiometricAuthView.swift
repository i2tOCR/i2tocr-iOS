import LocalAuthentication
import SwiftUI

@MainActor
protocol DeviceAuthenticating {
    var biometricType: LABiometryType { get }
    func authenticate() async throws
}

struct LocalDeviceAuthenticator: DeviceAuthenticating {
    var biometricType: LABiometryType {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
            return .none
        }
        return context.biometryType
    }

    func authenticate() async throws {
        let context = LAContext()
        let success = try await withTaskCancellationHandler {
            try await context.evaluatePolicy(
                .deviceOwnerAuthentication, localizedReason: "Verify your identity to open your scans"
            )
        } onCancel: {
            context.invalidate()
        }
        guard success else { throw LAError(.authenticationFailed) }
    }
}

@MainActor
final class BiometricAuthViewModel: ObservableObject {
    @Published private(set) var isAuthenticating = false
    @Published private(set) var authError: String?
    @Published private(set) var showRetryButton = false
    private let authenticator: any DeviceAuthenticating

    init(authenticator: any DeviceAuthenticating) {
        self.authenticator = authenticator
    }

    var biometricIconName: String {
        switch authenticator.biometricType {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        default: return "lock.shield.fill"
        }
    }

    var biometricLabel: String {
        switch authenticator.biometricType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "device passcode"
        }
    }

    func startAuthentication() async -> Bool {
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        authError = nil
        showRetryButton = false
        defer { isAuthenticating = false }
        do {
            try await authenticator.authenticate()
            try Task.checkCancellation()
            return true
        } catch {
            guard !Task.isCancelled else { return false }
            switch (error as? LAError)?.code {
            case .passcodeNotSet:
                authError = "Set a device passcode in Settings to unlock your scans."
            case .userCancel, .systemCancel, .appCancel:
                authError = "Authentication cancelled."
            default:
                authError = "Authentication failed. Please try again."
            }
            showRetryButton = true
            return false
        }
    }
}

struct BiometricAuthView: View {
    @StateObject private var viewModel: BiometricAuthViewModel
    @EnvironmentObject var router: AppRouter
    @State private var pulseAnimation = false
    @State private var iconScale = false

    init(authenticator: any DeviceAuthenticating) {
        _viewModel = StateObject(wrappedValue: BiometricAuthViewModel(authenticator: authenticator))
    }

    var body: some View {
        ZStack {
            // Background
            Color.tlBackground.ignoresSafeArea()

            // Background gradient blob
            RadialGradient(
                colors: [Color.tlPrimary.opacity(0.25), Color.clear],
                center: .center,
                startRadius: 10,
                endRadius: 350
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // App Logo area
                VStack(spacing: 16) {
                    Image(systemName: "doc.viewfinder")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(Color.tlPrimaryLight)

                    Text("I2TOCR")
                        .font(TLFont.display(32))
                        .foregroundStyle(Color.tlText)
                }
                .padding(.bottom, 64)

                // Biometric Icon
                ZStack {
                    // Pulse rings
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .stroke(Color.tlPrimary.opacity(0.15 - Double(i) * 0.04), lineWidth: 1)
                            .frame(
                                width: CGFloat(100 + i * 40),
                                height: CGFloat(100 + i * 40)
                            )
                            .scaleEffect(pulseAnimation ? 1.1 : 1.0)
                            .animation(
                                .easeInOut(duration: 1.5)
                                .repeatForever(autoreverses: true)
                                .delay(Double(i) * 0.2),
                                value: pulseAnimation
                            )
                    }

                    // Icon background
                    Circle()
                        .fill(Color.tlSurface2)
                        .frame(width: 96, height: 96)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.tlPrimary, Color.tlPrimaryLight.opacity(0.4)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )

                    Image(systemName: viewModel.biometricIconName)
                        .font(.system(size: 40))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.tlPrimaryLight, Color.tlPrimary],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .scaleEffect(iconScale ? 1.1 : 1.0)
                        .animation(.spring(duration: 0.3), value: iconScale)
                }
                .padding(.bottom, 40)

                // Title & subtitle
                VStack(spacing: 10) {
                    Text("Login to App")
                        .font(TLFont.display(24))
                        .foregroundStyle(Color.tlText)

                    Text("Verify your identity with \(viewModel.biometricLabel)")
                        .font(TLFont.body(15))
                        .foregroundStyle(Color.tlTextSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 32)

                // Error message
                if let error = viewModel.authError {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.tlError)
                        Text(error)
                            .font(TLFont.body(14))
                            .foregroundStyle(Color.tlError)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .glassCard()
                    .padding(.horizontal, 32)
                    .padding(.bottom, 20)
                    .transition(.scale.combined(with: .opacity))
                }

                // Loading or Retry
                if viewModel.isAuthenticating {
                    ProgressView()
                        .tint(Color.tlPrimaryLight)
                        .scaleEffect(1.3)
                        .padding(.bottom, 20)
                }

                if viewModel.showRetryButton {
                    Button {
                        iconScale = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            iconScale = false
                        }
                        Task { await authenticate() }
                    } label: {
                        Label("Try Again", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.horizontal, 48)
                }

                Spacer()
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear { pulseAnimation = true }
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { await authenticate() }
        }
    }

    private func authenticate() async {
        if await viewModel.startAuthentication() {
            router.authenticationSuccess()
        }
    }
}
