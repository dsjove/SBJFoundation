// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJLayout",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(
			name: "SBJLayout",
			targets: ["SBJLayout"]
		),
	],
	dependencies: [
		.package(path: "../SBJLocalization"),
		.package(path: "../SBJFileResources"),
		.package(path: "../SBJStructure"),
		.package(path: "../SBJUIVocabulary"),
	],
	targets: [
		.target(
			name: "SBJLayout",
			dependencies: [
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJFileResources", package: "SBJFileResources"),
				.product(name: "SBJStructure", package: "SBJStructure"),
				.product(name: "SBJUIVocabulary", package: "SBJUIVocabulary"),
			],
			resources: [.process("Resources")],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJLayoutTests",
			dependencies: [
				"SBJLayout",
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJStructure", package: "SBJStructure"),
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
