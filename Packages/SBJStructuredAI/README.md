# SBJStructuredAI

Give a Swift application a conversational interface to its structured documents. A user can ask a question using familiar language, inspect the meaning of a property, navigate collections, request a domain calculation or propose a change without learning the application's property names or editing interface.

SBJStructuredAI connects an AI language model to an annotated [SBJStructure](../SBJStructure/README.md) model. It is **not a document chatbot that simply sends a serialized document to an LLM**. It separates language interpretation from deterministic access to the application's data. The model understands the request; Swift locates the actual field, obtains the current value, validates proposed edits, and returns approved structural content to the application.

## Architectural contract

The normative [Design principles](Documentation/DesignPrinciples.md) define the separation of language interpretation, deterministic orchestration and domain behavior.


### Automatic communication is the design

An LLM is not the sole application controller. It is the semantic participant in an automatically coordinated conversation with a deterministic, traditional software actor. The reasoning strategy connects them. The actor supplies instructions, structural nomenclature, authoritative facts and results, optional relevance hints, typed errors and correction feedback; the LLM determines human intent and decides what to ask or request next. The actor enforces resource budgets, retry limits and termination conditions. It may reject an invalid request and provide precise feedback, but it never invents a different intended operation. This communication—not a single prompt, a statistical selection or unrestricted tool access—is integral to the architecture. It lets a bounded model use application knowledge and domain invariants without having to contain that knowledge itself.

The human remains the authority for approving every AI-requested mutation. The actor prepares and validates an isolated candidate, exposes actual structural differences (including dependent values), and commits only after human confirmation and revalidation. No model-generated description substitutes for an authoritative result.

### Observe and evaluate the conversation

The local **Communication audit** retains each submitted turn, including successful reads and completed edits. Review the human expression, provider and framework build, instructions, prompts, hints, structured requests, feedback, actual evidence, resource limits, review and commit outcomes. Expand individual turns in Assistant diagnostics or explicitly share the conversation and retained audit. These are host-visible records, not private model reasoning or guaranteed complete provider transcripts. The journal is session-local, scoped to the current document, and is not input to the model; export before reset or closing the assistant. Raw prompts and values may be sensitive.

See [Communication and auditing](Documentation/CommunicationAudit.md) for the responsibility contract, record coverage, limitations and comparative evaluation workflow.

## How it works

```mermaid
flowchart TD
    U[User expression] --> R[Reasoning strategy]
    D[SBJStructure declarations and metadata] --> M[Semantic matching]
    M --> R
    D --> E[Structural representation]
    E --> R
    L[Language model: semantic requests] <--> R
    R <-->|Structured requests and actor feedback| X[Deterministic resolution and execution]
    S[Current document snapshot] --> X
    S --> N[Runtime member identity matching]
    N --> R
    X --> A[Answer and evidence]
    X --> P[Validated change proposal]
    P --> Q[User approval]
    Q --> H[Host content commit]
    R -.-> J[Local communication audit]
    X -.-> J
    Q -.-> J
    H -.-> J
```

For example, a recipe document may call its serving count `Servings`. A person asks “How many portions does this make?” The model can recognize the relationship between *portions* and *servings*, even without a declared alias. The library reads the actual value. If the person asks to change it, a validated proposal is presented for approval rather than immediately saving generated data.

The application owns the domain, personality, conversational policy, document lifecycle and persistence. Reusable business calculations belong in the structured model when they are also needed by the editor or other application consumers; nomenclature documents their meaning. The assistant does not independently implement the application's rules. Prefer computed properties (including writable computed properties) for parameterless derived information and state assignments. Guided reasoning can additionally discover nomenclature-defined structural methods and invoke explicitly authorized calculations or prepare reviewed domain changes. The library owns structural discovery, deterministic execution, conversation orchestration and reusable presentation. The language model remains responsible for interpreting human meaning, which can be wrong even when execution is correct. Guided reasoning ranks declared and realized semantic addresses together; discovered keys have the same semantic standing as declared keys. Realized addresses are request-local and must be resolved against the current snapshot. Concrete and historical addresses are selectable candidates, not inferred bindings. The model selects an operation, address and response mode; the host validates and resolves that selection. It retains bounded conversation history for references while excluding generated purposes, earlier retrieved values and answers from ordinary fresh-read synthesis. Host execution results and generated explanations are separate; detailed evidence is visible in diagnostics and exports. The application can also permit path-independent responses without a document lookup.

## Getting started

Add the package alongside its sibling `SBJStructure` and `SBJLocalization` packages or add the umbrella package SBJFoundation. The manifest requires Swift 6.4. Native inference requires Foundation Models and supported OS 27 hardware/runtime; the package can also be built for older deployment targets, including Intel distributions where native inference is unavailable. See [Integration](Documentation/PublicInterfaces.md) for availability and external providers.

