# Instruction contract

Instruction composition is provider- and domain-independent. The source files below are the single source of truth for executable guidance; this document describes ownership and supported behavior, not a second copy of prompts.

## Responsibilities

| Owner | Responsibility |
| --- | --- |
| Application (`SBJAIConfiguration.domainInstructions`) | Domain, role/persona, conversational tone and style; application-specific guidance. The application can choose verbosity through `SBJAIConfiguration.verbosity`. |
| [`SBJFoundationalInstructions`](../Sources/SBJStructuredAI/Communication/Instructions/SBJFoundationalInstructions.swift) | User intent, evidence and authority, capability boundaries; permits ordinary conversation without a tool when configured. |
| [`SBJKnowledgeIntegrationStrategy`](../Sources/SBJStructuredAI/Communication/KnowledgeIntegration/SBJKnowledgeIntegrationStrategy.swift) | Integration of model knowledge and application semantics, initial vocabulary and root orientation, guidance for synthesis of discovery evidence. |
| [`SBJAIInstructions`](../Sources/SBJStructuredAI/Communication/Instructions/SBJAIInstructions.swift) | Ordered composition of the foundation, application guidance, knowledge integration and its static terminology, connected communication and encoding guidance, and optional examples. |
| [`SBJPathCommunicationInstructions`](../Sources/SBJStructuredAI/Communication/Instructions/SBJPathCommunicationInstructions.swift) | Operational guidance for the resolved-path contract and the canonical tool policy. |
| [`SBJStructuralEncoding`](../Sources/SBJStructuredAI/Communication/Encoding/SBJStructuralEncoding.swift) | Compact static YAML vocabulary; runtime evidence is typed native content. |
| [`SBJPathTool`](../Sources/SBJStructuredAI/Communication/Tools/SBJPathTools.swift) | Tool names, purpose descriptions and provider-neutral argument contract. |
| [Apple adapter](../Sources/SBJStructuredAI/Provider/Apple/SBJApplePathTools.swift) | Native argument guides and typed generation; no domain interpretation. |

Conversational tone is an application decision. The natural-conversation configuration selects general conversation or application-focused dialogue through framework-owned foundational guidance. Both modes retain clarification, reporting and authorized structural communication; the policy guides the LLM rather than enforcing an intent filter. Applications need not repeat this guidance in domain instructions. The framework does not impose a conversational persona. Application guidance cannot grant access, override authorization or change structural validation. Verbosity is an application-selectable presentation policy rather than authority. See [Public integration](PublicInterfaces.md).

## Capability-dependent composition

The bridge intersects selected tool scope with implemented operations and host capabilities. A source can be absent, type-only or instance-backed. The active instruction contributions and registered tools reflect the same connected capabilities; disconnected sessions omit structural encoding and communication guidance. Static declarations are distinct from runtime state, and runtime authority belongs to the host. Session replacement restores completed conversational history, not the audit journal. The native path discovery mode does not add an initial prompt wrapper. The knowledge integration contribution supplies root orientation and, when selected, static vocabulary in registration. Declaration evidence is offered to the LLM for synthesis within the ongoing exchange. The Apple adapter submits unadorned user text when no real context needs restoration; otherwise it frames only the supplied context and prior turns. See [Architecture](Architecture.md) and [Communication language](CommunicationLanguage.md) for the operational contracts.

The resolved-path contract uses the shared semantic actor results and native typed tool definitions. Deferred search, calculation, cross-collection transfer, copy and arbitrary native composite construction are not advertised as executable path operations. External command invocation is conditional on connected command authority and exact receiver description. Optional instruction examples are not application configuration; required semantics remain in their owning instruction and tool definitions. The defaults are declared in [`SBJAIConfiguration`](../Sources/SBJStructuredAI/Assistant/Configuration/SBJAIConfiguration.swift).

## Resolved-path vocabulary

Use the same terms in session guidance, tool descriptions, argument guides and consumer documentation. Information Source denotes the architectural participant; resolved-path model guidance refers directly to the registered tool names. The LLM selects whether the User’s intent requires application information or execution before directing discovery and clarification. Registered tools and a disclosed vocabulary do not turn ordinary conversation into a structural request. The LLM does not follow a fixed sequence of calls. It derives approximate keys from intent, conversation, declared vocabulary and evidence; it can refine requests, discover locations of individual keys, describe concrete candidates and ask the User to clarify intent. The semantic package does not interpret prose.

