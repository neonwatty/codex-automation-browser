// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "BonsaiMac",
  platforms: [.macOS(.v14)],
  dependencies: [
    .package(path: "../Shared"),
    .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.1"),
    .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.29.0"),
  ],
  targets: [
    .target(name: "ColdSQLite"),
    .target(
      name: "BonsaiService",
      dependencies: [
        "ColdSQLite",
        .product(name: "BonsaiKit", package: "Shared"),
        .product(name: "GRDB", package: "GRDB.swift"),
        .product(name: "Hummingbird", package: "hummingbird"),
      ]),
    .executableTarget(
      name: "Companion",
      dependencies: [
        "BonsaiService", .product(name: "BonsaiKit", package: "Shared"),
      ]),
    .executableTarget(name: "Shadow", dependencies: ["BonsaiService"]),
    .testTarget(name: "BonsaiServiceTests", dependencies: ["BonsaiService", "Companion"]),
  ]
)
