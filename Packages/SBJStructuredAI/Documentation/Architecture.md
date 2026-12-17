# Architecture

This document describes the architecture of SBJStructuredAI. Model preparation, general conversation, structural communication, document transactions and external command execution are implemented. See [Design principles](DesignPrinciples.md) for the normative contract.

## Participants and supporting components

The three principal conversational participants are the User, LLM and Information Source. The Information Source is implemented by the deterministic Schema Actor. The LLM is a conversational translator, not the source of truth about application state. The communication bridge transports and coordinates the strict structural language without interpreting prose.

| Component | Responsibility |
| --- | --- |
| User | Natural-language intent, clarification, preferences, explicit decisions and confirmation |
| LLM | Natural-language interpretation, selection, reasoning, discovery and translation in both directions |
| Schema Actor | Static and instance knowledge, identities, addressing, resolution, validation, authorization, computations, mutations and execution evidence |
| Bridging language | Provider-neutral typed vocabulary of structural requests and responses |
| Communication bridge | Provider adaptation, dialog lifecycle, context projection, encoding, resource policy and typed exchange coordination |
| Auditor | Correlated records of actual messages, requests, results, review, outcomes and lifecycle; immutable export and deliberate context reuse |
| User interface | Replaceable text input, speech recognition, speech synthesis, SwiftUI, structured review and multiplexed outputs |
| LLM configuration | Availability, provider selection, capabilities, communication strategies, encodings, resource policies and optional model-backed semantic retrieval |
| Application domain and host | SBJStructure, SBJLocalization, semantic descriptions, domain computations, invariants, live content, permissions, persistence and external effects |

## Logical ownership (UML class diagram)

Names below identify roles, not committed Swift API declarations. Composition denotes lifecycle ownership; dependency denotes use. The host retains ownership of live domain content. The assistant owns its collaboration with the host, not the application document itself.

```mermaid
classDiagram
    class User
    class Presentation
    class Assistant
    class CommunicationBridge
    class BridgingLanguage
    class SchemaActor
    class InformationSource {
        <<role>>
    }
    class LLM
    class Provider {
        <<interface>>
    }
    class CommunicationStrategy {
        <<interface>>
    }
    class Configuration
    class Projection
    class Encoding
    class Auditor
    class DomainHost
    class DomainModel
    class SBJStructure
    class SBJLocalization
    User --> Presentation
    Presentation --> Assistant
    Assistant *-- CommunicationBridge
    Assistant *-- SchemaActor
    Assistant *-- Auditor
    Assistant --> Configuration
    CommunicationBridge --> Provider
    Provider --> LLM
    CommunicationBridge --> CommunicationStrategy
    CommunicationBridge --> Projection
    CommunicationBridge --> Encoding
    CommunicationBridge --> BridgingLanguage
    CommunicationBridge --> SchemaActor
    SchemaActor ..|> InformationSource
    SchemaActor --> BridgingLanguage
    CommunicationBridge --> Auditor : records
    SchemaActor --> Auditor : records
    SchemaActor --> DomainHost : typed access
    DomainHost --> DomainModel
    DomainModel --> SBJStructure
    DomainModel --> SBJLocalization
    SchemaActor --> SBJStructure
    SchemaActor --> SBJLocalization
```

The actor may emit typed lifecycle evidence through a narrow observational boundary; this must not create a dependency on provider or conversation code. A Swift protocol is warranted only by a real substitution or technical boundary. The actor is not necessarily a Swift `actor`; concurrency isolation follows host/model requirements.

## Two independent dialogs

```mermaid
flowchart LR
    U[User] <-->|Natural language| L[LLM: conversational translator]
    L <-->|Strict structural language| B[Communication bridge]
    B <-->|Typed requests and evidence| S[Information Source: Schema Actor]
    S <--> D[Application domain and host]
    B -.-> A[Auditor]
    S -.-> A
```

The LLM may initiate exchanges with either participant. It can discover structural knowledge before asking the User for clarification, or return to the Information Source after a later User turn. The bridge manages suspension, cancellation, continuation and resource limits, without deciding what the human means. Productive discovery is not error recovery.

```mermaid
sequenceDiagram
    participant U as User
    participant L as LLM
    participant B as Bridge
    participant S as Information Source
    U->>L: Increase my character's strength
    L->>B: Inspect character declarations
    B->>S: Typed inspection
    S-->>B: Types and nomenclature
    B-->>L: Structural knowledge
    L->>B: Enumerate identities
    B->>S: Typed enumeration
    S-->>B: Multiple members
    B-->>L: Member identities
    L->>U: Which character and by how much?
    U->>L: Elara, by two
    L->>B: Read selected value and constraints
    B->>S: Typed read
    S-->>B: Current value 14, maximum 20
    B-->>L: Authoritative evidence
    L->>B: Propose replacement with 16
    B->>S: Validate and stage
    S-->>B: Exact candidate differences
    B-->>L: Pending review
    B-->>U: Structured review: 14 to 16
    U->>B: Approve exact candidate via UI
    B->>S: Authorize candidate and revalidate
    S-->>B: Commit receipt
    B-->>L: Actual committed result
    L-->>U: Strength is now 16
```

