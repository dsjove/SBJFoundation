# Semantic hierarchy
*How do we build one consistent application when many people are responsible for delivering it?*

Our company has been asked to develop a role-playing character sheet application. The business analyst works with a rules publisher to establish what information the application needs to maintain. The developers write a Swift model and a few screens. The designers make the information easy to navigate, and QA checks the application against the requirements. The first release is quite manageable.

For the next release the product owner wants to distinguish between saving an incomplete character and declaring it ready. The defense rating, for example, may be absent in a draft, but must be valid before the character is marked ready. The analyst changes the requirements. The development team changes the form and its validation. The import team makes its own changes. The technical writer updates the help, the report team updates the exported sheet, and QA prepares a new fixture.

During testing we discover something curious. The draft can be imported without a defense rating, as intended, but the editor refuses to save it. The printed sheet treats an absent rating as zero. The accessibility label calls it something else entirely. Every team has met some version of the requirement, yet we haven't delivered a single coherent product.

The individual defects are easy enough to fix. The more troubling question is why the company has to implement the correction in so many places. If we add another field or another way to interact with the application, are we simply creating more opportunities to get the same decision wrong?

We could introduce more design meetings, more detailed specifications and more release checklists. All are useful, but none removes the duplicated knowledge from the software. Let's see what we can do differently. The application and its rules in this story are illustrative, not a commitment to support every imaginable character-sheet feature.

## Getting everyone to mean the same thing — SBJLocalization

At a design review the analyst notices that current hit points and maximum hit points both appear as HP. The rules publisher uses Health for the former. The designer has room for only a short title on the summary card, whereas the accessibility specialist wants a descriptive spoken label. The localization team needs translations that preserve the distinction. The help author needs more than a title.

It would be easy to tell everybody to use the same words. That would actually make parts of our product worse. A spoken label, a report heading and a publisher-specific term serve different purposes. The problem isn't that they look different; it's that we have no reliable way of knowing they mean the same thing.

Instead of asking each team to create its own definition of the field, we give the concept a home in the declaration. SBJLocalization provides a way to describe it through nomenclature: titles, descriptions, aliases, symbols, accessibility information and semantic type. A Character type can supply default nomenclature while a collection of characters is titled Party Members in its particular context. A property-specific override need not reproduce unrelated information about the type. A name derived from a declaration can be a useful default without becoming the source of an important business definition.

Now suppose the company introduces a second rules publisher and supports another language. Publisher, language, application context, compact visual presentation and spoken presentation are not successive versions of the same choice. They can vary independently. Later an AI team asks us to recognize several alternate ways of referring to a field. We shouldn't have to choose between losing our existing localization work and creating a separate AI glossary. Aliases enrich the existing concept without changing its visible title, its spoken label or its identity. Adding another dimension of information need not undermine the single source of meaning.

Current nomenclature supports several of those facets and contextual overrides. A more complete resolver for sparse publisher and application overrides, grammatical variants and layout-specific choices remains an architectural direction, not a universal localization system we already have. The application still supplies translations and context.

Nor is the definition the value. A QA fixture with 12 of 20 HP has two instance values, not two field descriptions. An unrecorded defense rating is not zero or necessarily inapplicable. A measurement stored in one unit can be presented with another unit and suitable precision. The same concept may be presented differently on screen, in print or aloud without changing the information those audiences receive.

When the analyst revises a description, we now have a common place to make that correction. The customer can encounter the concept in several contexts and still recognize it. That is a better outcome than distributing an instruction to every team to use an identical string.

## Giving the model the responsibility for the rules — SBJStructure

Our terminology is better, but the defects in the first release weren't all about words. What caused the import and the editor to disagree about saving a draft?

The model might declare defense as an optional integer. Swift gives us valuable type information, but that type alone doesn't tell a generic consumer why the value can be absent, whether it can be edited or what values are acceptable. If the business rule lives exclusively in a form, other developers must learn it from the form, a specification or another developer. As soon as an import path bypasses the form, that rule can be lost.

SBJStructure lets the model expose typed metadata, annotations and executable domain rules. The engineer declares accessible properties, constraints, mutability, nested types and alternative enum cases. Typed access connects this definition to an actual instance. Declared methods describe operations and their arguments, rather than making every business action an assignment to a property. Construction policy can also express whether a new collection member can be created; a generic consumer need not invent a default when creation is refused.

During the review, the analyst and developer establish two different requirements. A scalar range may describe a permitted integer. Whether current HP exceeds maximum HP, or whether defense is required when a draft becomes ready, depends on relationships and state. Those require executable rules. Providing an input control that won't accept a bad number is useful, but we still need the model to reject an invalid change when the control isn't involved.

The support team brings another example. Is a character with an empty inventory worth retaining? Has the stored character changed in a migration? Are two copies representing the same logical character actually equivalent? Can we show a calculated value without making it writable? We should not ask each engineer to answer these questions by choosing whichever form of equality or emptiness is easiest to call. Meaningful content, logical stored-state comparison, business identity, discovery, mutation and invariants are different concerns. A comparison may account for private stored state without exposing it to a generic editor. A compound measurement can be treated as one meaningful value without discarding its internal representation.

