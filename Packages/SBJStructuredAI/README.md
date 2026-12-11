# SBJStructuredAI

Give a Swift application a conversational interface to its structured documents. A user can ask a question using familiar language, inspect the meaning of a property, navigate collections, request a domain calculation or propose a change without learning the application's property names or editing interface.

SBJStructuredAI connects an AI language model to an annotated [SBJStructure](../SBJStructure/README.md) model. It is **not a document chatbot that simply sends a serialized document to an LLM**. It separates language interpretation from deterministic access to the application's data. The model understands the request; Swift locates the actual field, obtains the current value, validates proposed edits, and calls the application to persist an approved change.

## Architectural contract

The normative [Design principles](Documentation/DesignPrinciples.md) define the separation of language interpretation, deterministic orchestration and domain behavior. The [Architectural conformance audit](Documentation/ArchitecturalConformance.md) documents the implementation boundaries and remaining verification requirements.

## How it works

```mermaid
flowchart TD
    U[User expression] --> R[Reasoning strategy]
    D[SBJStructure declarations and metadata] --> M[Semantic matching]
    M --> R
    D --> E[Structural representation]
    E --> R
    L[Language model] <--> R
    R --> X[Deterministic resolution and execution]
    S[Current document snapshot] --> X
    S --> N[Runtime member identity matching]
    N --> R
    X --> A[Answer and evidence]
    X --> P[Validated change proposal]
    P --> Q[User approval]
    Q --> H[Host persistence]
```

For example, a recipe document may call its serving count `Servings`. A person asks “How many portions does this make?” The model can recognize the relationship between *portions* and *servings*, even without a declared alias. The library reads the actual value. If the person asks to change it, a validated proposal is presented for approval rather than immediately saving generated data.

The application owns the domain, personality, conversational policy, document lifecycle and persistence. Reusable business calculations belong in the structured model when they are also needed by the editor or other application consumers; nomenclature documents their meaning. The assistant does not independently implement the application's rules. Prefer computed properties (including writable computed properties) for parameterless derived information and state assignments. Guided reasoning can additionally discover nomenclature-defined structural methods and invoke explicitly authorized calculations or prepare reviewed domain changes. The library owns structural discovery, deterministic execution, conversation orchestration and reusable presentation. The language model remains responsible for interpreting human meaning, which can be wrong even when execution is correct. Guided reasoning ranks declared and realized semantic addresses together; discovered keys have the same semantic standing as declared keys. Realized addresses are request-local and must be resolved against the current snapshot. Concrete and historical addresses are selectable candidates, not inferred bindings. The model selects an operation, address and response mode; the host validates and resolves that selection. It retains bounded conversation history for references while excluding generated purposes, earlier retrieved values and answers from ordinary fresh-read synthesis. Host execution results and generated explanations are separate; detailed evidence is visible in diagnostics and exports. The application can also permit path-independent responses without a document lookup.

## Getting started

Add the package alongside its sibling `SBJStructure` and `SBJLocalization` packages. The manifest requires Swift 6.4. Native inference requires Foundation Models and supported OS 27 hardware/runtime; the package can also be built for older deployment targets, including Intel distributions where the assistant is disabled. See [Integration](Documentation/PublicInterfaces.md) for availability and external providers.

From a main-actor host, supply a **live snapshot closure** returning an optional `SBJAssistantDocument<Root>`. Here `currentDocument` represents the application's current snapshot, not a constant captured when opening the assistant.

```swift
import SBJStructuredAI

let assistant = try await SBJAIAvailability.makeAssistant(
    snapshot: { currentDocument },
    configuration: .init(
        domainInstructions: "The business domain is recipe management.",
        documentName: "Recipe"
    )
)
assistant?.prewarm()
```

This uses the default system-language-model selection and is read-only because no persistence callback is supplied. Present the returned assistant using `SBJAssistantView(assistant:options:)` or your own UI. Supply application lifecycle events and a current document identity/revision as described in the integration guide.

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

- [Integration and public interfaces](Documentation/PublicInterfaces.md): factories, configuration, lifecycle, presentation, model availability and persistence.
- [Semantic methods](Documentation/SemanticMethods.md): parameterized calculations, method nomenclature, authorization, preview and reviewed operations.
- [Strategies and architecture](Documentation/Architecture.md): reasoning, structural representation, tool execution and conversation.
- [Semantic matching](Documentation/SemanticRetrieval.md): lexical and embedding-assisted retrieval, ranking and custom implementations.
- [Context and diagnostics](Documentation/AdaptiveContext.md): large documents, context budgets, inspection and troubleshooting.
- [Evaluation](Documentation/Evaluation.md): deterministic tests, live comparisons and interpreting measurements.
- [API reference](Documentation/APIReference.md): source-linked public interfaces.

- [Production readiness and migration](Documentation/ProductionReadiness.md): API boundaries, integration migration and remaining release risks.

## Validation

Open the package in Xcode with its sibling dependencies and run the shared test plan. Ordinary tests exercise structural resolution, encodings, transactions and scripted reasoning without requiring a live language model. Live inference benchmarks are opt-in; see the evaluation guide. A successful test run does not establish that a language model will correctly interpret every expression.
