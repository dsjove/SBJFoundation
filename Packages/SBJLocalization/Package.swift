// swift-tools-version: 6.4

import PackageDescription

// Independent localization, text formatting, accessibility and symbology module.
let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJLocalization",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(name: "SBJLocalization", targets: ["SBJLocalization"]),
	],
	targets: [
		.target(
			name: "SBJLocalization",
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJLocalizationTests",
			dependencies: [
				"SBJLocalization",
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
