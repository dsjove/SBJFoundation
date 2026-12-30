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

`SBJAIConfiguration.knowledgeIntegration` is the single public policy entry point. For the target Apple on-device LLM and large SBJStructure use case, the default injects a vocabulary-style DataDefinition, including aliases. This is a default, not a framework-wide requirement. Applications may instead select discovery, or vocabulary-preferred integration that falls back directly to discovery when the configured admission reserve cannot fit. Explicit nonautomatic disclosures are not silently replaced. The three supported policies share the same YAML DataDefinition inclusion options where vocabulary is selected. Structural hierarchy is selected through the structural inclusion parameter, not a separate initial projection. Outline, catalog and complete projections remain available internally for inspection, not session registration. See [Public API](PublicInterfaces.md).

Discovery returns typed evidence through the existing communication contract. Resolved-path discovery uses approximate explicit keys and exact-path descriptions; the latter reveal declared nomenclature and child relationships. The model receives actual evidence and may integrate it with its prior knowledge into a merged explanation in the existing inference cycle. Names outside the disclosed vocabulary remain valid discovery input. The model may use word forms, synonyms and disclosed aliases to reformulate approximate keys in a subsequent resolve call; exact address operations do not substitute vocabulary. That explanation is not itself authoritative evidence or a structural address. The model can request further descriptions when needed. A semantic explanation alone does not require current values. On a live source, path navigation can consult the current host snapshot for addressability; this is distinct from a request for actual values. Static source discovery uses only the metatype.

Integration guidance is composed once into session instructions. No per-prompt structural wrapper is added solely to encourage discovery. Application guidance and conversational tone remain application-owned.

## Evaluation

Deterministic tests cover candidate selection under measured budgets, resource-aware fallback, preservation of unwrapped user input and delivery of declaration evidence without runtime value reads on a type-only host. These tests cannot establish the model's understanding. Apple on-device acceptance must evaluate ordinary conversation, general domain explanation, alias reconciliation, declared relationships, extended nomenclature and merged explanations in context, without requiring a user to name the application. Runtime value retrieval and execution are distinct evaluations.

## Three questions about the same concept

Consider a role-playing character sheet. “What are hit points?” may be answered conversationally from general model knowledge. “What does our sheet track?” requires declaration evidence; a field from a familiar rules system is not evidence that this application implements it. “How many hit points does Mira have?” requires current instance evidence under the runtime capability contract. An absent defense rating is not zero and should not be guessed. A combined explanation can legitimately use trained knowledge and supplied nomenclature, but its prose is not a structural address, value or authorization.

Adding a field or alias should not force an application team to maintain a parallel AI schema. Static vocabulary and on-demand typed descriptions draw on the same declarations, with resource-aware disclosure rather than blindly shipping the entire model. This applies equally to an on-device provider with a constrained context and a larger provider using different tooling. Live evaluation should include ordinary unwrapped user questions and ambiguity, as well as model responses that combine general and application-specific knowledge. No deterministic test or proposed interaction in this example is a claim of live model acceptance.


## Possible later tuning

Domain- or capability-focused filtering of the initial vocabulary may reduce static registration cost. This is an investigation, not a current policy: declared information omitted from initial vocabulary must remain discoverable and vocabulary selection must not grant or restrict structural authority. Measure against the unchanged vocabulary disclosure using matched model, domain and requests before adopting such filtering. Do not filter vocabulary merely to compensate for tool registration cost or a single inference failure.
