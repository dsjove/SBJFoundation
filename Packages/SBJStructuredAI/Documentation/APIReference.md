# API reference


The normative [Design principles](DesignPrinciples.md) govern this implementation.

This is a source-linked guide to the main public interfaces, rather than a generated symbol graph. The linked Swift declarations are authoritative for complete signatures, platform availability, generic constraints and default arguments. Start with [Integration](PublicInterfaces.md) for usage and [Architecture](Architecture.md) for strategy selection.

## Construction and host integration

- [SBJAIAvailability](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift): Assistant construction, language-model selection, availability.
- [SBJLanguageModelSelection](../Sources/SBJStructuredAI/Core/SBJLanguageModelSelection.swift): Native and external provider selection.
- [SBJAssistantDocumentAccess](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift): Live read and atomic content commit, or explicitly read-only access.
- [SBJAIConfiguration](../Sources/SBJStructuredAI/Core/SBJAIConfiguration.swift): Reusable policy, nested structure/reasoning settings, and callbacks.
- [SBJAssistantDocument](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift): Document identity, revision, root value and editability.
- [SBJAssistant](../Sources/SBJStructuredAI/Core/SBJAssistant.swift): Complete application-facing assistant protocol.
- [SBJAICommandExecution](../Sources/SBJStructuredAI/Core/Commands/SBJAICommandExecution.swift): External command selection, host resolution, review, dispatch and acknowledgment. See [External commands](ExternalCommands.md).
- [SBJAssistantCoordinating](../Sources/SBJStructuredAI/Core/SBJAssistantCoordinating.swift): Host lifecycle.
- [SBJAssistantPresenting](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift): Presentation state, actions and export.
- [SBJAssistantState](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift): Availability and UI policy.
- [SBJAssistantView](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift): Reusable SwiftUI conversation view.
- [SBJAssistantViewOptions](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift): Presentation features.
- [SBJAssistantNomenclature](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantNomenclature.swift): Shared presentation terminology, symbols and accessibility metadata.
- [SBJAssistantAuditTurn](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantAuditTurn.swift): Session-local, Codable communication evidence per turn, exposed through `SBJAssistantPresenting.communicationAudit`.
- [SBJAssistantFeedback](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift): Feedback and diagnostic events.
- [SBJAssistantMessage](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift): Conversation message with separate answer text and optional retrieved evidence.
- [SBJAssistantShortcut](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift): Structured reply choices.

## Provider and reasoning

- [SBJAIBackend](../Sources/SBJStructuredAI/Core/Backend/SBJAIBackend.swift): Backend, session tools, history, token metrics.
- [SBJAIProviderTools](../Sources/SBJStructuredAI/Core/Tools/SBJAIProviderTools.swift): Portable tool registration and execution.
- [SBJLanguageModelExtensions](../Sources/SBJStructuredAI/AppleFoundationModel/SBJLanguageModelExtensions.swift): Optional native-model preparation and metrics.
- [SBJAIReasoningStrategy](../Sources/SBJStructuredAI/Core/Reasoning/SBJAIReasoningStrategy.swift): Reasoning selection and guided provider capability.
- [SBJAIGuidedInterpretation](../Sources/SBJStructuredAI/Core/Reasoning/SBJAIGuidedInterpretation.swift): Interpretation protocol, request, runtime member hints, full descriptive metadata, decision and validation.
- [SBJAIMethodSemantics](../Sources/SBJStructuredAI/Core/Semantics/SBJAIMethodSemantics.swift): `SBJAIMethodIntent`, `SBJAIMethodAuthorization`, `SBJAIMethodSignature`, and the internal deterministic execution bridge. See [Semantic methods](SemanticMethods.md).
- [SBJAIGuidedConversation](../Sources/SBJStructuredAI/Core/Reasoning/SBJAIGuidedConversation.swift): Bounded semantic history.

## Structure and matching

- [SBJStructuralEncoding](../Sources/SBJStructuredAI/Core/StructuralEncoding/SBJStructuralEncoding.swift): Encoding protocol and instruction inspection.
- [SBJJSONSchemaStructuralEncoding](../Sources/SBJStructuredAI/Core/StructuralEncoding/JSONSchema/SBJJSONSchemaStructuralEncoding.swift): JSON Schema representation.
- [SBJYAMLStructuralEncoding](../Sources/SBJStructuredAI/Core/StructuralEncoding/YAML/SBJYAMLStructuralEncoding.swift): YAML representation.
- [SBJExpandedKeyPathEncoding](../Sources/SBJStructuredAI/Core/StructuralEncoding/ExpandedKeyPaths/SBJExpandedKeyPathEncoding.swift): Expanded path representation.
- [SBJSemanticReadSnapshot](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift): Catalog, projected structure and live values.
- [SBJSemanticReadResult](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift): Typed read outcomes.
- [SBJSemanticValue](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift): Semantic data values.
- [SBJStructuralChangeSummary](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift): Reviewed change summary.
- [SBJAISemanticIndex](../Sources/SBJStructuredAI/Core/SemanticSearch/SBJAISemanticIndex.swift): Declaration index, ranked candidates, full declaration-template metadata and the separate guided method projection.
- [SBJAISemanticMatching](../Sources/SBJStructuredAI/Core/SemanticSearch/SBJAISemanticMatching.swift): No-service and delegated embedding provider interfaces.

## Evaluation

- [SBJAIEvaluation](../Sources/SBJStructuredAI/Core/Evaluation/SBJAIEvaluation.swift): Retrieval, single-turn and conversation cases.
- [SBJAIEvaluationMatrix](../Sources/SBJStructuredAI/Core/Evaluation/SBJAIEvaluationMatrix.swift): Configurations, scenarios, matrix runner and report.
- [SBJAIEvaluationMatrixChecks](../Sources/SBJStructuredAI/Core/Evaluation/SBJAIEvaluationMatrixChecks.swift): Evidence expectations and checks.
- [SBJAIEvaluationSummary](../Sources/SBJStructuredAI/Core/Evaluation/SBJAIEvaluationSummary.swift): Aggregate measurements.
- [SBJAIEvaluationComparison](../Sources/SBJStructuredAI/Core/Evaluation/SBJAIEvaluationComparison.swift): Paired comparisons.
- [SBJAIEvaluationInference](../Sources/SBJStructuredAI/Core/Evaluation/SBJAIEvaluationInference.swift): Host-visible generation observations.


## Guided address and result contract

`SBJAISemanticIndex.Candidate.address` is the optional realized address; `selectedPath` returns it or the declaration template. `SBJAIInterpretationRequest.Declaration.address` is the selectable address; `unresolvedMemberPositions` identifies remaining slots. `historicalAddresses` provides checked reference availability. Custom providers may use `numberedDecision` to map a row and unresolved selectors to an `SBJAIReasoningDecision`; `selectedAddress` and exact selectors preserve the selected keys. `responseMode` distinguishes direct presentation from model composition (omitted selects model composition). `SBJAssistantMessage.executionResult` carries the host result separately from generated `text` and diagnostic `evidence`. Exhaustive switches over interpretation errors should account for unavailable addresses; language-derived scope mismatch errors are not part of the structural contract.
