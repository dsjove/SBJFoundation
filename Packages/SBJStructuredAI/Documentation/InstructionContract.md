# Instruction contract

The [Design principles](DesignPrinciples.md) govern all model-facing stages. The bridge and actor validate structured fields without interpreting human language.

## Required sequence

1. Interpret the current human request in its conversational context; resolve references and determine intent. Ask the human only if intent is uncertain.
2. Identify the target and information needed. Use nomenclature and optional advisory ranking. Ask the actor for missing structural knowledge.
3. Select the operation, then its address and arguments. A request for change remains a change request irrespective of authority. A read does not accept a replacement.
4. Check the operation contract. Continue from discovery or correct an actual recoverable protocol failure. Do not retry denials or unchanged failed requests.
5. Report authoritative evidence and outcomes. The actor alone resolves, validates and executes. Human confirmation is mandatory for document mutations, after isolation, invariants and actual differences have been evaluated; commit requires revalidation. External commands have a separate human-reviewed dispatch lifecycle.

## Guided operation contract

The numbered row IDs are local to the actual provider projection. Zero is reserved for the path-independent actions and root inspection. Concrete addresses bind selected keys mechanically; a separate member inference pass supplies only unresolved slots. Metadata and template inspection do not require live member resolution.

| Action | Target | Arguments | Outcome |
| --- | --- | --- | --- |
| respond | 0 | detail = response; value empty | Direct answer without document access |
| requestClarification | 0 | detail = question; value empty | Human clarification |
| searchStructure | 0 | detail = concept; value empty | Discovery continuation |
| inspectStructure | parent row or 0 | pageOffset = integer; detail and value empty | Declaration page, continue |
| discoverMembers | live collection row | pageOffset = integer; detail and value empty | Member page, continue |
| readValue | value row | short purpose; value empty | Current evidence |
| readDescription | declaration or method row | short purpose; value empty | Nomenclature and metadata |
| count | collection or optional row | short purpose; value empty | Count (optional wrapper semantics apply) |
| presence | optional row | short purpose; value empty | Optional state |
| list | collection row | short purpose; value empty | Keys |
| mutateValue | value row | value = proposed scalar; short purpose | Validated proposal or denial |
| invokeMethod | method row with calculate intent | ordered JSON argument array | Authoritative calculation |
| previewMethod | method row with preview intent | ordered JSON argument array | Isolated projected result, not applied |
| proposeMethod | method row with propose intent | ordered JSON argument array | Reviewed document candidate |
| proposeCommand | method row with command intent | ordered JSON argument array | Reviewed external command request |

Guided continuation results are exposed as `SBJAIInterpretationRequest.exchange`, with a typed page (path, offset, total, nextOffset, declarations or members), semantic search count or recovery diagnostic. A missing nextOffset marks the final page. Custom strategies may continue to use the legacy feedback string and decimal detail offset; new strategies should use `pageOffset`. Productive discovery does not consume the recovery-failure allowance. Total exchanges, repeated decisions and the cooperative deadline still bound the workflow.

Method instructions are included when the catalog contains methods. Method overload IDs and declared intents establish structural compatibility, not execution authority. Supply every argument, including null for optional nil and [] for zero arguments. Guided reads terminate selection; direct mode presents evidence, compose mode reasons over it. For hypothetical arithmetic request fresh evidence and compose the calculation, not a mutation. General multi-read guided reasoning and guided collection editing remain unsupported. Optional typed replacement extraction is a separate existing strategy; its instructions explain use of fresh evidence for relative changes, without extending the default combined strategy's capabilities.

## Native operation contract

The full and reduced representations share `SBJSessionInstructions.nativeOperations`. Native tool descriptions and argument guides are shared by Apple and portable provider schemas. Native tools do not expose guided method or external command operations.

| Operation | Required information | Outcome |
| --- | --- | --- |
| findPaths | field concept | Ranked advisory address candidates |
| discoverStructure | declaration path and offset | Declaration page |
| findMembers | live collection path, query, offset | Member page; empty query enumerates |
| readKeys | live collection path | Member keys |
| readDescription | metadata path | Nomenclature and constraints |
| readValue | live path | Current evidence |
| readCollectionState | collection or optional path | Count or state |
| mutateValue | leaf path and replacement text | Proposal, waits for actual review outcome |
| mutateCollection | collection path, operation, applicable arguments | Count or reviewed edit |

Canonical collection verbs and arguments are described in `SBJAIToolArgumentGuide.operation`: count/countMembers, add, insert, remove, replace, move, duplicate, clear, put, set, clearOptional. The target type controls structural compatibility. The actor interprets these protocol verbs, not the original human language. Use the member key for existing elements or raw dictionary keys for insertion/put; positions are one-based. Omit unused arguments. Creation can use a supported default value. Only one reviewed native change is allowed per turn.

## Specialized generation stages and schema guidance

`SBJAIWorkflowInstructions.member`, `.replacement` and `.synthesis` state the limited goal of each stage, the evidence it may use and its result. None performs an operation. Apple `@Guide` descriptions align the action, row ID, replacement/argument value, detail and response mode with the guided request contract. Native field descriptions specify live paths versus metadata paths, pagination and operation-dependent arguments. JSON Schema, YAML and expanded key-path guidance applies schema answer formatting only to schema questions. Domain instructions remain supplied by the application.
