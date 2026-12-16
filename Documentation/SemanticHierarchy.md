# Semantic hierarchy

A product has meaning before it has a screen, a storage representation or a conversational interface. SBJFoundation separates the definition of that meaning from the mechanisms that distribute, inspect, edit and operate on it. The objective is a single source of truth for the application’s declared data definition: a shared account of what its information means, how it is organized and which operations and constraints are represented. Reports, editors and conversational interfaces consume that definition rather than maintaining competing versions. They need not use the same interface or representation, and the declared definition remains distinct from current instance values, external requirements and the behavior of the shipped product.

Chair is a running example of a hypothetical furniture product. Names, business rules and values below illustrate how an application could use the packages; they are not a furniture model supplied by the libraries. The shared recipe remains the canonical structural test model.

```mermaid
flowchart BT
    L["SBJLocalization<br/>What Chair means"]
    S["SBJStructure<br/>What information a Chair owns"]
    R["SBJStructuredReport<br/>Distribute the declared definition"]
    E["SBJStructuredEditor<br/>Inspect and edit through forms"]
    M["SBJStructuredSemantics<br/>Possession, references, operations"]
    A["SBJStructuredAI<br/>Interpret requests and orchestrate tools"]
    L --> S
    L --> R
    S --> R
    L --> E
    S --> E
    R --> E
    L --> M
    S --> M
    M -. intended consumer contract .-> A
```

Arrows here indicate the flow of meaning, not Swift package dependency direction. Report and Editor are complementary consumers of the definition, not prerequisites for Semantics. The dashed relationship is the intended semantic consumer boundary; see [Package dependencies](PackageDependencies.md) for the actual manifest graph. The semantic catalog, navigation and resolution are available independently; the ownership-operation and model integration design includes work not yet supported by the current API.

## 1. SBJLocalization — define meaning once

**Problem:** people across departments, external partners and software systems must agree on what Chair means, but each sees only part of the product. If the definition is duplicated in a database schema, API description, design file, test plan, help article and application code, each copy can drift. A translation alone does not solve that problem: it can faithfully translate the wrong definition.

Consider a furniture company that designs, manufactures and distributes chairs through its own applications and outside suppliers. A Chair may have different identifiers, names and useful attributes in each context. These are legitimate perspectives, not necessarily competing definitions.

| Participant | Concerns about Chair |
| --- | --- |
| Product owners | What qualifies as a chair, supported variants, lifecycle, terminology and intended business behavior. |
| Server-side developers | Stable identities, transport fields, persistence, units, compatibility, required values and authoritative validation. |
| Client-side developers | Contextual labels, supported actions, missing information, local formatting and synchronization. |
| UI/UX designers | Understandable labels, grouping, symbols, progressive disclosure, adaptive presentation and clear feedback. |
| Testers | Observable rules, boundary conditions, invalid inputs, equivalent states and acceptance criteria. |
| Security and privacy teams | Access boundaries, sensitive supplier information, allowed actions and auditability. |
| Legal and compliance teams | Safety claims, regulatory terminology, required disclosures, provenance and restrictions on use. |
| Marketing and sales | Product category, searchable names, descriptive copy and consistent customer terminology. |
| Manufacturing and vendors | Dimensions, tolerances, materials, part identifiers, unit conventions and agreed exchange definitions. |
| Support and accessibility specialists | Definitions understandable in context, assistive labels and hints, localized help and alternatives to visual-only meaning. |

A supplier might call the same model a seating unit, marketing might call it a dining chair, and a client screen might simply label it Chair. A title, a stable domain kind, aliases, explanatory text, symbols and accessibility information can express the useful distinctions without requiring every participant to redefine the business concept. A load-bearing specification must not acquire a new meaning because a screen changes its label. Conversely, a legal claim or vendor-specific specification is not automatically an alias for a universal Chair definition.

SBJLocalization supplies nomenclature and domain meaning as reusable, type-level and contextual declarations. A type can supply its own `SBJNomenclatureProviding.nomenclature`; a property overlays only the attributes that differ. `semanticType` identifies the kind of information independently of the contextual title. For example, a Chair definition might be reused by a property titled Dining Chairs, while preserving the semantic type Chair. The resolver derives a readable nominal type name where appropriate; explicit domain definitions take precedence. Keep shared meaning close to its authoritative declaration instead of copying descriptive strings into each consumer.

