# SBJStructuredAI
See [Fixed native tool protocol](Documentation/NativeToolProtocol.md) for the current data-boundary decision.

**Add a natural-language interface to a structured Swift application.**

SBJStructuredAI is a drop-in integration layer for applications built with SBJStructure. It enables a language model to converse with the user, understand the application's domain, discover information and request supported operations against the application's existing data model. An optional SwiftUI chat interface provides a ready-made interaction surface; applications can also use the core assistant with their own presentation.

The goal is not to build a separate AI version of an application. It is to give a new interface to the application that already exists, using the same authoritative data definition, semantic relationships, validation and business rules as its conventional interfaces.

## Development status — mutation design review

Native resolve, describe and read have demonstrated end-to-end functionality on Apple hardware, including nested member reads and dictionary discovery. The detached and prospective transaction routes exist; their native mutation representation requires replacement and on-device acceptance. This is not a production reliability claim. See [Development status and TODOs](Documentation/DevelopmentStatus.md) for the checkpoint, outstanding validation and mutation direction.

## One definition, multiple interfaces

An application defines its information using SBJStructure and describes its meaning using SBJLocalization. The same declarations can drive human-readable reports, generated editors and deterministic semantic access. SBJStructuredAI adds natural-language interaction through SBJStructuredSemantics, without requiring a second, manually maintained AI schema or a bespoke tool for every property.

For example, a role-playing character application already defines its character, abilities, possessions and combat information. An assistant can use the model's existing knowledge of role-playing games together with the application's vocabulary and declared semantics. The user can ask ordinary domain questions without knowing the underlying property names or choosing a knowledge source. When a question requires actual character information or a supported operation, the assistant uses the authoritative Information Source rather than inventing a value or claiming a change occurred.

The conversational model interprets language and synthesizes responses. Deterministic software resolves semantic addresses, supplies declared and current information, validates operations and enforces host capabilities. The application retains responsibility for authorization, document identity, isolation, validation and persistence. This separation constrains hallucination at the application boundary; it does not guarantee that every model interpretation or explanation is correct.

## Drop-in integration

For an existing structured application, the integration is centered on a small public API:

1. **Prepare the data model.** Reuse SBJStructure declarations and SBJLocalization nomenclature, including shared type-level meaning and contextual aliases. Improve the authoritative model where its domain vocabulary or constraints are incomplete.
2. **Connect the Information Source.** Supply a type-only host for static knowledge, or a live host that provides the current document and revision. Enable editing, methods and external commands only where the application can enforce their respective contracts.
3. **Configure the assistant.** Supply application-specific domain guidance and conversational identity. The default configuration selects the system model and manages knowledge disclosure, communication and encoding without requiring the application to configure each mechanism individually.
4. **Present the assistant.** Use the reusable SwiftUI conversation view, compose the public presentation components, or connect the core assistant to a custom interface. Retain the session and synchronize it with application document changes.

A declaration-only integration can begin without exposing any live document or execution capability:

```swift
let assistant = SBJAssistant(
    host: SBJAIHost(type: Character.self),
    configuration: .init(
        domainInstructions: "The business domain is Role Playing Game."
    )
)
```

This example illustrates the integration surface, assuming `Character` is the application's structured type and the required modules are imported. A complete application integration also manages model availability and the assistant lifecycle. A live read-only host supplies document access; mutation authority uses either the default isolated structural transaction or an explicitly selected prospective single-property route. See [Public integration](Documentation/PublicInterfaces.md) for the complete integration patterns.

### Conversation and presentation

The optional SwiftUI presentation includes text conversation, dictation, speech output, provisional streaming responses, candidate review, feedback, sharing and audit inspection. It can be embedded in an existing interface or composed from reusable components. The core assistant is independent of SwiftUI and can support an application-owned presentation. Conversational tone, persona, domain guidance and the choice of UI remain application decisions.

### Local-first, provider-independent

