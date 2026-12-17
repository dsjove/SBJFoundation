// swift-tools-version: 6.4
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJLocation",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [.library(name: "SBJLocation", targets: ["SBJLocation"])],
	dependencies: [
		.package(path: "../SBJLocalization")
	],
	targets: [
		.target(
			name: "SBJLocation",
			dependencies: [
				.product(name: "SBJLocalization", package: "SBJLocalization")
			],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJLocationTests",
			dependencies: [
				"SBJLocation",
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
