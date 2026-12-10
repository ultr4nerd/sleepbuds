// swift-tools-version: 5.9
import PackageDescription

// Hardware-independent protocol tests. The iOS application remains an XcodeGen project.
let package = Package(
    name: "SleepbudsProtocol",
    products: [.library(name: "SleepbudsProtocol", targets: ["SleepbudsProtocol"])],
    targets: [
        .target(name: "SleepbudsProtocol", path: "Sources/Diagnostics"),
        .testTarget(name: "SleepbudsProtocolTests", dependencies: ["SleepbudsProtocol"], path: "Tests/Diagnostics")
    ]
)
