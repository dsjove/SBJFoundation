// swift-tools-version: 6.4

import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJGauge",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(name: "SBJGauge", targets: ["SBJGauge"]),
		.library(name: "SBJGaugePlaygrounds", targets: ["SBJGaugePlaygrounds"]),
	],
	dependencies: [
		.package(path: "../SBJLocalization"),
	],
	targets: [
		.target(
			name: "SBJGauge",
			dependencies: [.product(name: "SBJLocalization", package: "SBJLocalization")],
			resources: [.process("Resources/Media.xcassets")],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "SBJGaugePlaygrounds",
			dependencies: ["SBJGauge"],
			path: "Playgrounds",
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJGaugeTests",
			dependencies: ["SBJGauge"],
			swiftSettings: foundationSwiftSettings
		),
	]
)
