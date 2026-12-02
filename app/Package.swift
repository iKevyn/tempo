// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Tempo",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(name: "Tempo", path: "Sources/Tempo")
    ]
)
