// swift-tools-version: 6.4
import CompilerPluginSupport
import PackageDescription

let foundationSwiftSettings: [SwiftSetting] = [
	.swiftLanguageMode(.v6),
	.enableUpcomingFeature("ApproachableConcurrency"),
	.defaultIsolation(nil),
]

let package = Package(
	name: "SBJStructure",
	platforms: [
		.iOS(.v17),
		.macOS(.v14),
		.macCatalyst(.v17),
		.watchOS(.v10),
		.visionOS(.v1),
		.tvOS(.v17),
	],
	products: [
		.library(name: "SBJStructure", targets: ["SBJStructure"]),
		.library(name: "SBJStructureMacroSupport", targets: ["SBJStructureMacroSupport"]),
	],
	dependencies: [
		.package(path: "../SBJLocalization"),
		.package(url: "https://github.com/swiftlang/swift-syntax.git", exact: "604.0.0-prerelease-2026-06-05"),
	],
	targets: [
		.target(
			name: "SBJStructureMacroSupport",
			dependencies: [
				.product(name: "SwiftDiagnostics", package: "swift-syntax"),
				.product(name: "SwiftSyntax", package: "swift-syntax"),
				.product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
				.product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
			],
			swiftSettings: foundationSwiftSettings
		),
		.macro(
			name: "SBJStructureMacros",
			dependencies: [
				"SBJStructureMacroSupport",
				.product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
				.product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
			],
			swiftSettings: foundationSwiftSettings
		),
		.target(
			name: "SBJStructure",
			dependencies: [
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				"SBJStructureMacros"
			],
			swiftSettings: foundationSwiftSettings
		),
		.testTarget(
			name: "SBJStructureTests",
			dependencies: [
				"SBJStructure",
				.product(name: "SBJLocalization", package: "SBJLocalization"),
				"SBJStructureMacros",
				"SBJStructureMacroSupport",
				.product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
			],
			swiftSettings: foundationSwiftSettings
		),
	]
)
