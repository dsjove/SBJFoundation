import UniformTypeIdentifiers
import XCTest
import SBJFileResources
@testable import SBJHelp

#if !os(watchOS)

final class SBJHelpTests: XCTestCase {
	func testEmbeddedFrameworkHelpIsExpandedInsideApplicationHelp() throws {
		let parent = SBJBundledContentReference.help("Embedding Fixture", bundle: .module)
		let source = try XCTUnwrap(SBJHelpTemplateRenderer(configuration: .standard).renderedSource(for: parent, substitutions: [:]))
		XCTAssertFalse(source.contains("UI_help\\"))
		XCTAssertTrue(source.contains("data:image/png;base64"))
		XCTAssertTrue(source.contains("class='help-icon'"))
	}


	func testRecursiveEmbeddingPreservesTokenBoundariesAndCallerOverrides() throws {
		let parent = SBJBundledContentReference.help("Embedding Fixture", bundle: .module)
		let child = SBJBundledContentReference.help("Embedded Child", bundle: .module)
		let leaf = SBJBundledContentReference.help("Embedded Leaf", bundle: .module)
		var configuration = SBJHelpConfiguration.testFixture()
		configuration.embeddedAssets = [
			"SBJ_STRUCTURE_EDITOR_SEARCH_HELP": child,
			"CHILD_LEAF": leaf,
			"PARENT_CYCLE": parent,
			"LEAF": parent,
		]
		let renderer = SBJHelpTemplateRenderer(configuration: configuration)
		let source = try XCTUnwrap(renderer.renderedSource(for: parent, substitutions: [:]))
		XCTAssertTrue(source.contains("leaf content"))
		XCTAssertTrue(source.contains("PARENT_CYCLE"))
		XCTAssertTrue(source.contains("UNRELATED_LEAF"))
		XCTAssertFalse(source.contains("CHILD_LEAF"))
		let overridden = try XCTUnwrap(renderer.renderedSource(
			for: parent,
			substitutions: ["SBJ_STRUCTURE_EDITOR_SEARCH_HELP": "caller content"]
		))
		XCTAssertTrue(overridden.contains("caller content"))
		XCTAssertFalse(overridden.contains("leaf content"))
	}

	@available(macCatalyst 27.0, iOS 27.0, macOS 27.0, *)
	@MainActor
	func testBuiltInPresentersAreSelectedByContentType() {
		XCTAssertNotNil(SBJHelpPresenters.builtIn(for: .html))
		XCTAssertNotNil(SBJHelpPresenters.builtIn(for: .markdown))
		XCTAssertNil(SBJHelpPresenters.builtIn(for: .json))
	}

	func testBundledResourceContentTypeCanComeFromExtension() {
		let asset = SBJBundledContentReference.help("Embedding Fixture", bundle: .module)
		XCTAssertEqual(asset.contentType, .html)
		XCTAssertTrue(asset.exists)
	}


}
#endif