The goal is not to move all product policy into a generic framework. The company still decides what constitutes a valid character, who can change it and how it is persisted. We have simply given the common decisions a home from which other consumers can obtain the same information and use the same rules.

## Reviewing what engineering actually built — SBJStructuredReport

The business analyst asks for the current character definition. The development team can provide its Swift source, but the analyst is not a Swift developer. A spreadsheet of fields, types and constraints would be more useful. Who will maintain it? More importantly, how will QA know that it describes the particular build being tested?

We already have a model declaration containing much of the information they need. SBJStructuredReport can produce a definition report from it. The reviewers can inspect the hierarchy, contextual names, types, alternatives, annotations and declared methods in a navigable view or PDF. The developer doesn't have to reconstruct the model in a second format by hand. Release engineering can regenerate the report from the version under review.

The analyst circles an entry: Defense — optional. Wasn't defense mandatory for a ready character? The developer explains that an incomplete draft is legitimate, and QA adds an acceptance case for the readiness transition. If that relationship was never implemented, the discussion identifies a gap before release. A report describes declarations; it doesn't recover requirements we forgot to express or establish that an executable invariant was tested.

A definition report is not a printable sheet containing a customer's character information. We do not need a single live character before the review can start. And when the UI team eventually produces the customer-facing sheet, the two deliverables can be reviewed against the same underlying definition rather than competing inventories of fields.

## Why are we waiting for the UI? — SBJStructuredEditor

The QA engineer has the definition report and wants to demonstrate the new readiness requirement. The designer is still working on layout and navigation, and the production screen won't be available for another sprint.

We could build a temporary form. The next reviewer wants to inspect inventory, so we'd build another. Those forms would each contain their own assumptions about data entry and would have to change as the model changes. We might even be testing our temporary UI rather than the implementation we intend to use.

A structural editor can use the declarations we already have. SBJStructuredEditor presents type-appropriate controls, names, guidance, annotations, editable and read-only values, optional values and collections. The developer and QA engineer can work with the model before the final experience has been designed. An internal inspection or maintenance interface may be useful in its own right. We don't have to ship the development editor as the customer-facing product.

But the UI team has a legitimate concern. Its carefully designed character sheet should not have to resemble an automatically generated form just to reuse the model's knowledge. What if the designer wants to place a single health field next to a portrait, with a specialized arrangement of the surrounding information?

The team can embed an individual metadata-driven field (SBJEditField) bound to the root and its writable key path. It uses the same default field configuration as the larger editor. If QA subsequently discovers that a particular integer is missing a permitted range and the model engineer adds the annotation, both the generated editor and that field on the custom sheet can adopt the range-aware behavior. We haven't had to send a separate numeric limit to the two UI developers. Custom controls and overrides remain possible; if they bypass the shared contract, their authors take on the responsibility for preserving it.

Search, comparison and diagnostic presentation also give the development team ways to investigate the model without reinventing an inspector for every type. An independently isolated snapshot may be needed for a meaningful comparison of mutable references. The editor neither decides authorization nor guarantees persistence.

Our customer doesn't care which team wrote which control. They care that the same value is described and constrained consistently across the product, even when the screens have completely different designs.

## Adding an interface that doesn't know the storage layout — SBJStructuredSemantics

The next release adds a way for support staff to locate specific equipment in large test documents. The UI developer already has a binding to a selected row. The new team doesn't have that advantage. Its input might be a character name, an item name and a container. Should the team learn the Swift array indexes, internal key paths and every nested model type?

For a single command an explicit function may be perfectly appropriate. But as we add commands, search and automation, every team starts implementing its own navigation through the application. If the model engineer reorganizes inventory, those consumers may all need to change. More subtly, they may resolve ambiguous selections in different ways.

SBJStructuredSemantics uses the structural declaration to describe relationships the way consumers understand them. A character has one name, perhaps a defense rating, and many inventory entries. A prepared spell entry belongs to its character; a spell definition may be shared. That distinction matters when removing an owned entry should not delete a definition used elsewhere. Some possessions are ordered and others are not. These are characteristics of the application, independent of whether Swift uses an array or another representation.

QA creates a fixture with two characters, Mira and Rowan. Mira has two inventory entries named Healing Potion, one in Belt Pouch and one in Backpack. A lookup that takes the first matching name is unacceptable. An alternative that insists on a complete storage path exposes more implementation than the caller needs. Semantic resolution can consider partial keys, varying order and omitted intermediate owners while retaining the associated candidates and their owners. It must not combine unrelated branches or silently pick one entry because both names match.

The semantic consumer can discover what a character may contain without a single current character. Finding what Mira actually possesses requires instance evidence. A bounded resolution can be incomplete, and approximate correspondence is not an exact address. The deterministic matcher doesn't correct spelling, invent synonyms or interpret prose. The interface using it determines how to ask for clarification.