This is an illustrative domain, not a framework-specific assumption. UI confirmation is a typed decision bound to the actual candidate, not another interpretation of the original request. If confirmation is expressed through natural language, the supported review contract must still establish explicit approval of the exact candidate before execution.

## Dependency direction

```mermaid
flowchart TD
    F[SBJFoundation] --> A[SBJStructuredAIPrototype]
    F --> N[SBJStructuredAI]
    F --> S[SBJStructure]
    F --> L[SBJLocalization]
    A --> S
    A --> L
    N --> S
    N --> L
    S --> L
```

The two AI packages coexist without depending on one another. The new package uses existing structural and localization facilities, with provider-specific code isolated from deterministic execution. Apple Foundation Models Generable/Guide declarations belong to provider adaptation, not the Schema Actor. Unsupported inference hardware must not prevent deterministic structural behavior.

## Structural communication and knowledge

One internal typed request/response language is intended to serve guided and autonomous dialogs. The static discovery actor implements declaration discovery; a separate runtime actor consumes a host document only for explicit runtime selection, reads, authorized deterministic calculations, document transactions and command planning. Both reuse the same canonical catalog and DSL. Provider adaptation and structural exchanges with inference use the capability-gated Communication Bridge. See [Communication bridge](CommunicationBridge.md). See [Communication language](CommunicationLanguage.md). The contract preserves declaration paths, wildcard slots, numbered declaration IDs, explicit selectors, runtime identities, concrete addresses, historical revalidation, structured failures and typed operation arguments. The actor does not infer missing bindings or substitute addresses. A structurally successful read does not guarantee a correct interpretation of user intent.

Knowledge includes structural declarations and relationships; semantic nomenclature and aliases; runtime identity and presence; constraints, mutability and method effects; and current evidence. These have different lifetimes. Static knowledge can be reused, runtime identities and evidence require snapshot/revision awareness. Partial pages disclose completeness and continuation. Communicated knowledge state records what was supplied to a session, not what the model actually understands.

Knowledge integration selects initial application knowledge and guides synthesis with the model’s inherent knowledge. Semantic projection determines the evidence, encoding represents it, communication strategy controls the dialog, and the provider implements inference. These are separate responsibilities. The auditor records observed exchanges, actual context, correlations, resource measurements and outcomes. Historical evidence may be deliberately projected back to the LLM after appropriate revalidation; audit never grants authority.

## Domain knowledge integration

Initial projection receives only static declarations. The knowledge integration strategy prefers the vocabulary projection and adapts disclosure to provider measurements. The model receives declaration discovery evidence through the communication contract and integrates it with inherent knowledge in its response. The structural catalog remains authoritative; a generated merged summary is not an execution address or runtime evidence.

```mermaid
flowchart TD
    C[Knowledge integration policy] --> K[Knowledge integration strategy]
    R[Provider resource measurements] --> K
    S[Application semantic catalog] --> P[Static projection]
    K --> P
    K --> L[LLM with inherent knowledge]
    P --> E[Encoding]
    E --> L
    L -->|Typed discovery request| B[Communication bridge]
    B --> A[Schema Actor]
    A -->|Declaration evidence| B
    B --> L
    L --> M[Merged explanation to User]
```

See [Domain knowledge integration](KnowledgeIntegration.md), [Design principles](DesignPrinciples.md), and [Public API](PublicInterfaces.md).

## Presentation and configuration

The assistant coordinates lifecycle and explicit host integration. Presentation consumes assistant state and events, with independent text, audio and host consumers; speech is not part of structural reasoning. Structured review and cancellation remain accessible without an LLM interpreting UI actions. Configuration separates provider/availability, communication strategy, knowledge integration, encoding, retrieval, resource policy and presentation preferences. Public APIs expose only supported integration and substitution contracts; internal implementation details remain private wherever practical.

The SwiftUI presentation observes authoritative assistant state using Observation, not Combine. Draft, focus, sheets and submission ownership are presentation state. Availability may originate outside Observation and is sampled while the view is active. The audit inspector is optional and separate from the transcript. The assistant owns typed error entries in the visible conversation; failed turns and presentation failures are not successful provider history. The presentation manager owns the primary-action and dictation states, not a separate error store.

## Presentation ownership

```mermaid
classDiagram
    SBJAssistantView --> SBJAssistantViewModel
    SBJAssistantView --> SBJAssistantSession
    SBJAssistantSession --> SBJAssistantViewModel
    CustomView --> SBJAssistantViewModel
    SBJAssistantViewModel --> SBJAssistant
    SBJAssistantView *-- SBJAssistantTranscriptView
    SBJAssistantView *-- SBJAssistantComposer
    SBJAssistantTranscriptView --> SBJAssistantViewModel
    SBJAssistantComposer --> SBJAssistantViewModel
```