Humanization is a separate responsibility from storage: a chair's height might be represented internally in a canonical unit but displayed using the reader's preferred units and locale; unavailable height should not be presented as zero. Numeric precision, pluralization, localized text, symbols and accessible alternatives should convey the meaning faithfully. Contextual help and adaptable presentation can reuse this vocabulary without inventing new definitions. The package supplies mechanisms and contracts; an application still owns its translation resources, policies and context-specific decisions. It does not automatically reconcile external systems, grant security permissions or certify legal compliance.

Ultimately, the distributed product is the operational truth of what the company actually supplies and the software actually permits. A specification that contradicts shipped behavior is evidence of a defect or stale definition, not an excuse to ignore the discrepancy. Maintain definitions alongside the implementation, review changes with the affected departments and vendors, and distribute version-appropriate evidence. Single-sourcing reduces maintenance and makes disagreements visible; it does not eliminate the need to reconcile requirements, shipped versions and external contracts.

## 2. SBJStructure — attach meaning to information

**Problem:** a glossary cannot tell us what information a Chair actually owns, how it can be traversed, or whether an operation leaves it valid. A plain programming type supplies storage and type checks but often does not communicate the business interpretation of those values.

SBJStructure attaches nomenclature to actual declarations through generated metadata and typed access. A hypothetical Chair owns a model name, dimensions, an optional load rating and a collection of components. The definition expresses whole ownership relationships, including nested structures and alternative cases, rather than a list of unrelated fields. A component may itself own a material or finish. Type-level meaning is inherited and contextual property information specializes it. Structural metadata describes the declared shape; a current Chair instance supplies actual values and presence.

The distinction between programming constraints and business constraints is essential:

| Programming question | Business question |
| --- | --- |
| Is the components array empty? | Does this Chair contain sufficient information to be usable? A prototype may have meaningful dimensions before a parts list is available. |
| Is height a valid numeric value? | Is it an acceptable chair height under the relevant specification? |
| Are two stored Chair values structurally equivalent? | Are they the same commercial product, interchangeable products, or merely similar chairs? |
| Is a load rating absent? | Is the rating unknown, not applicable, or required before sale? The domain must define the distinction. |
| Can a stored property technically be mutated? | Is that change permitted by the domain and the caller's authorization? |

`isEmpty` is not the same as having no meaningful content. Structural equivalence compares complete logical stored information under the structural comparison contract; it is not business equivalence, identity or equality by appearance. Content checking, comparison and invariants are distinct contracts, supplied in the foundational libraries and applied to the structure. A Chair with an empty component list may still have content; two chairs with the same catalog identity may differ structurally in finish or private stored state.

Annotations, generated descriptors, key paths and typed access support deterministic inspection, traversal and search without depending on presentation. Existing construction policies, collection identity, mutation primitives, constraints, declared methods, validation and structural isolation support higher-level consumers. A declared invariant can optionally be executed to validate a Chair or a detached candidate after a change; an undocumented business rule is not automatically executable. Domain-defined construction and validation remain authoritative, and application authorization policy and persistence are separate concerns. SBJStructure also provides optional revision-bound transaction coordination: isolate a proposed Chair change, validate invariants, produce differences, enforce the host policy, obtain candidate-specific approval if required, and verify the atomic commit. The application supplies the policy, isolation and persistence. Direct local edits remain supported.

Together SBJLocalization and SBJStructure provide the declared data definition: what Chair means, what it owns, what values and operations the application exposes, and which rules are represented. They do not by themselves prove that every external contract or requirement has been modeled. See [Structure architecture](../Packages/SBJStructure/Documentation/Architecture.md).

## 3. SBJStructuredReport — distribute the definition

**Problem:** a correct code definition is still inaccessible to many of the people who need to review it. Manually maintaining an independent requirements spreadsheet or field catalog can recreate the very inconsistencies that single-sourcing was intended to prevent.

SBJStructuredReport produces a human-readable, distributable representation of the declared definition supplied by Localization and Structure. A Chair report can show the domain terms, contextual labels, property hierarchy, declared types, descriptions, constraints and annotations represented by the model. The programming declaration can remain available for engineers without being the only way to understand the information. The existing report design provides type-level reports and uses layout and presentation support to make the information suitable for distribution.

