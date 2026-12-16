# Semantic hierarchy
*From Localized Strings to AI Integration*

The Oak Dining Chair is nearly ready for the catalog. Its dimensions are in, the components are listed, and the box for load rating is blank. Can we publish it?

It’s a simple question until we try to answer it. What does the supplier mean by “load rating”? Does the catalog allow us to leave it blank? If it does, can we still offer the chair for sale? And what should an assistant tell a customer who asks how much weight this particular chair can hold?

We’d like the people answering those questions to be working from the same definition of Chair. In SBJFoundation, we declare that definition alongside the implementation. We can then hand it to a reviewer, build a form from it, or use it to answer a question about a chair in the catalog. Each use asks something different of the definition.

The furniture company and its rules are hypothetical. The libraries supply the machinery for describing a product. The shared recipe remains the canonical structural test model.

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

Read the arrows from the bottom up to follow how meaning travels. Once we’ve described Chair, we can generate a report, build an editor or navigate the definition directly. We can use semantic navigation without building either of the other two. The dashed connection shows where model interaction is intended to fit. Some ownership operations and model integrations are still in development. For the actual Swift manifest graph, see [Package dependencies](PackageDependencies.md).

## 1. SBJLocalization — define meaning once

**Problem:** people across departments, external partners and software systems must agree on what Chair means, but each sees only part of the product. If the definition is duplicated in a database schema, API description, design file, test plan, help article and application code, each copy can drift. A translation alone does not solve that problem: it can faithfully translate the wrong definition.

Start with the supplier’s specification. It calls our chair a “seating unit.” Marketing lists it under “Dining Chairs.” On an order form, “Chair” may be all the customer needs to see. We can live quite happily with three names. We’re in trouble if two people use the same name for measurements taken under different conditions.

Who gets a say in what Chair means? Quite a few people, as it turns out.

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

Suppose the supplier gives us a figure from a load test. Can we put that number in the catalog as the maximum weight a customer can safely put on the chair? We need someone who understands the specification to settle that question. Adding an alias would only make it easier to find the number.

Once we agree on the meaning, where do we put it? The Chair type can describe itself through `SBJNomenclatureProviding.nomenclature`. A property that groups chairs for the dining room can supply the title “Dining Chairs” and inherit the rest. Its `semanticType` still identifies Chair. The resolver can derive a readable name from the type when that’s enough. An explicit domain definition takes precedence.

That small distinction pays off when we change the catalog. We can rename a section without changing what it contains. We can also share the explanation of a rating across the form, contextual help and an accessible description, while choosing a symbol or a shorter label where space is tight.

Now consider the chair’s height. We can store one measurement and show it in the reader’s preferred units, with appropriate precision and localized wording. If the measurement hasn’t arrived, displaying zero would tell the reader something quite specific and quite wrong. Deciding how to express an unavailable value is part of making the information human-readable. The application supplies its translations and presentation policies, including how it handles plurals and accessible alternatives.

The company still has to check its terminology against supplier agreements and legal requirements. If the shipping app presents a test result as a safety claim, we need to look at the version customers actually received, reconcile the discrepancy with the people involved and correct the definition or its use. Shared vocabulary gives us a place to make that correction. It can’t certify compliance, reconcile outside systems or grant access.

## 2. SBJStructure — attach meaning to information

**Problem:** a glossary cannot tell us what information a Chair actually owns, how it can be traversed, or whether an operation leaves it valid. A plain programming type supplies storage and type checks but often does not communicate the business interpretation of those values.

We can now explain a load rating to someone looking at the catalog. We still can’t tell them whether the Oak Dining Chair has one.

To answer that, we need two things. The Chair declaration tells us where a rating belongs and that it may be absent. The particular Chair we open tells us whether anyone has entered it. SBJStructure connects the vocabulary to those declarations through generated descriptors and typed access.

