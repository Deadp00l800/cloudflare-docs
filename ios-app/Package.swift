// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Momentum",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(name: "Momentum", targets: ["Momentum"])
    ],
    dependencies: [
        // Google Sign-In for iOS
        .package(
            url: "https://github.com/google/GoogleSignIn-iOS",
            from: "7.0.0"
        ),
        // Google API Client for Gmail & Calendar
        .package(
            url: "https://github.com/google/google-api-objectivec-client-for-rest",
            from: "3.0.0"
        ),
        // Natural Language toolkit is built-in via NaturalLanguage framework
        // Keychain access for storing tokens
        .package(
            url: "https://github.com/kishikawakatsumi/KeychainAccess",
            from: "4.2.2"
        )
    ],
    targets: [
        .target(
            name: "Momentum",
            dependencies: [
                .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS"),
                .product(name: "GoogleSignInSwift", package: "GoogleSignIn-iOS"),
                .product(name: "GoogleAPIClientForRESTCore", package: "google-api-objectivec-client-for-rest"),
                "KeychainAccess"
            ],
            path: "Sources/Momentum",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
