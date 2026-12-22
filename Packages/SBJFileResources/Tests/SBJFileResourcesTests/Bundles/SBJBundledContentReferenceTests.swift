import UniformTypeIdentifiers
import XCTest
@testable import SBJFileResources

#if !os(watchOS)
final class SBJBundledContentReferenceTests: XCTestCase {
	@available(macCatalyst 27.0, iOS 27.0, macOS 27.0, *)
	func testExplicitContentTypeOverridesAssetCatalogIdentifier() {
		let resolved = SBJBundledContentReference.resolvedContentType(
			override: .markdown,
			assetTypeIdentifier: UTType.html.identifier
		)
		XCTAssertEqual(resolved, .markdown)
	}

	func testAssetCatalogIdentifierResolvesContentType() {
		let resolved = SBJBundledContentReference.resolvedContentType(
			override: nil,
			assetTypeIdentifier: UTType.html.identifier
		)
		XCTAssertEqual(resolved, .html)
	}

	func testBundleResourceNameDefaultsToSanitizedDisplayName() {
		let asset = SBJBundledContentReference(
			displayName: "Recipe Details",
			subdirectory: "help"
		)
		XCTAssertEqual(asset.fullName, "help/RecipeDetails")
	}

	@available(macCatalyst 27.0, iOS 27.0, macOS 27.0, *)
	func testExplicitDataAssetContentTypeOverride() {
		let asset = SBJBundledContentReference(displayName: "Recipe Details", dataAsset: "help/RecipeDetails", contentType: .markdown)
		XCTAssertEqual(asset.contentTypeOverride, .markdown)
	}
}
#endif
