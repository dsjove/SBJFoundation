# Instruction contract

Instruction composition is provider- and domain-independent. The source files below are the single source of truth for executable guidance; this document describes ownership and supported behavior, not a second copy of prompts.

## Responsibilities

| Owner | Responsibility |
| --- | --- |
| Application (`SBJAIConfiguration.domainInstructions`) | Domain, role/persona, conversational tone and style; application-specific guidance. The application can choose verbosity through `SBJAIConfiguration.verbosity`. |
| [`SBJFoundationalInstructions`](../Sources/SBJStructuredAI/Communication/Instructions/SBJFoundationalInstructions.swift) | User/Information Source relationship, evidence and authority, capability boundaries. |
| [`SBJKnowledgeIntegrationStrategy`](../Sources/SBJStructuredAI/KnowledgeIntegration/SBJKnowledgeIntegrationStrategy.swift) | Integration of model knowledge and application semantics, initial vocabulary and root orientation, guidance for synthesis of discovery evidence. |
| [`SBJAIInstructions`](../Sources/SBJStructuredAI/Communication/Instructions/SBJAIInstructions.swift) | Ordered composition of the foundation, application guidance, knowledge integration and its static terminology, connected communication and encoding guidance, and optional examples. |
| [`SBJPathCommunicationInstructions`](../Sources/SBJStructuredAI/Communication/Instructions/SBJPathCommunicationInstructions.swift) | Operational guidance for the resolved-path contract and the selected tooling strategy. |
| Communication strategy and representation | Legacy structural dialog and encoding-specific guidance, respectively. |
| Provider adapter | Native tool definitions and typed generation where available; no domain interpretation. |

Conversational tone is an application decision. The framework enables conversation and communication with the Information Source without imposing a conversational persona. Application guidance cannot grant access, override authorization or change structural validation. Verbosity is an application-selectable presentation policy rather than authority. See [Consumer integration](ConsumerIntegration.md).

## Capability-dependent composition

The bridge intersects implemented operations with host capabilities. A source can be absent, type-only or instance-backed. The active instruction contributions and registered tools reflect the same connected capabilities; disconnected sessions omit structural encoding and communication guidance. Static declarations are distinct from runtime state, and runtime authority belongs to the host. Session replacement restores completed conversational history, not the audit journal. The native path discovery mode does not add an initial prompt wrapper. The knowledge integration contribution supplies root orientation and, when selected, static vocabulary in registration. Declaration evidence is offered to the LLM for synthesis within the ongoing exchange. The Apple adapter submits unadorned user text when no real context needs restoration; otherwise it frames only the supplied context and prior turns. See [Design principles](DesignPrinciples.md), [Communication language](CommunicationLanguage.md) and [Structural representation](StructuralRepresentation.md) for the operational contracts.

The resolved-path contract uses the shared semantic actor results and native typed tool definitions. Deferred search, cross-collection transfer, copy and invocation are not advertised as executable path operations. Legacy communication remains available for custom providers without explicit path tooling. Optional instruction examples are independently configured through `includesInstructionExamples`; required semantics remain in their owning instruction and tool definitions. The defaults are declared in [`SBJAIConfiguration`](../Sources/SBJStructuredAI/Configuration/SBJAIConfiguration.swift).

## Diagnostics

Instruction, tooling and audit reporting revisions identify library behavior, not model or serialized format versions. The constants in the owning source are authoritative. Advance the relevant revision when its contract changes. The audit records the requested configuration, the measured candidates and the effective session's registration reference. Each prepared instruction contribution and exact repeated content body is recorded once; later observations reference its original event ID. Preparation candidates group unchanged sections under a shared baseline reference, identifying section order and differences; native registration observations are grouped similarly. Distinct neutral and adapter-visible payloads retain their provenance. Native prompt fragments are recorded in concatenation order with references to already-recorded content; native generation schema inclusion is audit metadata, not an added prompt wrapper. Revisions and diagnostic references are not supplied to the model.

For the actual generated instruction text and native registrations, inspect the technical audit rather than reconstructing them from documentation. See [Architecture](Architecture.md) and [Presentation](Presentation.md) for audit correlation and inspection.
