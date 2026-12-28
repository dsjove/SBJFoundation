import SBJStructure
#if !os(tvOS) && !os(watchOS)
import SwiftUI
import SBJFileResources
import SBJUIVocabulary

public extension SBJBundledContentReference {
	static var structuredEditorCoreHelp: SBJBundledContentReference {
		.help("Structure Editor", resourceName: "SBJStructureEditorCore", bundle: .module)
	}
}

/// The metadata-driven editor content without search controls or a scrolling container.
///
/// The host owns layout and scrolling. Pair this with ``SBJEditorSearchView``
/// when the stock search/filter UI is desired.
public struct SBJEditorView<Value: SBJStructuralMutationNode>: View {
	@Binding private var value: Value
	private let presentationModel: SBJEditorPresentationModel
	private let registry: SBJEditorRegistry
	private let documentID: String?
	private let traversalOptions: SBJTraversalOptions
	private let options: SBJEditorOptions
	private let isolation: SBJStructuralIsolation<Value>
	private let transactionMode: SBJEditorTransactionMode
	@State private var baseline: SBJEditorBaseline<Value>?

	/// Pass a stable logical document ID when this view can switch documents
	/// without being removed from the SwiftUI hierarchy. The isolation contract supplies a detached comparison baseline.
	/// A failed snapshot prevents editing until a new document is selected.
	/// Changing the document ID resets
	/// the baseline used by changed-only presentation; ordinary edits do not.
	public init(
		value: Binding<Value>,
		presentationModel: SBJEditorPresentationModel,
		registry: SBJEditorRegistry = .init(),
		documentID: String? = nil,
		traversalOptions: SBJTraversalOptions = .all,
		options: SBJEditorOptions = .init(),
		isolation: SBJStructuralIsolation<Value> = .valueSemantic,
		transactionMode: SBJEditorTransactionMode = .direct
	) {
		self._value = value
		self.documentID = documentID
		self.options = options
		self.traversalOptions = traversalOptions
		self.presentationModel = presentationModel
		self.registry = registry
		self.isolation = isolation
		self.transactionMode = transactionMode
		self._baseline = State(initialValue: nil)
	}

	/// Edit a live graph without obtaining a writable binding to its root.
	/// Read-only structural links are discovery paths, not editable value rows.
	public init(
		liveValue: Value,
		presentationModel: SBJEditorPresentationModel,
		revision: @escaping @MainActor () -> SBJStructuralDocumentRevision?,
		registry: SBJEditorRegistry = .init(),
		traversalOptions: SBJTraversalOptions = .all,
		options: SBJEditorOptions = .init()
	) where Value: AnyObject {
		self.init(value: .constant(liveValue), presentationModel: presentationModel, registry: registry,
			traversalOptions: traversalOptions, options: options, transactionMode: .prospectiveAutomatic(revision: revision))
	}

	/// Project exposed rows. Editing may inspect closed branch descriptors
	/// for reachable writable fields, but never constructs their views.
	/// The host owns the scrolling container.
	private func editorRows(originalValue: Value?, liveAccess: SBJEditorLiveAccess?) -> [SBJEditorTraversalNode] {
		SBJEditorPerformanceDiagnostics.measure("Editor Row Projection") {
			var branch = SBJEditorBranchContext(traversalOptions: traversalOptions)
			branch.liveAccess = liveAccess
			return sbjEditorRows(
				roots: SBJEditorValueTraversal.rootNodes(
					binding: $value, originalValue: originalValue, registry: registry,
					context: .root.withBranch(branch)
				),
				presentationModel: presentationModel
			)
		}
	}

	private func rows(originalValue: Value?, liveAccess: SBJEditorLiveAccess?) -> some View {
		LazyVStack(alignment: .leading, spacing: 8) {
			ForEach(editorRows(originalValue: originalValue, liveAccess: liveAccess)) { row in
				VStack(alignment: .leading, spacing: 8) {
					if let rendered = row.renderedRow() {
						rendered.sbjEditorNavigationAnchor(for: row.context.navigationPath)
					}
					ForEach(Array(row.endDividerLevels.enumerated()), id: \.offset) { entry in
						SBJEditorGroupEnd(indentLevel: entry.element)
					}
				}
				.id(row.id)
			}
		}
	}

