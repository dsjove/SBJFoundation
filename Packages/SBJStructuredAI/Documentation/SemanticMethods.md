# Semantic methods

The normative [Design principles](DesignPrinciples.md) govern this implementation.

StructuredAI is a consumer of the semantic interface provided by SBJStructure. A property exposes information or a state assignment; a method represents a parameterized computation or a domain operation. Both can carry application-owned nomenclature. The language model interprets a request, but Swift resolves its receiver, decodes arguments, invokes the actual implementation for local methods and reports the outcome. External operations use a distinct host command boundary. The model does not implement the business rules.

## Prefer properties

Expose a stored or computed property whenever it represents a meaningful value. A writable computed property may implement complex domain behavior in its setter; this does not require exposing a method. For example, a model can expose a damage value or health percentage through properties. Use methods when the operation naturally requires parameters, has a result dependent on those parameters, or cannot reasonably be expressed as a state assignment. The same domain implementation should serve the editor, gameplay controls and the assistant.

## Defining a method

SBJStructure derives supported method signatures from ordinary Swift declarations. The existence of method nomenclature opts a supported method into the semantic catalog. Parameter nomenclature comes from the method nomenclature's `children`, keyed by the local Swift parameter name. No AI-specific annotation or duplicate operation registry is required. Unsupported signatures and methods without nomenclature are not exposed by SBJStructure.

For example, the debug recipe sample exposes `projectedPreparationMinutes(forBatches:overlap:)` for a parameterized calculation, and `scaleRecipe(toServings:)` for a coordinated change to servings and ingredient quantities. The latter's child nomenclature describes `count`, the local name of the `toServings` argument. The implementation and validation belong to the recipe, not the assistant.

## Discovery and argument interpretation

Guided reasoning retrieves from `SBJSemanticReadSnapshot.guidedSemanticIndex`, which adds semantic methods to the existing property index. Methods do not appear as stored values or change the property schema. `SBJAISemanticIndex.method(for:)` maps a signature-qualified method path to an authoritative `SBJStructuralSemanticMethod`. The path identifies the overload within its receiver; it is not a persistent identity across source changes. The index includes method titles, aliases, descriptive text, and parameter terminology. Nested receivers retain their collection-member slots. A method can be described without resolving a live receiver, even when invocation is not authorized.

A custom `SBJAIInterpretationStrategy` receives `Declaration.method`, an optional `SBJAIMethodSignature` with the parameter names, display types, nomenclature and structurally compatible intents (not execution permission). The Apple adapter projects this information alongside the numbered property declarations and applies the ordinary context budget. Model-facing types are descriptive only. Argument decoding always uses the declared Swift metatypes in SBJStructure.

| Decision action | Intent | Result |
| --- | --- | --- |
| `invokeMethod` | `.calculate` | Declared `.calculation` with a return value; report the actual result. |
| `previewMethod` | `.preview` | Declared `.documentMutation` evaluated on an isolated candidate; report projected changes, never persist. |
| `proposeMethod` | `.propose` | Declared `.documentMutation` evaluated once to prepare an approval-gated candidate. |
| `proposeCommand` | `.command` | Declared `.externalCommand`; prepare an exact command review without invoking the method or dispatching equipment. |
| `readDescription` | No invocation | Return complete declared method and parameter nomenclature. |

Use the selected declaration path and existing member selectors. `SBJAIReasoningDecision.value` holds an ordered JSON argument array for method and command actions. Supply every declared argument, including explicit `null` for a nil optional, or `[]` for a zero-argument method. For the preparation-time example, `[3,false]` represents three sequential batches. The bridge requires `Decodable` argument types. It does not evaluate Swift source or default expressions, infer a type from text, or invent omitted arguments. A method's returned value is rendered through the normal structural value adapters; unreadable results are not presented as actual data. Invocation or decoding failure is surfaced rather than rerunning the operation automatically. Property reads and writes continue to use their existing contracts.

## Execution authority

Discovery is not permission. By default `SBJAIConfiguration.Reasoning.methodAuthorization` denies every method execution intent. This is a host-supplied main-actor closure receiving the canonical method and requested intent. It should be a side-effect-free decision using the method's receiver type, owner path and full overload identity as appropriate. It is evaluated by the host for the execution policy and rechecked immediately before invoking a method. The interpreter may identify an unauthorized request accurately; execution returns a terminal denial without invoking the method or proposing a change.

For example, a recipe application could authorize selected root methods:

```swift
let configuration = SBJAIConfiguration(
    domainInstructions: "Assist with the current recipe.",
    reasoning: .init(
        strategy: .guided,
        semanticMatching: SBJAILexicalSemanticMatching(),
        methodAuthorization: { method, intent in
            guard method.ownerPath.isEmpty,
                  ObjectIdentifier(method.ownerType) == ObjectIdentifier(Recipe.self)
            else { return false }
            switch (method.definition.sourceName, intent) {
            case ("projectedPreparationMinutes", .calculate),
                 ("scaleRecipe", .preview),
                 ("scaleRecipe", .propose):
                return true
            default:
                return false
            }
        }
    )
)
```

`Recipe` represents an application type; this example assumes those names have only the reviewed overloads. If overloads exist, also check `method.definition.identifier`. Do not use a policy that authorizes all nonmutating methods merely because they lack the `mutating` keyword.

### Mutability and side effects

Swift's receiver mutability is structural information, not a proof of purity, isolation or authority. SBJStructure supplies the declared `SBJStructuralMethodEffect`: `.calculation`, `.documentMutation`, `.externalCommand`, or `.unspecified`. The local method executor permits only the first two categories, and only with host authorization. External commands require a separate command handler and review; unspecified effects are never executed. The declared contract and authorization must guarantee no external effects, including on failure. The document's explicit isolation contract detaches mutable state before invoking a method. Arguments and results must not share mutable live state.

A calculation must leave the isolated receiver unchanged. Preview and proposal require a writable receiver and a declared document mutation; proposal additionally requires document editing permission and persistence. A preview can run on a read-only document because it does not stage or save changes. External commands and unspecified effects cannot execute through the local method interface. See [External commands](ExternalCommands.md) for the separate review, dispatch and acknowledgment lifecycle.

## Review and persistence

An authorized calculation or preview reports its actual result directly, avoiding an unnecessary synthesis pass that might invent domain behavior. The method receives typed arguments and a receiver resolved by SBJStructure against the current root. Ambiguous member names require clarification, not arbitrary member selection.

An isolated document mutation returns a candidate root and typed structural differences from SBJStructure. StructuredAI renders those actual differences, including computed consequences, in a bounded review summary. Overlarge summaries are rejected rather than truncated. The authorizing host must ensure every material change is represented in the projection; the summary is not a general-purpose audit of hidden or external state. Approval saves the exact prepared root through the existing revision-checked persistence callback. It does not execute the method a second time. Rejection or invalidation discards the candidate. A method proposal cannot persist without explicit approval. The host's persistence callback remains responsible for atomic identity/revision validation.

## Strategy and scope

Semantic methods are supported by guided and custom-guided reasoning. Autonomous native tools retain their property and collection operations; they do not expose method invocation. Method authorization defaults to denial. The library does not add domain-specific methods, infer game rules or require methods for ordinary computed properties. See [Architecture](Architecture.md), [Public interfaces](PublicInterfaces.md), and [Adaptive context](AdaptiveContext.md).
