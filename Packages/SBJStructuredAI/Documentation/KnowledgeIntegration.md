# Domain knowledge integration

SBJStructuredAI is responsible for enabling a language model to combine its inherent domain knowledge with the application's declared semantic knowledge. The model interprets the user's intent and synthesizes explanations; the framework selects, transports and accounts for semantic evidence. The framework does not implement natural-language classification, semantic fusion by string matching, or a separate summarization inference. Conversation and domain explanation do not require the user to identify a knowledge source or name the application.

## Knowledge and authority

| Layer | Role in integration |
| --- | --- |
| Primary names and canonical keys | Operational vocabulary for addressing; not a restriction on conversational language. |
| Aliases | Application terminology that supplements the model's linguistic understanding and can expose ambiguity. |
| Structural relationships | Authoritative application ownership and topology, independent of the model's prior understanding. |
| Extended nomenclature | Application-specific meaning, constraints and conceptual distinctions; cannot redefine structural relationships. |
| Runtime values | Current instance evidence, retrieved explicitly under existing capability and revision rules. |

The model's prior knowledge is useful for explaining the domain and interpreting the application vocabulary. It is not evidence of a declaration, actual value, authorization or execution. Conflicts about the application are resolved against its authoritative declarations and runtime evidence, with uncertainty preserved where evidence is incomplete. SBJStructuredSemantics provides and projects the consumer-independent application semantics; it does not interpret user language or merge trained-model knowledge. SBJStructure retains transaction and validation authority.

## Initial and progressive disclosure

`SBJAIConfiguration.knowledgeIntegration` is the single public policy entry point. The default prefers the static vocabulary projection (DataDefinition), including aliases, within measured provider capacity. If it cannot fit with response and discovery capacity reserved, the initial plan falls back directly to on-demand discovery. Explicit vocabulary or structural disclosures are not silently replaced. Vocabulary and structural topology are overlapping projections of the same semantics, not independent mandatory disclosures. Advanced initial disclosure choices associate the options with the selected projection. See [Public API](PublicInterfaces.md).

Discovery returns typed evidence through the existing communication contract. Resolved-path discovery uses approximate explicit keys and exact-path descriptions; the latter reveal declared nomenclature and child relationships. The legacy custom-provider discovery contract uses the same underlying catalog. The model receives actual evidence and may integrate it with its prior knowledge into a merged explanation in the existing inference cycle. That explanation is not itself authoritative evidence or a structural address. The model can request further descriptions when needed. A semantic explanation alone does not require current values. On a live source, path navigation can consult the current host snapshot for addressability; this is distinct from a request for actual values. Static source discovery uses only the metatype.

## Component ownership

| Component | Responsibility |
| --- | --- |
| [`SBJAIKnowledgeIntegration`](../Sources/SBJStructuredAI/Configuration/SBJAIKnowledgeIntegration.swift) | Public policy and associated disclosure options. |
| [`SBJKnowledgeIntegrationStrategy`](../Sources/SBJStructuredAI/KnowledgeIntegration/SBJKnowledgeIntegrationStrategy.swift) | Candidate selection, vocabulary projection contribution, context orientation and integration guidance. |
| SBJStructuredSemantics | Authoritative semantic catalog, projection, terminology consolidation and structural matching. |
| Static projector and encoder | Select declaration facets and represent typed projected data; no language interpretation. |
| Communication strategy and bridge | Typed exchanges, capability gating, resource measurement, tool results and session lifecycle. |
| Provider | Model inference, native registrations and actual measurements. |

The integration guidance is composed once into session instructions; the owning source is canonical. No per-prompt structural wrapper is added solely to encourage discovery. Application guidance and conversational tone remain application-owned. Provider-specific resource adaptation does not change the semantic contract.

## Evaluation

Deterministic tests cover candidate selection under measured budgets, resource-aware fallback, preservation of unwrapped user input and delivery of declaration evidence without runtime value reads on a type-only host. These tests cannot establish the model's understanding. Apple on-device acceptance must evaluate ordinary conversation, general domain explanation, alias reconciliation, declared relationships, extended nomenclature and merged explanations in context, without requiring a user to name the application. Runtime value retrieval and execution are distinct evaluations.

## Three questions about the same concept

Consider a role-playing character sheet. “What are hit points?” may be answered conversationally from general model knowledge. “What does our sheet track?” requires declaration evidence; a field from a familiar rules system is not evidence that this application implements it. “How many hit points does Mira have?” requires current instance evidence under the runtime capability contract. An absent defense rating is not zero and should not be guessed. A combined explanation can legitimately use trained knowledge and supplied nomenclature, but its prose is not a structural address, value or authorization.

Adding a field or alias should not force an application team to maintain a parallel AI schema. Static vocabulary and on-demand typed descriptions draw on the same declarations, with resource-aware disclosure rather than blindly shipping the entire model. This applies equally to an on-device provider with a constrained context and a larger provider using different tooling. Live evaluation should include ordinary unwrapped user questions and ambiguity, as well as model responses that combine general and application-specific knowledge. No deterministic test or proposed interaction in this example is a claim of live model acceptance.
