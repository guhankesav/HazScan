// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HazScanKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "HazScanCore", targets: ["HazScanCore"]),
        .library(name: "HazScanUI", targets: ["HazScanUI"]),
    ],
    targets: [
        .target(name: "HazScanCore", resources: [.process("Data")]),
        .target(name: "HazScanUI", dependencies: ["HazScanCore"]),
        .testTarget(name: "HazScanCoreTests", dependencies: ["HazScanCore"]),
    ]
)