| Term / argument | Contract |
| --- | --- |
| Key (`key`) | Literal primary name or runtime member name. Numeric-looking names remain keys. |
| Approximate keys (`keys`) | Explicit keys for resolution, preferably in ownership order; omissions and reordered components are permitted. |
| Candidate key path | Ranked structural evidence, possibly grouped into alternatives or dependent branches. |
| Resolved key path (`path`) | One concrete ordered address of literal keys or ordinals; an empty path addresses the root. Exact navigation validates it against the current source. |
| Ordinal (`ordinal`) | One-based array position, not a persistent identity. |
| Member (`member`) | Immediate collection element, selected by a unique key or supported ordinal. |
| Destination (`destination`) | Position for insertion or movement, expressed by its kind and, when applicable, an ordinal. |
| Value (`value`) | Native scalar for mutation, interpreted using the declared destination type; read evidence retains its typed representation. |
| Unmatched key | Supplied occurrence not matched in a candidate. |
| Unrecognized key | Supplied key not found in the explored structure; incomplete search does not prove absence. |
| Weight | Structural correspondence, not probability of intent. |
| Full / partial / no match | Observed key coverage. A full match covers every requested key occurrence; partial matches are returned only as fallback. |
| Addressability / complete | Candidate address shape and aggregate completeness are independent of match coverage; neither establishes User intent or permission. |

Tool descriptions state the operation's purpose. Argument guides state necessary parameter semantics, not implementation details. Session guidance covers selection, refinement, interpretation of returned evidence, freshness and host authority. Do not repeat a schema's list of legal discriminators in prose. The typed value carrier and grouped-path representation need guidance because their semantics are not fully expressed by native argument types. Include DataDefinition guidance only when the vocabulary was actually disclosed. Keep read and mutation guidance conditional on the selected scope, actual registered operations and host mode. Do not advertise unsupported operand construction or methods. Instructions cannot replace destination type validation, transaction precheck, authorization or review.

## Instruction review

The session is composed of separate contributions rather than an application-owned monolithic prompt. Review them in their owning sources using the responsibility table above. Apple's native registration adds tool names, descriptions and generated argument schemas to the same limited context; the neutral tool definition is not an additional prose instruction. Native argument guides are property-level descriptions and constraints that help Foundation Models generate legal arguments, not a second set of operational instructions.

For the current resolution use case, review the interplay of the following contributions:

- Foundation and application: distinguish ordinary conversation from application requests. Persona and the interpretation of first-person references such as “my HP” are application-domain guidance, not a semantic resolver normalization rule. The implicit root can orient the model; the app may clarify the intended meaning of possessives when that matters.
- Knowledge and DataDefinition: orient the model to the root, interpret aliases and supply the static vocabulary. The model, not the semantic package, translates language into explicit keys. Keep the data definition policy configurable; the target use case defaults to vocabulary.
- Path coordination: interpret grouped candidates and explicit completeness, distinguish addressability from intent, establish when evidence is sufficient and when more discovery or a focused user question is needed.
- Native tool definitions and guides: describe the operation and the necessary argument semantics. The resolve description defines its purpose, while the path instruction should name the actual tool rather than imply separate search functionality. Exact address arguments are intentionally distinct from approximation.
- Examples and verbosity: optional presentations must not become the sole source of required behavior. A concise final response is a presentation preference, not evidence of a successful tool interaction.

The current coordination guidance already permits refinement, disambiguation and reporting of a selected path. Adding more instructions to the same effect is not an established fix for repeated calls. Evaluate alternatives against actual native transcript trajectories and the resolution milestone; see [Apple tool integration](AppleToolIntegration.md). Preserve stable instruction contributions when comparing tool name, argument guide, encoding or session changes.

## Diagnostics

Instruction, tooling and audit reporting revisions identify library behavior, not model or serialized format versions. The constants in the owning source are authoritative. Advance the relevant revision when its contract changes. The audit records the requested configuration, the measured candidates and the effective session's registration reference. Each prepared instruction contribution and exact repeated content body is recorded once; later observations reference its original event ID. Preparation candidates group unchanged sections under a shared baseline reference, identifying section order and differences; native registration observations are grouped similarly. Distinct neutral and adapter-visible payloads retain their provenance. Native prompt fragments are recorded in concatenation order with references to already-recorded content; native generation schema inclusion is audit metadata, not an added prompt wrapper. Revisions and diagnostic references are not supplied to the model.

For the actual generated instruction text and native registrations, inspect the technical audit rather than reconstructing them from documentation. See [Architecture](Architecture.md) and [Presentation](Presentation.md) for audit correlation and inspection.


Phase 6D removes the unused example contribution and duplicate conversational/clarification guidance. Native tool guides and actor authority remain unchanged.
