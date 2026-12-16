// swift-tools-version:5.9
// Condu: a Dynamic-Island-style notch companion for Apple Silicon Macs.
// No third-party dependencies on purpose: the app has to stay small.
import PackageDescription

let package = Package(
    name: "Condu",
    platforms: [.macOS(.v11)],
    products: [
        .executable(name: "Condu", targets: ["Condu"]),
        .library(name: "ConduCore", targets: ["ConduCore"]),
        .library(name: "ConduKit", targets: ["ConduKit"]),
    ],
    targets: [
        // Pure logic. No AppKit, so every rule in it can be tested without a screen.
        .target(name: "ConduCore"),
        // AppKit user interface and the thin adapters to macOS.
        .target(
            name: "ConduKit",
            dependencies: ["ConduCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("IOKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("PDFKit"),
                .linkedFramework("CryptoKit"),
                .linkedFramework("Security"),
                .linkedLibrary("sqlite3"),
            ]
        ),
        .executableTarget(name: "Condu", dependencies: ["ConduKit"]),
        .testTarget(name: "ConduCoreTests", dependencies: ["ConduCore"]),
        .testTarget(name: "ConduKitTests", dependencies: ["ConduKit", "ConduCore"]),
        .testTarget(name: "E2ETests", dependencies: ["ConduCore"]),
    ]
)
