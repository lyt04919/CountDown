// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CountDown",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CountDown", targets: ["CountDown"])
    ],
    targets: [
        .executableTarget(
            name: "CountDown",
            path: "Sources/CountDown"
        )
    ]
)