A product owner can check that load rating has the intended meaning; a vendor can review the dimensional specification; testers can identify declared validation boundaries; accessibility and legal reviewers can detect missing or inconsistent terminology. All are reviewing evidence generated from the same implementation rather than competing documents. A report should communicate what the code believes is true, including limitations, not assert that every business requirement is correct or implemented. Distribute the report corresponding to the relevant product version and reconcile differences through normal product maintenance.

This is a communication and review surface, not a runtime editing system or a guarantee of enforcement of every reported rule. See [StructuredReport](../Packages/SBJStructuredReport/README.md).

## 4. SBJStructuredEditor — make the definition interactive

**Problem:** developers and domain specialists need to inspect and exercise a model before a polished product interface exists. Hand-writing a form for every field and nested structure is expensive, duplicates labels and constraints, and makes it difficult to see the complete model during testing.

SBJStructuredEditor generates extensive form-oriented UI from the same nomenclature and structural metadata. A Chair editor can expose dimensions, optional ratings, components, alternative values, nested information and supported collection actions. It can use the available titles, descriptions, symbols, help, accessibility, validation and structural presentation conventions rather than a separate hand-maintained definition. The editor provides an interaction surface for exploring and changing actual information, subject to the model and host's capabilities.

This is useful as a prototype to evaluate the domain, an interactive testing and debugging tool, an in-house maintenance interface, or in suitable circumstances a production UI. A tester can exercise valid and invalid chair configurations; a product owner can inspect a proposed field grouping; a developer can investigate a nested component without implementing a bespoke screen. A purpose-built production experience may still be necessary for particular workflows, accessibility requirements or business needs. Generated UI is not a substitute for testing the interaction or for application-specific access policy.

Editor is a conventional visual interface. A direct binding already has a typed target and need not resolve a semantic path. When revision-bound editing is needed, the structural transaction coordinator is available independently of semantic resolution; integration into a particular editor is a consumer decision. It does not need to define an independent language for ownership or infer natural-language intentions. See [StructuredEditor](../Packages/SBJStructuredEditor/README.md).

## 5. SBJStructuredSemantics — express human concepts without a UI

**Problem:** a person does not ordinarily think of a chair as a Swift struct with Optional, Array, Dictionary and Set properties. They think of a chair as having a height, perhaps a load rating, and owning components such as legs and cushions. They refer to possessions by names or positions and expect actions appropriate to those relationships. A consumer that works only with storage types has to repeatedly translate those implementation details into human concepts.

SBJStructuredSemantics applies those concepts to the existing structure without requiring a user interface, language processing or scripting. It distinguishes declared meaning from a current occurrence. For example, the semantic type Chair tells us what an owned chair represents; an actual chair named Oak Dining Chair has current values. Describing the declared meaning of Chairs differs from obtaining the current inventory. A consumer explicitly requests which information it needs; the library does not decide the distinction from a sentence.

| Human ownership concept | Chair example |
| --- | --- |
| One named value | Chair has one height property. |
| Zero or one | Chair may have a load rating recorded. Establishing a rating should not require a separate user-visible creation operation. |
| Zero or many | Chair owns components, accessories or finishes. |
| Name reference | A component may be called Front Leg; names may repeat. |
| Ordinal reference | When position is meaningful, the third component is ordinal 3, independently of the implementation index. |
| Permitted operations | Assign a height, establish a rating, add a component, remove a component, clear a possession or change an allowed position. |

The current implementation supplies semantic catalogs, exact navigation, bounded weighted partial-key resolution, compact grouped alternatives preserving dependent ownership, typed value conversion, semantic method discovery and vocabulary projection. Partial keys may omit intermediate owners or appear in a different order; ranking measures structural correspondence rather than intent. Case-insensitive comparison and explicitly applicable trimming are the extent of lexical adaptation. It must not parse prose, repair spelling, invent synonyms, perform semantic language search or run scripts. Exact execution addresses remain canonical and ambiguous names must not select an arbitrary member.

The broader ownership-specific operation design includes one-based ordinals, bounded member-reference disclosure, construction policy reuse and permitted human operations such as write, remove, insert and move. Those concepts describe the intended contract; not all are implemented by the current library. Likewise, configurable programmer-defined structural priority (ownership-first versus sibling-first) is a planned strategy, not an implicit depth penalty in the current matcher. Bounds, completeness and uncertainty must remain explicit. A semantic address is not permission to change a Chair. Semantic operations select typed transformations; live-document transaction coordination belongs to SBJStructure, with host-supplied authorization and persistence. The semantic operation retains responsibility for member identity and address continuity.