Once a target is established, supported typed operations can use exact navigation and the model's rules for construction and change. An ordinal is one-based where order is meaningful; after the list changes, the old ordinal is not necessarily the same member. Supported compound operations can stage multiple changes against one isolated candidate, with each step resolving against the previous step's result. Generalized ownership traversal, transfer and search behavior still have design work outstanding.

The company can now use common discovery and operation semantics in distinctly designed interfaces even without AI. QA can exercise ambiguity, missing values and ordering with a common expected behavior. We have reduced dependencies on incidental storage while making another portion of the product behave coherently.

## A new department is asked to add AI — SBJStructuredAI

Management wants an assistant that understands natural language. A separate AI development team is assigned the feature. It immediately asks the application developers for the schema, descriptions, operation signatures, validation rules and sample data.

If the team builds a second schema and its own search and command handlers, we are back to the beginning. The assistant will need another maintenance effort whenever the business analyst changes a requirement. And to a customer, an assistant that describes a field or accepts a change differently from the rest of the app is not a separate team's defect. It is a defect in the product.

There is no reason to discard the model's general knowledge of role-playing games. It may be able to explain hit points very well. But QA needs to distinguish three questions in its acceptance cases: What are hit points in role-playing games? What does *our application* declare about hit points? How many does our fixture Mira currently have? The first can draw on the model's learned knowledge. The second needs authoritative declarations. The third needs current runtime evidence. A useful natural-language explanation may combine those, but the model cannot invent an application field, exact address or value.

SBJStructuredAI brings those sources together through measured disclosure, deterministic discovery and typed communication. The vocabulary already includes the meanings and aliases the organization has established. The current integration prefers a static vocabulary projection with sufficient resources reserved for discovery and response; when that does not fit, it can use progressive discovery instead. The team needn't disclose an entire campaign to answer an ordinary question. Type-only use can answer questions about the definition without reading live documents. Different providers may need different communication and resource strategies, while the application retains control over disclosure, permissions and authoritative information.

The acceptance engineer asks about Mira's defense. The assistant can explain the concept and, after obtaining the relevant runtime evidence, say it is absent. It must not fill the blank with a plausible number. We also do not want the user to name the application or select a source explicitly just to have a conversation. Deterministic bridge and resource tests are useful engineering evidence; live model understanding and the integration of general and declared knowledge still require separate acceptance.

## Changing information is different from explaining it

The AI team now receives a request for a proposed health-restoration feature. QA sets Mira's current HP to 12 of 20. An authorized restore of five should result in 17, according to the application-defined operation. Suppose an intervening edit changes the value while a proposal awaits approval. The team must not treat permission granted for the old candidate as permission to change the newer document.

Do we ask the AI engineers to implement isolation, validation, change review, authorization, revision checks and persistence verification themselves? The maintenance tool may need the same guarantees. If every interface owns a different implementation, a concurrency defect becomes another series of independent corrections.

For workflows that require it, SBJStructure supplies a common transaction boundary. The proposed change operates on isolated state, the result is validated and differences can be inspected. Authorization and candidate-bound review are enforced, the revision must still be current, and the host atomically persists the candidate and provides evidence of what happened. An indeterminate outcome must not be reported as a successful change. Semantic continuity belongs to the semantic layer. The application owns policy, isolation and persistence; the consumer owns the approval interaction.

Ordinary local edits don't need that entire workflow. An external physical command is not a reversible structural change. There is also a difference between a declared method being available through typed structural invocation and its being exposed by a particular AI communication strategy. General method invocation is deferred in the current resolved-path tool contract. The restoration example illustrates a desired integration; the host would have to offer an appropriate supported operation.

The objective is that the same business rule and same definition of success survive the addition of another interface. The assistant should not become a privileged way around the constraints of the product.

## What do we deliver?

At the release review we return to the original issue. A character may be saved as a draft without a defense rating but cannot be declared ready until it has a valid one. The analyst can review the definition generated from the implementation. QA can exercise the model independently of the production UI. The designer can use a single metadata-driven field in a bespoke layout. Import and other access paths can use the same executable rule. A semantic interface can resolve the field in context, and an AI assistant can explain the missing value from evidence rather than guess.

That is one product, not several disconnected interpretations of the requirements. It can use different words where audiences need them, different layouts where the task calls for them, and different ways to enter or retrieve information while remaining consistent about its concepts and behavior.

The benefit to the organization is equally important. Teams can work in parallel without independently implementing every common decision. A correction can reach consumers using the shared contract without a separate round of development for each one. New features can build on knowledge already present, and reviewers can identify which decisions are actually reflected in the build.

None of this guarantees a consistent product by itself. Overrides can bypass shared behavior, an undeclared rule is still missing, and integration and acceptance tests are essential. A small application with one screen and a few commands may not justify a generic semantic stack. A report is useful without AI; a custom field is useful without a full generated editor. We should adopt capabilities when their concrete benefits outweigh the additional complexity.

The real test is the next release. When a requirement changes, can we deliver it with less repeated development, fewer contradictions and greater confidence that every relevant part of the application embodies the same decision? If so, the architecture is earning its place.