The assistant owns conversation and inference state; the presentation manager owns the draft, availability sampling and submission actions. Components share a manager without copying conversation state. A retained session optionally coordinates asynchronous acquisition of an application-owned assistant and optional prewarming, independently of its preparation lifecycle. The host owns the session lifetime and surrounding navigation, and can replace any presentation component without replicating acquisition or availability monitoring.

## Optional instance access

The Information Source can be absent, type-only, or instance-backed. A type-only host supplies a metatype without an instance reader, mutation closure or command handler. Static discovery is equally applicable to instance-backed hosts; it never needs a live value. When structural communication is connected, only actually available capabilities may be advertised. Type-only operation excludes runtime selection, enumeration, reads, calculations, mutation and execution tools, as well as their usage instructions. A temporarily missing instance in a live host is not a type-only configuration and must be handled as unavailable.

See [Static Information Source](StaticInformationSource.md) for catalog navigation and concrete disclosure behavior, and [Runtime Information Source](RuntimeInformationSource.md) for live resolution, revision-bound evidence and calculation isolation.

### Communication foundation

Session compatibility includes session-scoped registration and explicit initial context identity. Completed conversation turns may be restored independently of audit history; structural historical evidence still requires revalidation. The static projection component is shared by initial disclosure and on-demand inspection. Runtime evidence bounds, traversal limits and model context budgets are independent. See [Communication foundation](CommunicationFoundation.md).

### Structural representation

The representation boundary accepts projected static knowledge or typed runtime evidence, builds an independent encoding tree, and renders it through the selected strategy. YAML without anchors and optional exact-subtree anchor reuse are implemented independently of inference. Strategy instructions and measured representation sizes are outputs of the encoding boundary; no automatic resource policy or provider tooling is implied. See [Structural representation](StructuralRepresentation.md).

Each user turn has one multiline resource-statistics event, updated as measurements arrive. Preparation stages, candidate identity and inference/structural exchange correlation are retained inside the block, including partial measurements on failure. Explicit resource queries outside turns remain independent events. Byte metrics are shown only when the corresponding token measurement is unavailable; transport limits remain enforced. Unknown counts remain unknown. The audit event envelope is unchanged. Static content is recorded by distinct contribution and referenced by event ID when repeated; session creation identifies the selected preparation record rather than restating its contents.

### Ordered-path registration measurement

The ordered-path contract consists of `resolve` (approximate keys, ranked grouped paths and unknown keys), `describe` (exact path, nomenclature and immediate child keys), `read` (exact path, current value), and `write` (exact path and typed assignment value, outcome). The static and runtime Schema Actors implement this typed boundary through `respond(toPath:)`. Metatype-only sources resolve and describe declarations without constructing an instance; live sources use a current host snapshot. `SBJPathNavigation` shares the semantic catalog and generated accessors, keeping internal declaration paths and identities out of model-facing evidence. `SBJPathResolution` ranks explicit structural key occurrences by coverage, relative order and terminal match, without penalizing depth, proximity or collection expansion. Equivalent collection candidates accumulate in member tries and are emitted as compact alternatives or dependent branches. Read and write consume only exact paths. Read uses bounded typed value access. Write uses detached assignment, existing invariant validation, host authorization, candidate review and verified commit. After a revision change or host synchronization, exact operations require newly disclosed path evidence; a reused name does not prove continuity. The explicit native autonomous YAML DataDefinition configuration measures the four actor-operation schemas and a fifth, non-executing `search(path:criteria:)` schema without creating an inference session. Search is a registration experiment only; it throws `notImplemented` and never reaches the actor or host. The native measurement compares the registration with and without Search, and measures representative request/error text separately from transcript overhead. Native dispatch and capability-dependent path registration remain pending; the existing executable ID/selector provider contract remains available. See [Communication language](CommunicationLanguage.md) and [Instruction contract](InstructionContract.md).

## Foundational ownership

SBJStructuredAI consumes SBJStructuredSemantics for operational and projection semantics, including path navigation, weighted resolution, typed values and terminology consolidation. The communication encoder converts the selected projection to the configured wire representation; it does not consolidate terminology independently. SBJStructure owns structural document identity, isolation, authorization enforcement, candidate review, transaction state and verified commit. The runtime Schema Actor adapts requests and outcomes, delegates transformations through the semantic `stageTransformations` adapter, and retains consumer-facing review presentation, reference continuity and audit correlation. Host security policy and atomic persistence remain application responsibilities. Native providers use the executable resolved-path communication contract. The legacy declaration/reference adapter remains available only for custom providers without an explicitly selected tooling strategy.