	private var usesLiveTransactions: Bool {
		if case .prospectiveAutomatic = transactionMode { return true }
		return false
	}

	private func refreshBaseline() {
		guard !usesLiveTransactions else { baseline = nil; return }
		if let baseline, baseline.documentID == documentID { return }
		baseline = SBJEditorBaseline(documentID: documentID, value: value, isolation: isolation)
	}

	public var body: some View {
		Group {
			switch transactionMode {
			case .prospectiveAutomatic(let revision):
				rows(originalValue: nil, liveAccess: SBJEditorLiveAccess(revision: revision))
			case .direct:
				if let baseline, baseline.documentID == documentID {
					switch baseline.result {
					case .failure(let error):
						Text(error.localizedDescription).foregroundStyle(.red)
					case .success(let originalValue):
						rows(originalValue: originalValue, liveAccess: nil)
					}
				} else {
					ProgressView()
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.environment(presentationModel)
		.onChange(of: documentID, initial: true) { _, _ in refreshBaseline() }
		.onChange(of: usesLiveTransactions) { _, _ in refreshBaseline() }
		.transaction { transaction in
			if !options.animationsEnabled {
				transaction.animation = nil
				transaction.disablesAnimations = true
			}
		}
	}
}



/// Reusable default composition for values annotated with ``SBJStructure()``.
///
/// This convenience view keeps search and editor content together and uses
/// ``SBJEditorScrollView`` so issue navigation can reveal and scroll to a field.
/// Clients that need independent placement or a custom scrolling policy should
/// use ``SBJEditorSearchView`` and ``SBJEditorView`` directly.
public struct SBJEditorCore<Value: SBJMutableStructure>: View {
	@Binding private var value: Value
	private let registry: SBJEditorRegistry
	private let traversalOptions: SBJTraversalOptions
	private let options: SBJEditorOptions
	private let isolation: SBJStructuralIsolation<Value>
	private let transactionMode: SBJEditorTransactionMode
	private let documentID: String?
	@State private var presentationModel = SBJEditorPresentationModel()

	public init(
		value: Binding<Value>,
		registry: SBJEditorRegistry = .init(),
		traversalOptions: SBJTraversalOptions = .all,
		options: SBJEditorOptions = .init(),
		documentID: String? = nil,
		isolation: SBJStructuralIsolation<Value>,
		transactionMode: SBJEditorTransactionMode = .direct
	) {
		self._value = value
		self.registry = registry
		self.options = options
		self.traversalOptions = traversalOptions
		self.isolation = isolation
		self.transactionMode = transactionMode
		self.documentID = documentID
	}

	/// Live graph editing does not require a writable root or a comparison copy.
	public init(
		liveValue: Value,
		revision: @escaping @MainActor () -> SBJStructuralDocumentRevision?,
		registry: SBJEditorRegistry = .init(),
		traversalOptions: SBJTraversalOptions = .all,
		options: SBJEditorOptions = .init()
	) where Value: AnyObject {
		self.init(value: .constant(liveValue), registry: registry, traversalOptions: traversalOptions,
			options: options, isolation: .valueSemantic, transactionMode: .prospectiveAutomatic(revision: revision))
	}

	private var isDirectEditing: Bool {
		if case .direct = transactionMode { return true }
		return false
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			SBJEditorSearchView(value: value, presentationModel: presentationModel, registry: registry, traversalOptions: traversalOptions, showsChangedFilter: isDirectEditing, includesInvariantValidation: isDirectEditing)
			SBJEditorScrollView(presentationModel: presentationModel) {
				SBJEditorView(value: $value, presentationModel: presentationModel, registry: registry, documentID: documentID, traversalOptions: traversalOptions, options: options, isolation: isolation, transactionMode: transactionMode)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

#endif