We can follow the same trail further into the chair. If we want the finish on a front leg, we start with the chair’s components, find the leg and inspect its finish. The owner matters. A finish on the frame can differ from the finish on the leg. The structure preserves those relationships through nested values, collections and alternative cases.

Once we can inspect the chair, it’s tempting to answer business questions with whatever check is easiest to write. Consider how often that would answer a slightly different question.

| Programming question | Business question |
| --- | --- |
| Is the components array empty? | Does this Chair contain sufficient information to be usable? A prototype may have meaningful dimensions before a parts list is available. |
| Is height a valid numeric value? | Is it an acceptable chair height under the relevant specification? |
| Are two stored Chair values structurally equivalent? | Are they the same commercial product, interchangeable products, or merely similar chairs? |
| Is a load rating absent? | Is the rating unknown, not applicable, or required before sale? The domain must define the distinction. |
| Can a stored property technically be mutated? | Is that change permitted by the domain and the caller's authorization? |

Take the prototype we measured before the parts list arrived. Its components collection passes `isEmpty`, yet we’d be sorry to lose the measurements. A content check lets the domain say what’s worth keeping. A structural comparison asks whether two values agree across all logical stored information covered by the comparison contract, including private state. Even two chairs with the same catalog identity can differ there.

Now suppose our company allows a draft to omit the rating but requires one before sale. Making the rating optional handles the draft. What stops us from offering it for sale too soon? We have to express that rule as an executable invariant and arrange to check it when the chair changes. A note in the supplier agreement won’t run when we press Save.

The form and other consumers can follow the same annotated declarations and key paths to find a property, inspect its constraints and discover declared methods. When adding a component, they can use the model’s construction policy and typed mutations. When editing it later, collection identity helps them keep track of which component they’re changing.

We can check an invariant on a local edit or try the proposed change on an isolated copy. If other people can edit the live catalog, we’ll also need to know whether the chair has changed since we opened it. We’ll come back to that when we follow an edit through to a save.

Together, SBJLocalization and SBJStructure describe what the application knows about Chair. How do we find out whether we left something out? See [Structure architecture](../Packages/SBJStructure/Documentation/Architecture.md) for the underlying contracts.

## 3. SBJStructuredReport — distribute the definition

**Problem:** a correct code definition is still inaccessible to many of the people who need to review it. Manually maintaining an independent requirements spreadsheet or field catalog can recreate the very inconsistencies that single-sourcing was intended to prevent.

Imagine handing the product owner a report that says “Load rating — optional.” She circles *optional* and writes, “Even when it’s for sale?”

That’s exactly the kind of question we want the report to provoke. SBJStructuredReport lays out the Chair type so a reviewer can follow the property hierarchy, read the labels and descriptions in context, and see which types, constraints and annotations the application declares. An engineer can refer back to the declaration. A supplier can go straight to the dimensions and check the units.

If the only thing we’ve declared is an optional rating, the reviewer has spotted a gap. If we’ve also declared a rule about offering a chair for sale, the tester has a useful next question. What actually happens when we try it?

Generate the [report](../Packages/SBJStructuredReport/README.md) from the version under review. It describes the type in that version. To see what happens with a particular unrated chair, we need to open one.

## 4. SBJStructuredEditor — make the definition interactive

**Problem:** developers and domain specialists need to inspect and exercise a model before a polished product interface exists. Hand-writing a form for every field and nested structure is expensive, duplicates labels and constraints, and makes it difficult to see the complete model during testing.

Let’s open the Oak Dining Chair, leave the rating blank and try to offer it for sale. Does the model accept the change? If it refuses, can the person using the form tell what to fix?

With SBJStructuredEditor we can try that before anyone has designed the catalog screen. The generated form takes its field names, help, symbols and accessibility information from the declarations we’ve already reviewed. We can enter a rating, clear it and try again. If the problem turns out to be a missing finish on a component, we can follow the form down to that component, inspect the alternatives and use the collection actions the model and host support.

