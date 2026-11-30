// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "TextForge",
    platforms: [.iOS(.v15)],
    products: [.library(name: "TextForge", targets: ["TextForge"])],
    targets: [
        .target(
            name: "TextForge",
            resources: [.copy("PrivacyInfo.xcprivacy")],
            linkerSettings: [.linkedFramework("WebKit"), .linkedLibrary("xml2")]
        ),
        .testTarget(name: "TextForgeTests", dependencies: ["TextForge"])
    ]
)
