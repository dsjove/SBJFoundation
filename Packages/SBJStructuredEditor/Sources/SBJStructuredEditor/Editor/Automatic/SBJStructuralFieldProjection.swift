import SBJStructure
#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// Apply editor presentation policy after canonical semantic visibility.
@MainActor
enum SBJStructuralFieldProjection {
	static func fields<Root: SBJMutableStructure>(of type: Root.Type, traversalOptions: SBJTraversalOptions = .editor) -> [SBJEditorPropertyDescriptor<Root>] {
		let visitor = SBJStructuralFieldCollector<Root>()
		let options = traversalOptions.union(.editorPresentation)
		for property in type.sbjProperties.filter({ options.includes($0) }) {
			property.visitTypedProperty(with: visitor)
		}
		return visitor.descriptors
	}
}

@MainActor
private final class SBJStructuralFieldCollector<Root: SBJMutableStructure>: @preconcurrency SBJTypedPropertyVisitor {
	private(set) var descriptors: [SBJEditorPropertyDescriptor<Root>] = []

	func visit<Value>(_ keyPath: KeyPath<Root, Value>, metadata: SBJPropertyMetadata<Root>) {
		let disclosure: SBJPresentationDisclosureMode = metadata.hints.compactMap { hint in
			guard case .fieldPresentation(let value) = hint else { return nil }
			return value.autoExpand ? .autoOpen : .closed
		}.first ?? .closed
		descriptors.append(.init(metadata: metadata, keyPath: keyPath, disclosureMode: disclosure))
	}
}
#endif