A developer might use that form for an afternoon to track down a validation failure. The catalog team might keep it as their maintenance interface. Whether it belongs in the customer-facing product depends on how well the interaction works for customers, including those using assistive technology. The application still controls who can make changes.

There’s a useful shortcut here. When we type into the rating field, the form already knows exactly which chair and which property we mean. Its binding has a typed target. The [editor](../Packages/SBJStructuredEditor/README.md) can use a structural transaction if the workflow calls for one, without ever having to resolve a name.

What happens when we take the form away?

## 5. SBJStructuredSemantics — express human concepts without a UI

**Problem:** a person does not ordinarily think of a chair as a Swift struct with Optional, Array, Dictionary and Set properties. They think of a chair as having a height, perhaps a load rating, and owning components such as legs and cushions. They refer to possessions by names or positions and expect actions appropriate to those relationships. A consumer that works only with storage types has to repeatedly translate those implementation details into human concepts.

“What information do we keep about chairs?” and “Which chairs do we have?” sound close enough that we might expect to answer them the same way. Try asking both on the day we open an empty catalog. We can give a full answer to the first question. The answer to the second is “none yet.”

SBJStructuredSemantics lets a consumer ask explicitly for the declaration or for current occurrences. Once we’ve added the Oak Dining Chair, we can follow what it owns using the same terms a person would use to describe it. We don’t need a screen or a language model to do that.

| Human ownership concept | Chair example |
| --- | --- |
| One named value | Chair has one height property. |
| Zero or one | Chair may have a load rating recorded. Establishing a rating should not require a separate user-visible creation operation. |
| Zero or many | Chair owns components, accessories or finishes. |
| Name reference | A component may be called Front Leg; names may repeat. |
| Ordinal reference | When position is meaningful, the third component is ordinal 3, independently of the implementation index. |
| Permitted operations | Assign a height, establish a rating, add a component, remove a component, clear a possession or change an allowed position. |

Suppose we want the finish of the Front Leg on the Oak Dining Chair. The form gave us a target for free. Here we have three clues, and the chair may have *two* components called Front Leg.

A consumer can start with the semantic catalog to discover the available vocabulary and methods. If it already has the exact address, it can navigate directly and convert the value using its declared type. Otherwise it can supply partial keys. The keys can come in a different order or skip an intermediate owner such as Components.

The resolver ranks matches by how well the keys fit the structure. It keeps each possible leg together with the chair that owns it, so we don’t accidentally pair one chair with another chair’s leg. The search is bounded. A consumer needs to know when the results are incomplete, and a high score alone can’t tell us which leg someone intended. If both legs fit, we still need a way to distinguish them before choosing an exact address.

This is where the distinction between finding a word and finding a target matters. **Structural Search** began as a lexical search facility. Its design still needs review against contextual names and ownership. The current resolver can ignore case and trim text where explicitly allowed. It doesn’t correct spelling, invent synonyms, interpret a sentence or run a script. Language interpretation belongs with the consumer.

What if someone says “the third component”? For an ordered collection, the intended design counts from one. It would let a consumer disclose just enough member information to distinguish the choices, then use the owner’s rules to decide whether a value can be assigned, inserted, removed or moved. Creating a member would reuse the domain’s construction policy. Parts of that design remain open, including a configurable preference for following ownership before considering siblings or vice versa. The current matcher has no implicit depth penalty.

Even after we’ve found the leg, we have to keep track of it. If someone reorders the components, the third position may now belong to a different part. The semantic operation is responsible for preserving member identity and address continuity. SBJStructure coordinates the live change, and the application decides whether to allow and persist it.

See [Semantics architecture](../Packages/SBJStructuredSemantics/Documentation/Architecture.md) and [Ownership](../Packages/SBJStructuredSemantics/Documentation/Ownership.md).

## 6. SBJStructuredAI — integrate model and application domain knowledge

