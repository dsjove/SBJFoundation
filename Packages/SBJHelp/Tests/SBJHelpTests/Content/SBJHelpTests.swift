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

	func testStandaloneFragmentReceivesSharedDocumentEnvelope() throws {
		let leaf = SBJBundledContentReference.help("Embedded Leaf", bundle: .module)
		let renderer = SBJHelpTemplateRenderer(configuration: .testFixture())
		let source = try XCTUnwrap(renderer.renderedSource(for: leaf, substitutions: ["TITLE": "A & B <Help>"]))
		XCTAssertTrue(source.hasPrefix("<!doctype html>"))
		XCTAssertTrue(source.contains("<title>A &amp; B &lt;Help&gt;</title>"))
		XCTAssertTrue(source.contains("name=\"viewport\""))
		XCTAssertTrue(source.contains("<style>"))
		XCTAssertTrue(source.contains(".sbj-nomenclature"))
		XCTAssertTrue(source.contains("<p>leaf content</p>"))
		XCTAssertEqual(source.components(separatedBy: "<html>").count, 2)
		XCTAssertEqual(source.components(separatedBy: "<style>").count, 2)
	}

	func testStandaloneFragmentWrapsOnlyAfterRecursiveEmbedding() throws {
		let child = SBJBundledContentReference.help("Embedded Child", bundle: .module)
		let leaf = SBJBundledContentReference.help("Embedded Leaf", bundle: .module)
		var configuration = SBJHelpConfiguration.testFixture()
		configuration.embeddedAssets = ["CHILD_LEAF": leaf]
		let source = try XCTUnwrap(SBJHelpTemplateRenderer(configuration: configuration)
			.renderedSource(for: child, substitutions: ["STYLE_SHEET": "body { color: red; }"]))
		XCTAssertTrue(source.contains("<section><p>leaf content</p>"))
		XCTAssertTrue(source.contains("<style>body { color: red; }</style>"))
		XCTAssertEqual(source.components(separatedBy: "<html>").count, 2)
		XCTAssertEqual(source.components(separatedBy: "<style>").count, 2)
	}

	func testCompleteDocumentKeepsAuthoredEnvelopeAndEmbeddedFragmentInheritsStyle() throws {
		let parent = SBJBundledContentReference.help("Embedding Fixture", bundle: .module)
		let leaf = SBJBundledContentReference.help("Embedded Leaf", bundle: .module)
		var configuration = SBJHelpConfiguration.testFixture()
		configuration.embeddedAssets = ["SBJ_STRUCTURE_EDITOR_SEARCH_HELP": leaf]
		let source = try XCTUnwrap(SBJHelpTemplateRenderer(configuration: configuration)
			.renderedSource(for: parent, substitutions: [:]))
		XCTAssertTrue(source.hasPrefix("<!-- authored document -->"))
		XCTAssertTrue(source.contains("<div id=\"embedded\"><p>leaf content</p>"))
		XCTAssertTrue(source.contains(".sbj-nomenclature"))
		XCTAssertEqual(source.components(separatedBy: "<html>").count, 2)
		XCTAssertEqual(source.components(separatedBy: "<style>").count, 2)
		XCTAssertFalse(source.contains("STYLE_SHEET"))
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
