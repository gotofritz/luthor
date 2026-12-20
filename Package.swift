// swift-tools-version:6.0
import PackageDescription

let package = Package(
  name: "Luthor",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "LuthorDomain", targets: ["LuthorDomain"]),
    .library(name: "LuthorStore", targets: ["LuthorStore"]),
    .library(name: "LuthorViewModels", targets: ["LuthorViewModels"]),
  ],
  dependencies: [
    // Reads and writes the YAML text export (EventText).
    .package(url: "https://github.com/jpsim/Yams.git", from: "6.3.0")
  ],
  targets: [
    .target(name: "LuthorDomain"),
    .target(name: "LuthorStore", dependencies: ["LuthorDomain", .product(name: "Yams", package: "Yams")]),
    .target(name: "LuthorViewModels", dependencies: ["LuthorDomain", "LuthorStore"]),
    // One-off migration, deleted once run (NextEntryMigration).
    .executableTarget(name: "LuthorMigrateNextEntries", dependencies: ["LuthorStore"]),
    .target(
      name: "LuthorTestSupport",
      dependencies: ["LuthorDomain", "LuthorStore", "LuthorViewModels"],
      path: "Tests/LuthorTestSupport"
    ),
    .testTarget(name: "LuthorDomainTests", dependencies: ["LuthorDomain", "LuthorTestSupport"]),
    .testTarget(
      name: "LuthorStoreTests",
      dependencies: ["LuthorDomain", "LuthorStore", "LuthorTestSupport"],
      resources: [.copy("Fixtures")]
    ),
    .testTarget(
      name: "LuthorViewModelsTests",
      dependencies: ["LuthorViewModels", "LuthorDomain", "LuthorStore", "LuthorTestSupport"]
    ),
    // Launch and action timings on synthetic logs of years of use; `make bench` runs them alone.
    .testTarget(
      name: "LuthorPerformanceTests",
      dependencies: ["LuthorDomain", "LuthorStore", "LuthorViewModels", "LuthorTestSupport"]
    ),
    // End-to-end flows through the view models; `make test-acceptance` runs them alone.
    .testTarget(
      name: "LuthorAcceptanceTests",
      dependencies: ["LuthorDomain", "LuthorStore", "LuthorViewModels", "LuthorTestSupport"]
    ),
  ]
)