**Problem:** language models can interpret natural language and contribute domain knowledge, but their answers cannot establish application truth. SBJStructuredAI bridges probabilistic interpretation with deterministic semantic access and execution. This limits the consequences of hallucination without eliminating it.

Ask “What is a chair?” and a language model can give a perfectly good answer before we’ve opened the catalog. Add just a few words and the evidence we need changes.

“What information do **we** keep about a chair?” Now the model’s familiarity with furniture can get in the way. It might reasonably expect a price. If our definition doesn’t include one, the assistant has no basis for listing it as a field. SBJStructuredAI starts with the application’s vocabulary, including aliases, and discovers more of the structure and its descriptions as needed. The declarations settle what belongs where.

“Describe **my Oak Dining Chair**.” Even a complete account of the Chair type won’t tell us the height of this one. We need to resolve the name, read the selected chair and use the values we actually find. If the rating is still blank, the assistant can explain what a load rating means and say that we don’t have one recorded. A plausible estimate would undo all the care we took over that empty field.

Starting with vocabulary also keeps the conversation small enough for the primary target, Apple’s on-device model. We can ask for the relevant part of the catalog as we go. Running locally reduces reliance on network access and outside services and helps keep information on the device. Context and resource limits still matter.

Different models may need different instructions, tools, encodings and limits on how much information we send at once. SBJStructuredAI lets those strategies vary independently of the application’s voice and presentation. The same evidence requirements apply to a larger remote model. Live acceptance testing currently focuses on Apple’s model.

Here’s how the request for a description moves from the words someone used to the information we can stand behind.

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

The sequence shows the intended division of work. Which steps a host can offer depends on model availability, context limits and the integrations it supports. [Domain knowledge integration](../Packages/SBJStructuredAI/Documentation/KnowledgeIntegration.md) remains under active acceptance testing. See [StructuredAI](../Packages/SBJStructuredAI/README.md) for current capabilities.

Now try “Remove the third chair.” We’ve crossed an important line. We need to know which collection the person means, whether its order is meaningful and whether removal is supported. Even if we resolve all three, the assistant still needs the application’s permission and a verified result before it can say “I removed it.”

## Shared transaction boundary

```mermaid
flowchart TD
    E[Direct typed editing] --> T[SBJStructure transaction]
    M[Semantic operation] --> T
    T --> V[Isolation, validation, differences]
    V --> P[Application policy and atomic persistence]
    P --> O[Verified outcome or indeterminate failure]
```

Suppose we open the Oak Dining Chair to change a leg’s material. While we’re reviewing the change, someone replaces the leg. Should our edit go through just because the chair still has a component in that position?

For a live edit that needs revision checks, SBJStructure can coordinate a transaction whether the request came from a form or a semantic operation. The host supplies isolation so we can try the change away from the live document. The coordinator checks the proposed chair against its invariants and produces a difference the reviewer can inspect. The application decides whether this person may make that change. If approval is required, the consumer asks for it on that specific proposal.

Replacing the leg changes the revision. Approval of the earlier proposal can’t carry over to the replacement. We need to look again at what we’re changing. When the revision still matches, the host can persist the change atomically and the coordinator verifies the outcome. If it can’t establish what happened, the consumer must report that uncertainty.

This [transaction contract](../Packages/SBJStructure/Documentation/StructuralTransactions.md) is available independently of semantic resolution. Direct local edits remain possible, and individual consumers decide where to integrate it.

## The shared result

So, can we publish the Oak Dining Chair? Under our example rule we can save it as a draft. If publishing offers it for sale, we need the rating first.

The useful part is how we got there. A reviewer could question the word *optional*, a tester could try the sale with the field empty, and an assistant could explain why the chair is still a draft. If the shipping app lets it go on sale anyway, we have a specific discrepancy to investigate in that release. We know which rule to look for and which chair to try it on.
