// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Imsakiyem",
    platforms: [.iOS(.v15), .macOS(.v13)],
    products: [.library(name: "Imsakiyem", targets: ["Imsakiyem"])],
    targets: [
        .target(name: "Imsakiyem"),
        .testTarget(name: "ImsakiyemTests", dependencies: ["Imsakiyem"])
    ]
)