Apple's on-device model is the primary design and live acceptance target. Local inference avoids making a cloud inference service or network connectivity a prerequisite on supported hardware, and keeps model interaction local in that configuration. It does not eliminate hallucination or guarantee performance. Limited model resources make efficient disclosure, tool communication and context management fundamental design concerns.

Provider-independent contracts allow the framework to adapt to other models without changing the application's semantic definition. Provider-native capabilities are used when appropriate, while unavailable or unsupported configurations are reported explicitly. Other providers have not completed the current live acceptance program; their privacy, performance and availability characteristics must be evaluated separately.

## Current acceptance scope

The package defaults expose resolution and description, with live member selection when a document is connected. Current value reads and writes are deliberately not exposed by default while resolution is being evaluated. For the Apple on-device LLM and large SBJStructure target use case, the default initial disclosure is a vocabulary-style DataDefinition; other disclosure policies are supported. See [Testing](Documentation/Testing.md) for acceptance cases and [Public API](Documentation/PublicInterfaces.md) for configuration.

## When to use it

Use this when an annotated application needs natural-language access across a growing domain, with shared terminology and evidence instead of a separate tool for each feature. For a few known commands, explicit tools may be simpler. Runtime retrieval and mutation require separate acceptance.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJStructuredAI`, `SBJStructuredAIPlaygrounds`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

Executable instruction text and literal protocol definitions remain in their owning source files. These documents describe responsibilities, contracts and supported behavior rather than maintaining duplicate copies of the instructions.

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations.
- [CommunicationLanguage.md](Documentation/CommunicationLanguage.md) — Model-facing structured communication and representations.
- [DocumentTransactions.md](Documentation/DocumentTransactions.md) — AI integration with detached review, prospective assignment and external effects.
- [MutationDirection.md](Documentation/MutationDirection.md) — Normative mutation design and staged acceptance.
- [SemanticInteractionDesign.md](Documentation/SemanticInteractionDesign.md) — Semantic evidence and evaluation policy.
- [NativeToolProtocol.md](Documentation/NativeToolProtocol.md) — Native communication boundary.
- [DevelopmentStatus.md](Documentation/DevelopmentStatus.md) — Current evidence, conflicts and outstanding validation.
- [AppleToolIntegration.md](Documentation/AppleToolIntegration.md) — Apple-native tool design, reference implementations, and review questions.
- [InstructionContract.md](Documentation/InstructionContract.md) — Composition and authority boundaries of model-facing instructions.
- [KnowledgeIntegration.md](Documentation/KnowledgeIntegration.md) — Static domain vocabulary, initial disclosure, progressive discovery and evaluation.
- [ModelLifecycle.md](Documentation/ModelLifecycle.md) — Model and session lifecycle, restoration and availability.
- [Presentation.md](Documentation/Presentation.md) — Assistant presentation, audio, review, feedback and diagnostics.
- [ResourceManagement.md](Documentation/ResourceManagement.md) — Provider resource measurement, budgeting and recovery bounds.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).

### Scoped semantic path reads

The ordered-path `read` tool selects the node’s logical value and immediate member names independently through semantic projection. Atomic, overlay and scalar values use their bounded typed representation; non-value owners return member names only. Unavailable feedback is explicit and never replaced with requested input. Member names preserve duplicates and ordering; complete ordered array lists allow one-based positions. Empty lists distinguish known empty membership from undisclosed membership. No runtime summaries or child values are requested solely to list names. Resolve evidence exposes the logical value type, declared writability and applicable annotated value summary. Child capability remains in the typed semantic declaration; member names are disclosed by explicit describe or read. See [Resolved-path communication](Documentation/CommunicationLanguage.md). Exact-path arguments and returned concrete paths share an ordered array of literal strings and positive integer ordinals. A grouped resolution candidate is not an executable path. The older internal selection/projection interface retains explicit full-value reads for compatibility. Full scope uses untagged native scalar values constructed against the declared destination; the structural review default remains unchanged.
