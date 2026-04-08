import Foundation
import GoogleSignIn
import SwiftUI

// MARK: - GoogleAuthService
// Handles Google Sign-In and OAuth token management for Gmail + Calendar APIs

@MainActor
final class GoogleAuthService: ObservableObject {
    static let shared = GoogleAuthService()

    @Published var currentUser: GIDGoogleUser?
    @Published var isSignedIn: Bool = false
    @Published var signInError: Error?

    // Required OAuth scopes
    private let scopes = [
        "https://www.googleapis.com/auth/gmail.readonly",
        "https://www.googleapis.com/auth/calendar",
        "https://www.googleapis.com/auth/calendar.events"
    ]

    private init() {
        restoreSignIn()
    }

    private func restoreSignIn() {
        GIDSignIn.sharedInstance.restorePreviousSignIn { [weak self] user, error in
            Task { @MainActor in
                if let user = user {
                    self?.currentUser = user
                    self?.isSignedIn = true
                    UserDefaults.standard.set(user.profile?.email, forKey: "googleAccount")
                }
            }
        }
    }

    func signIn(presenting viewController: UIViewController) async throws {
        let config = GIDConfiguration(clientID: GoogleConfig.clientID)
        GIDSignIn.sharedInstance.configuration = config

        do {
            let result = try await GIDSignIn.sharedInstance.signIn(
                withPresenting: viewController,
                hint: nil,
                additionalScopes: scopes
            )
            currentUser = result.user
            isSignedIn = true
            UserDefaults.standard.set(result.user.profile?.email, forKey: "googleAccount")
        } catch {
            signInError = error
            throw error
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        currentUser = nil
        isSignedIn = false
        UserDefaults.standard.removeObject(forKey: "googleAccount")
    }

    /// Returns a fresh access token, refreshing if needed
    func accessToken() async throws -> String {
        guard let user = currentUser else {
            throw GoogleAuthError.notSignedIn
        }
        try await user.refreshTokensIfNeeded()
        guard let token = user.accessToken.tokenString else {
            throw GoogleAuthError.tokenUnavailable
        }
        return token
    }
}

// MARK: - Errors

enum GoogleAuthError: LocalizedError {
    case notSignedIn
    case tokenUnavailable

    var errorDescription: String? {
        switch self {
        case .notSignedIn: return "Please sign in with Google first."
        case .tokenUnavailable: return "Could not obtain access token."
        }
    }
}

// MARK: - Config Placeholder (replace with real values)

enum GoogleConfig {
    /// Set this to your OAuth 2.0 Client ID from Google Cloud Console
    static let clientID = "YOUR_GOOGLE_CLIENT_ID.apps.googleusercontent.com"
}
