// swift-tools-version: 6.4
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJImaging",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [.library(name: "SBJImaging", targets: ["SBJImaging"])],
	dependencies: [
		.package(path: "../SBJCamera"),
		.package(path: "../SBJLocation"),
		.package(path: "../SBJLocalization"),
		.package(path: "../SBJFileResources"),
		.package(path: "../SBJStructure"),
		.package(path: "../SBJDocuments"),
		.package(path: "../SBJUIVocabulary"),
		.package(path: "../SBJHelp"),
		.package(path: "../SBJTags"),
	],
	targets: [
		.target(
			name: "SBJImaging",
			dependencies: [
				.product(name: "SBJCamera", package: "SBJCamera"),
				.product(name: "SBJLocation", package: "SBJLocation"),
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJFileResources", package: "SBJFileResources"),
				.product(name: "SBJStructure", package: "SBJStructure"),
				.product(name: "SBJDocuments", package: "SBJDocuments"),
				.product(name: "SBJUIVocabulary", package: "SBJUIVocabulary"),
				.product(name: "SBJHelp", package: "SBJHelp"),
				.product(name: "SBJTags", package: "SBJTags"),
			],
			resources: [.process("Resources")],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJImagingTests",
			dependencies: [
				"SBJImaging",
				.product(name: "SBJFileResources", package: "SBJFileResources"),
				.product(name: "SBJStructure", package: "SBJStructure"),
				.product(name: "SBJUIVocabulary", package: "SBJUIVocabulary"),
				.product(name: "SBJTags", package: "SBJTags"),
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
