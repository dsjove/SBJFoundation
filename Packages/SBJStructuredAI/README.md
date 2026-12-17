# SBJStructuredAI

**Add a natural-language interface to a structured Swift application.**

SBJStructuredAI is a drop-in integration layer for applications built with SBJStructure. It enables a language model to converse with the user, understand the application's domain, discover information and request supported operations against the application's existing data model. An optional SwiftUI chat interface provides a ready-made interaction surface; applications can also use the core assistant with their own presentation.

The goal is not to build a separate AI version of an application. It is to give a new interface to the application that already exists, using the same authoritative data definition, semantic relationships, validation and business rules as its conventional interfaces.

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

This example illustrates the integration surface, assuming `Character` is the application's structured type and the required modules are imported. A complete application integration also manages model availability and the assistant lifecycle. A live read-only host supplies document access; mutation authority requires an explicit, isolated and revision-checked transaction contract. See [Consumer integration](Documentation/ConsumerIntegration.md) and [Public API](Documentation/PublicInterfaces.md) for the complete integration patterns.

### Conversation and presentation

The optional SwiftUI presentation includes text conversation, dictation, speech output, provisional streaming responses, candidate review, feedback, sharing and audit inspection. It can be embedded in an existing interface or composed from reusable components. The core assistant is independent of SwiftUI and can support an application-owned presentation. Conversational tone, persona, domain guidance and the choice of UI remain application decisions.

### Local-first, provider-independent

Apple's on-device model is the primary design and live acceptance target. Local inference avoids making a cloud inference service or network connectivity a prerequisite on supported hardware, and keeps model interaction local in that configuration. It does not eliminate hallucination or guarantee performance. Limited model resources make efficient disclosure, tool communication and context management fundamental design concerns.

Provider-independent contracts allow the framework to adapt to other models without changing the application's semantic definition. Provider-native capabilities are used when appropriate, while unavailable or unsupported configurations are reported explicitly. Other providers have not completed the current live acceptance program; their privacy, performance and availability characteristics must be evaluated separately.

## Strategy-centric architecture

A single rigid prompting or tooling design is unlikely to suit every combination of application domain, structural complexity and model capability. SBJStructuredAI separates the decisions that govern interaction from the deterministic semantics of the application. Its strategies can adapt independently while preserving a common authority and execution contract.

| Concern | Responsibility |
| --- | --- |
| Knowledge integration | Select initial semantic disclosure, guide discovery and enable the model to combine application meaning with its inherent knowledge. |
| Communication | Manage the exchange of structured requests, evidence and outcomes; support autonomous and guided interaction. |
| Tooling | Project the semantic operation contract into the tool surface offered to a provider. |
| Encoding | Represent structural evidence in a supported wire format without changing its meaning. |
| Instruction composition | Combine framework responsibilities, strategy guidance and application-owned domain instructions; optionally include examples. |
| Resource management | Measure and budget registration, history, evidence and responses against model capacity. |
| Provider integration | Adapt model preparation, native inference, tool registration and session lifecycle to the selected provider. |

Not every concern needs an independent public configuration option. The public API expresses application intent with useful defaults; internal mechanisms implement that intent within provider constraints. The application can override supported policies when its domain or deployment requires them. See [Architecture](Documentation/Architecture.md), [Design principles](Documentation/DesignPrinciples.md) and [Public API](Documentation/PublicInterfaces.md).

### Domain knowledge integration

The current design distinguishes the application's addressing vocabulary, aliases, structural relationships, extended nomenclature and actual instance values. The model's inherent knowledge supplements these declarations; it does not override authoritative structure or establish current values. The default prefers a vocabulary projection, including aliases, and falls back to discovery when the initial projection cannot fit the measured resource budget. Discovery exposes declared meaning and relationships for the model to synthesize with what it already knows. A conceptual explanation should not require a runtime value read.

This strategy is implemented in the 3.0.3 baseline and is the focus of current live acceptance. Successful disclosure is not yet evidence of reliable knowledge integration. See [Domain knowledge integration](Documentation/KnowledgeIntegration.md).

## Project status and roadmap

**Current baseline: 3.0.3 — December 16, 2026.** The package has moved from an exploratory prototype to a rearchitected framework with a reusable public integration surface. Current work is user acceptance and defect correction, not a new prototype. Implementation, deterministic testing and successful on-device acceptance are distinct milestones.

### Completed work

| Milestone | Status |
| --- | --- |
| Prototype | Core ideas exercised and demonstrated in the original prototype. |
| Framework rewrite | Provider-independent architecture, semantic communication boundary and public API established; initial code hardening completed. |
| Reusable presentation | Conversation UI, lifecycle, audio, review, feedback and diagnostics implemented; polish remains. |
| Character integration | Application connected through the public API with default configuration; initial nomenclature audit and refactoring completed. |
| Conversational acceptance | Basic multi-turn conversation demonstrated on Apple's on-device model without unnecessary structural calls. |
| Knowledge Integration strategy | Implemented vocabulary-first disclosure, resource-aware fallback, integration guidance and discovery evidence delivery. |
| Diagnostics | Resource measurements and audit content deduplication implemented and improved across acceptance deliveries. |