Two existing features require separate architectural review:

- **Swift Code Encoding** is primarily a development aid for exporting runtime structure instances as Swift initializer calls that can be reused in source code. Its appropriate home may be StructuredReport or another developer-facing facility. Source generation is not a prerequisite for semantic navigation or natural-language interaction.
- **Structural Search** originated as a conventional lexical search facility. It needs to be reconsidered against the newer semantic model: declared meaning, ownership relationships, contextual nomenclature and deterministic matching. That review must distinguish lexical search, semantic resolution and model-mediated interpretation rather than treating them as interchangeable. It does not imply introducing an LLM dependency into StructuredSemantics.

See [Semantics architecture](../Packages/SBJStructuredSemantics/Documentation/Architecture.md) and [Ownership](../Packages/SBJStructuredSemantics/Documentation/Ownership.md).

## 6. SBJStructuredAI — integrate model and application domain knowledge

**Problem:** language models can interpret natural language and contribute domain knowledge, but their answers cannot establish application truth. SBJStructuredAI bridges probabilistic interpretation with deterministic semantic access and execution. This limits the consequences of hallucination without eliminating it.

The primary target is Apple's private, resource-limited on-device model. Local inference reduces network, privacy, latency and third-party service dependencies. Larger remote models do not eliminate hallucination. Provider-independent contracts accommodate other models without redefining application semantics; current live acceptance focuses on Apple.

The strategy-centric design adapts knowledge disclosure, instructions, communication, tooling and encoding to the model and application. Resource management bounds the interaction. Application-defined conversational tone and presentation remain independent of these strategies.

Application knowledge comprises addressing vocabulary, aliases, structural relationships, extended nomenclature and runtime values. The model combines its inherent domain knowledge with declared meaning, using vocabulary-first disclosure and further discovery as needed. Declared structure overrides inferred relationships; nomenclature refines their meaning. Current values and execution outcomes require authoritative evidence. A merged explanation is not a structural address or proof of current state.

For example:

- “What is a chair?” draws on inherent domain knowledge.
- “What information describes a chair?” integrates declared meaning and structural discovery without reading current values.
- “Describe my Oak Dining Chair” requires current information about a particular occurrence.
- “Remove the third chair” requires an unambiguous address, a permitted operation and a verified outcome.

The user need not select the knowledge source. SBJStructuredAI owns interpretation and knowledge integration; SBJStructuredSemantics supplies deterministic projections, resolution and semantic operations; SBJStructure coordinates transactions. The host owns authorization, live state and persistence. Resolution alone does not grant permission to mutate.

See [Domain knowledge integration](../Packages/SBJStructuredAI/Documentation/KnowledgeIntegration.md). The effectiveness of model integration remains under active acceptance testing.

```mermaid
sequenceDiagram
    participant U as Person
    participant A as Model interaction
    participant M as Semantic operations
    participant S as Structure and application
    U->>A: Describe my Oak Dining Chair
    A->>M: Resolve structured keys
    M->>S: Inspect declared and current information
    S-->>M: Typed evidence
    M-->>A: Candidate addresses
    A->>M: Read selected exact address
    M->>S: Access current information
    S-->>M: Current values
    M-->>A: Bounded evidence
    A-->>U: Human-readable description
```

This sequence describes the intended responsibility boundary, not a claim that the current consumer integration or every collection operation has been implemented. Native model availability, context limits and host capabilities determine the operations that can actually be offered. See [StructuredAI](../Packages/SBJStructuredAI/README.md).

## The shared result

One Chair definition supports human review, conventional editing, deterministic semantic access and model-mediated interaction. The layers solve different problems without each redefining the product. The delivered product and its implemented behavior remain the evidence against which definitions are maintained and validated.

## Shared transaction boundary

```mermaid
flowchart TD
    E[Direct typed editing] --> T[SBJStructure transaction]
    M[Semantic operation] --> T
    T --> V[Isolation, validation, differences]
    V --> P[Application policy and atomic persistence]
    P --> O[Verified outcome or indeterminate failure]
```

For a Chair material change the transaction guarantees are the same regardless of request origin. Structural writability, business validity and application permission remain separate. This diagram describes the shared architectural contract, not completed integrations into every consumer. See [Structural transactions](../Packages/SBJStructure/Documentation/StructuralTransactions.md).