From a main-actor host, supply a **live snapshot closure** returning an optional `SBJAssistantDocument<Root>`. Here `currentDocument` represents the application's current snapshot, not a constant captured when opening the assistant. Each document supplies an explicit `SBJStructuralIsolation` contract; use `.valueSemantic` only for audited value-semantic models.

```swift
import SBJStructuredAI

let assistant = try await SBJAIAvailability.makeAssistant(
    document: .readOnly(read: { currentDocument }),
    configuration: .init(
        domainInstructions: "The business domain is recipe management.",
        documentName: "Recipe"
    )
)
assistant?.prewarm()
```

This uses the default system-language-model selection and is explicitly read-only. Present the returned assistant using `SBJAssistantView(assistant:options:)` or your own UI. Supply application lifecycle events and a current document identity/revision as described in the integration guide.

## Choose strategies independently

| Choice | What it controls | Default |
| --- | --- | --- |
| Model | The language model that interprets and generates text | Apple system model (lazy preparation) |
| Reasoning | Who plans the steps: model tool calls or host-orchestrated interpretation | `.autonomousTools` |
| Semantic matching | How relevant structural declarations are ranked | Standard hybrid, lexical fallback |
| Structural encoding | How the document shape and read results are represented | Compact JSON Schema |
| Traversal | Which structural declarations are exposed | `.all` |
| Method authorization | Which semantic methods may be executed, and in which mode | Deny all |

A useful configuration for evaluating bounded local models is guided reasoning with lexical matching:

```swift
let configuration = SBJAIConfiguration(
    domainInstructions: """
        The business domain is recipe management.
        Respond naturally to general conversation.
        Answer questions within the application domain.
        """,
    documentName: "Recipe",
    reasoning: .init(
        strategy: .guided,
        semanticMatching: SBJAILexicalSemanticMatching()
    )
)
```

This is an example, not a claim that any strategy is universally most accurate. See [Strategies and architecture](Documentation/Architecture.md) for the tradeoffs. All strategies use the same structural and transaction boundary. A different model or encoder does not give the model permission to write directly to the document.

## Documentation

- [Implementation adherence review](Documentation/AdherenceReview.md): responsibility boundaries, workflow instructions and known implementation gaps.
- [Integration and public interfaces](Documentation/PublicInterfaces.md): factories, configuration, lifecycle, presentation, model availability and persistence.
- [External commands](Documentation/ExternalCommands.md): host-owned equipment resolution, command review, dispatch and acknowledgment.
- [Semantic methods](Documentation/SemanticMethods.md): parameterized calculations, method nomenclature, authorization, preview and reviewed operations.
- [Strategies and architecture](Documentation/Architecture.md): reasoning, structural representation, tool execution and conversation.
- [Semantic matching](Documentation/SemanticRetrieval.md): lexical and embedding-assisted retrieval, ranking and custom implementations.
- [Communication and auditing](Documentation/CommunicationAudit.md): automatic interaction, authority, complete-turn diagnostics and evaluation.
- [Context and diagnostics](Documentation/AdaptiveContext.md): large documents, context budgets, inspection and troubleshooting.
- [Evaluation](Documentation/Evaluation.md): deterministic tests, live comparisons and interpreting measurements.
- [API reference](Documentation/APIReference.md): source-linked public interfaces.


## Playgrounds

Open `Package.swift` directly in Xcode and expand the `SBJStructuredAIPlaygrounds` target. It is a separate development target, not a library product. Both examples reuse `SBJStructureSampleModel` from the sibling package, just like the recipe tests.

- `RecipePlayground.swift`: run `#Playground` in the canvas to inspect the sample document, key paths and assembled model instructions without inference.
- `RecipeAssistantPreview.swift`: select the **Recipe Assistant** SwiftUI preview on macOS to interact with the guided system-model assistant. Try “How many servings does this make?”, “Change the servings to 8”, or “Set the total preparation and cooking time to zero.” Approve or reject changes and inspect the retained communication audit. Approved changes update a revision-checked, in-memory document only; restarting the preview restores the sample.

The examples are Debug-only. The interactive preview requires a supported native model runtime; the structural playground does not. No separate playground workspace is needed.

## Validation

Open the package in Xcode with its sibling dependencies and run the shared test plan. Ordinary tests exercise structural resolution, encodings, transactions and scripted reasoning without requiring a live language model. Live inference benchmarks are opt-in; see the evaluation guide. A successful test run does not establish that a language model will correctly interpret every expression.
