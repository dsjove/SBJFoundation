// swift-tools-version: 6.4
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJFileResources",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [.library(name: "SBJFileResources", targets: ["SBJFileResources"])],
	dependencies: [
		.package(path: "../SBJLocalization")
	],
	targets: [
		.target(
			name: "SBJFileResources",
			dependencies: [
				.product(name: "SBJLocalization", package: "SBJLocalization")
			],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJFileResourcesTests",
			dependencies: [
				"SBJFileResources",
			],
			swiftSettings: foundationSwiftSettings
		)
	]
)