These milestones do not imply that every supported operation or provider has completed end-to-end acceptance.

### In progress — Epic 3: User acceptance

The immediate work is establishing dependable static domain understanding using Apple's on-device model and the Character application. Acceptance prompts use ordinary domain language, without requiring users to name the application or select a knowledge source.

| Acceptance area | Current status |
| --- | --- |
| Default integration and initial vocabulary projection | Passed in the observed baseline. |
| Natural conversation | Passed in the observed baseline. |
| Inherent domain explanation | Blocked: the model has not reliably completed a response to a basic domain question. |
| Alias reconciliation | Structural resolution has been observed; end-to-end interpretation acceptance remains open. |
| Structural and extended nomenclature discovery | Individual discovery exchanges work; integrated explanations remain unaccepted. |
| Merged explanations and continuity | Pending successful domain-understanding acceptance. |

Recent diagnostics show that a 252-term vocabulary projection can fit the on-device context, but leaves relatively limited evidence capacity. Vocabulary-first trials of a general domain question initiated discovery and were cancelled before a response. A controlled discovery-only trial of the same question also stalled without any tool calls or output despite substantially more available context. Vocabulary size and earlier conversation history are therefore not necessary conditions for the observed failure. The cause remains unresolved; current work should isolate instruction, tooling, provider/session behavior and resource effects before changing the intended default. Discovery-only is a diagnostic override, not the new production default.

The current acceptance scope is **declared knowledge only**: natural conversation, inherent domain knowledge, terminology, relationships and merged semantic explanations, without runtime value reads. Runtime retrieval, transformations, calculations, document transactions and external command acceptance will follow separately, subject to the actual host capabilities. The Character host is currently read-only until its mutable graph has an audited isolation and commit contract.

### Remaining presentation work

- Extract reusable speech-management facilities into an appropriate shared component.
- Stabilize the SwiftUI audit presentation and improve navigation through diagnostic events.
- Add prompt-to-prompt scrolling and improve the search interface.
- Continue reducing redundant audit presentation while preserving meaningful chronology and measurements.

### Application adoption

- **Character:** complete the domain-expert review of nomenclature, particularly shared type meaning, aliases and contextual distinctions; continue staged user acceptance.
- **BLEByJove:** review the framework for semantic integration and Swift modernization before broader adoption.

Additional provider acceptance is not part of the current epic. Structural Search and Swift Code Encoding remain separate architectural review topics rather than prerequisites for the current AI acceptance work.

## When to use it

Use this when an annotated application needs natural-language access across a growing domain, with shared terminology and evidence instead of a separate tool for each feature. For a few known commands, explicit tools may be simpler. Consult the acceptance status above before relying on runtime retrieval or mutation.

## Integration

Select the appropriate library product from this package or use the [SBJFoundation umbrella](../../README.md) where it supplies the product you need. Library products: `SBJStructuredAI`, `SBJStructuredAIPlaygrounds`. The manifest declares Swift tools 6.4. See [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

Executable instruction text and literal protocol definitions remain in their owning source files. These documents describe responsibilities, contracts and supported behavior rather than maintaining duplicate copies of the instructions.

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [DesignPrinciples.md](Documentation/DesignPrinciples.md) — Normative design constraints and ownership decisions.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations.
- [CommunicationBridge.md](Documentation/CommunicationBridge.md) — Coordination between model and authoritative information source.
- [CommunicationFoundation.md](Documentation/CommunicationFoundation.md) — Shared communication foundation and exchange contracts.
- [CommunicationLanguage.md](Documentation/CommunicationLanguage.md) — Model-facing structured communication and representations.
- [ConsumerIntegration.md](Documentation/ConsumerIntegration.md) — Host configuration, assistant lifecycle and consumer integration.
- [DocumentTransactions.md](Documentation/DocumentTransactions.md) — AI integration with structural review, approval and verified commits.
- [ExternalCommands.md](Documentation/ExternalCommands.md) — Independent lifecycle and authority for external effects.
- [InstructionContract.md](Documentation/InstructionContract.md) — Composition and authority boundaries of model-facing instructions.
- [KnowledgeIntegration.md](Documentation/KnowledgeIntegration.md) — Static domain vocabulary, initial disclosure, progressive discovery and evaluation.
- [ModelLifecycle.md](Documentation/ModelLifecycle.md) — Model and session lifecycle, restoration and availability.
- [Presentation.md](Documentation/Presentation.md) — Assistant presentation, audio, review, feedback and diagnostics.
- [ResourceManagement.md](Documentation/ResourceManagement.md) — Provider resource measurement, budgeting and recovery bounds.
- [RuntimeInformationSource.md](Documentation/RuntimeInformationSource.md) — Runtime evidence and capability-gated information source.
- [StaticInformationSource.md](Documentation/StaticInformationSource.md) — Declaration-only information source and static evidence.
- [StructuralRepresentation.md](Documentation/StructuralRepresentation.md) — Typed structural projection and encoding representation.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
