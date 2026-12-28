// swift-tools-version: 6.4
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJStructuredAI",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(name: "SBJStructuredAI", targets: ["SBJStructuredAI"]),
		.library(name: "SBJStructuredAIPlaygrounds", targets: ["SBJStructuredAIPlaygrounds"]),
	],
	dependencies: [
		.package(path: "../SBJLocalization"),
		.package(path: "../SBJFileResources"),
		.package(path: "../SBJHelp"),
		.package(path: "../SBJStructure"),
		.package(path: "../SBJStructuredSemantics"),
		.package(path: "../SBJUIVocabulary"),
		// Disabled: coreai-models requires iOS/macOS 27 deployment targets.
		// Revisit SwiftPM compatibility and pin a reviewed revision before enabling.
		// .package(url: "https://github.com/apple/coreai-models.git", branch: "main"),
	],
	targets: [
		.target(
			name: "SBJStructuredAI",
			dependencies: [
				.product(name: "SBJUIVocabulary", package: "SBJUIVocabulary",
					condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .visionOS])),
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJHelp", package: "SBJHelp"),
				.product(name: "SBJFileResources", package: "SBJFileResources"),
				.product(name: "SBJStructure", package: "SBJStructure"),
				.product(name: "SBJStructuredSemantics", package: "SBJStructuredSemantics"),
				// .product(name: "CoreAILM", package: "coreai-models", condition: .when(platforms: [.iOS, .macOS])),
			],
			resources: [.process("Resources")],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "SBJStructuredAIPlaygrounds",
			dependencies: [
				"SBJStructuredAI",
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJStructure", package: "SBJStructure"),
				.product(name: "SBJStructuredSemantics", package: "SBJStructuredSemantics"),
			],
			path: "Playgrounds",
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJStructuredAITests",
			dependencies: [
				"SBJStructuredAI",
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				.product(name: "SBJStructure", package: "SBJStructure"),
				.product(name: "SBJStructuredSemantics", package: "SBJStructuredSemantics"),
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
