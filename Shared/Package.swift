// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "BonsaiKit",
  platforms: [.macOS(.v14), .iOS(.v17)],
  products: [.library(name: "BonsaiKit", targets: ["BonsaiKit"])],
  targets: [
    .target(name: "BonsaiKit"),
    .testTarget(name: "BonsaiKitTests", dependencies: ["BonsaiKit"]),
  ]
)
