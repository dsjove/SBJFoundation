// swift-tools-version: 6.4
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJStructuredSemantics",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(name: "SBJStructuredSemantics", targets: ["SBJStructuredSemantics"]),
	],
	dependencies: [
		.package(path: "../SBJLocalization"),
		.package(path: "../SBJStructure"),
	],
	targets: [
		.target(
			name: "SBJStructuredSemantics",
			dependencies: [
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJStructure", package: "SBJStructure"),
			],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJStructuredSemanticsTests",
			dependencies: [
				"SBJStructuredSemantics",
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJStructure", package: "SBJStructure"),
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
