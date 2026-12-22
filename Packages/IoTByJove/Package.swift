// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "IoTByJove",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(name: "IoTByJove", targets: ["IoTByJove"]),
		.library(name: "IoTVendors", targets: ["IoTVendors"]),
		.library(name: "IoTFacilities", targets: ["IoTFacilities"]),
		.library(name: "IoTAI", targets: ["IoTAI"])
	],
	dependencies: [
		.package(path: "../SBJLocalization"),
		.package(path: "../SBJStructure"),
		.package(path: "../SBJGauge"),
		.package(path: "../SBJStructuredAI"),
		.package(path: "../SBJStructuredSemantics"),
		.package(url: "https://github.com/swiftlang/swift-syntax.git", exact: "604.0.0-prerelease-2026-06-05"),
		.package(
			url: "https://github.com/apple/swift-collections.git",
			.upToNextMinor(from: "1.0.4")
		)
	],
	targets: [
		.macro(
			name: "IoTByJovePlugin",
			dependencies: [
				.product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
				.product(name: "SwiftSyntax", package: "swift-syntax"),
				.product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
				.product(name: "SwiftSyntaxMacros", package: "swift-syntax")
			],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "IoTByJove",
			dependencies: [
				"IoTByJovePlugin",
				"SBJLocalization",
				"SBJStructure",
				.product(name: "Collections", package: "swift-collections")
			],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "IoTFacilities",
			dependencies: ["IoTByJove", "IoTVendors", "SBJLocalization", "SBJStructure", "SBJGauge", "IoTByJovePlugin"],
			resources: [.process("Resources")],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "IoTVendors",
			dependencies: ["IoTByJove", "SBJLocalization", "SBJStructure"],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "IoTAI",
			dependencies: [
				"IoTByJove", "IoTVendors", "IoTFacilities", "SBJLocalization", "SBJStructure",
				.product(
					name: "SBJStructuredAI",
					package: "SBJStructuredAI",
					condition: .when(platforms: [.iOS, .macOS, .macCatalyst, .visionOS])
				)
			],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "IoTAITests",
			dependencies: [
				"IoTAI", "IoTFacilities", "IoTByJove", "IoTVendors", "SBJStructure", "SBJLocalization",
				.product(name: "SBJStructuredSemantics", package: "SBJStructuredSemantics")
			],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "IoTByJoveMacrosTests",
			dependencies: ["IoTByJove"],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "IoTFacilitiesTests",
			dependencies: ["IoTByJove", "IoTVendors", "IoTFacilities", "SBJLocalization", "SBJStructure"],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "IoTVendorsTests",
			dependencies: ["IoTByJove", "IoTVendors", "SBJLocalization", "SBJStructure"],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "IoTByJoveTests",
			dependencies: ["IoTByJove", "SBJLocalization", "SBJStructure"],
			swiftSettings: foundationSwiftSettings
		),
	]
)
