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
        traversalOptions: SBJTraversalOptions = .editor,
        options: SBJEditorOptions = .init(),
        isolation: SBJStructuralIsolation<Value> = .valueSemantic
    ) {
        self._value = value
        self.documentID = documentID
        self.options = options
        self.traversalOptions = traversalOptions
        self.presentationModel = presentationModel
        self.registry = registry
        self.isolation = isolation
        self._baseline = State(initialValue: nil)
    }

    /// Project only the exposed nodes; closed branches never construct child
    /// descriptors or SwiftUI views. The host owns the scrolling container.
    private func editorRows(originalValue: Value) -> [SBJEditorTraversalNode] {
        SBJEditorPerformanceDiagnostics.measure("Editor Row Projection") {
            sbjEditorRows(
                roots: SBJEditorValueTraversal.rootNodes(
                    binding: $value, originalValue: originalValue, registry: registry,
                    context: .root.withBranch(.init(traversalOptions: traversalOptions))
                ),
                presentationModel: presentationModel
            )
        }
    }

    public var body: some View {
        Group {
            if let baseline, baseline.documentID == documentID {
                switch baseline.result {
                case .failure(let error):
                    Text(error.localizedDescription).foregroundStyle(.red)
                case .success(let originalValue):
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(editorRows(originalValue: originalValue)) { row in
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
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(presentationModel)
        .onChange(of: documentID, initial: true) { _, _ in
            if let baseline, baseline.documentID == documentID { return }
            baseline = SBJEditorBaseline(documentID: documentID, value: value, isolation: isolation)
        }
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
    private let documentID: String?
    @State private var presentationModel = SBJEditorPresentationModel()

    public init(
        value: Binding<Value>,
        registry: SBJEditorRegistry = .init(),
        traversalOptions: SBJTraversalOptions = .editor,
        options: SBJEditorOptions = .init(),
        documentID: String? = nil,
        isolation: SBJStructuralIsolation<Value>
    ) {
        self._value = value
        self.registry = registry
        self.options = options
        self.traversalOptions = traversalOptions
        self.isolation = isolation
        self.documentID = documentID
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SBJEditorSearchView(value: value, presentationModel: presentationModel, registry: registry, traversalOptions: traversalOptions)
            SBJEditorScrollView(presentationModel: presentationModel) {
                SBJEditorView(value: $value, presentationModel: presentationModel, registry: registry, documentID: documentID, traversalOptions: traversalOptions, options: options, isolation: isolation)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#endif
