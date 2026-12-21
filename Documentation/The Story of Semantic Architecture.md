# The Story of a Semantic Architecture
*Peter and the Character Sheet App*

## It seemed like a perfectly reasonable project

Peter is responsible for developing and releasing a role-playing Character Sheet App. Players create characters, manage equipment, track health, and print physical sheets. There is a Rules Publisher to consult, a Product Owner to satisfy and a collection of departments with their own expertise, tools and deliverables. What could possibly be complicated about a character sheet?

The Product Owner brings in a change from the Rules Publisher. Defense ratings, previously ranging from 1 to 10, can now range from 1 to 20. It sounds like a simple enough change.

The application's character editor still refuses to accept 15. Its character import feature happily accepts 25. Its printable character sheet marks anything over 10 as invalid, and its in-app help still describes the old range. The requirement is one sentence long. Its implementation has a considerably larger distribution list.

Peter knows that the product in the customer's hands, built from source code, is the only source of truth that matters when something goes wrong. He also knows whose phone is going to ring first. He wants the source code to express business knowledge in a form that other departments and software components can discover and use. Every independent interpretation and record of business rules is another implementation to maintain, another potential defect, and another test to write. He suspects someone will eventually request a spreadsheet.

## Two letters and a forty-five-minute meeting

The publisher calls current hit points Health. Engineering distinguishes current and maximum hit points. UX design only has room for three letters on a compact card. Accessibility points out that announcing both fields as HP is not particularly helpful. Localization asks whether the abbreviation should be translated.

By the end of the meeting, the abbreviation has its own multi departmental ticket with unknown deliverable times.

Then Marketing proposes a second edition of the app aimed for first-time players. The character model is the same, but Marketing wants friendlier terminology and more intuitive symbols. Meanwhile, another Rules Publisher is interested in a version using its own vocabulary. Peter can already imagine the number of string tables and a build system mess to swap them.

In order to keep his sanity, Peter needs a single source for all this nomenclature, under his control and associated with the code that will consume it. The package [SBJLocalization](../Packages/SBJLocalization/README.md) provides the patterns for doing this. At its core is the structure `SBJNomenclature`, which describes a concept through titles, summaries, symbols, and accessibility information.

SBJLocalization resolves nomenclature and symbology through type defaults and property-specific overrides, providing a pattern for selecting the appropriate representation for each context. Peter knows the number of localization parameters will only increase as platforms advance: language, region, device, view size, product, publisher, marketing, help, accessibility, labels, and so on. And every department will have their definition that may differ from what is released.

Peter has not eliminated the abbreviation meeting. He has given its outcome a single useful place to live.

## Surely it's just a range

The Rules Publisher has asked to change the defense rating range. Peter now has to track down the engineers who implemented the rule and dig through source code trying to find every occurrence of it. He would rather have the application's editor, importer, and reporting tools discover the rule directly from the model. Make the code change once in a discoverable location.

The package [SBJStructure](../Packages/SBJStructure/README.md) provides macros to annotate properties, such as defense rating with their business constraints, an allowed integer range. The macros generate discoverable metadata at compile time, with zero runtime overhead on ordinary property access. Automatically generated invariant methods bring declared constraints and model-defined business checks together with meaningful validation messages in one place, executable from anywhere in the application.

QA reports another defect: an empty inventory section is appearing on the printed character sheet. The developer explains that the collection contains several blank entries and therefore isn't empty. Meanwhile, a migration test reports that two versions of a character are equal, even though values have changed.

Peter recognizes a common engineering mistake: conflating business meaning with the mechanics of processing data. SBJStructure provides patterns to separate structural from semantic concepts. `isEmpty` describes whether a collection contains elements. `hasContent` describes whether it contains meaningful information. `==` can express business equality, while `SBJStructuralComparable` compares the logical stored values. Semantic versus structural conditions are formalized.

With the hasContent flag correctly defined, the inventory section does not appear even though it contains whitespace.

The model is now the single source of truth for its constraints, invariants, and domain semantics. The different engineering teams can use these interfaces instead of deciding independently what validation, equality or meaningful content means.

## The spreadsheet that was accurate on Tuesday

The Rules Publisher needs to review the high-level structure of the character model and its basic business rules. Engineering offers the Swift source. They balk at and even refuse to look at source code. A spreadsheet is suggested.

Peter can almost hear another maintenance obligation being created. He wants a report generated from the single source of truth (source code), not another document to manually reconcile with it.

The package [SBJStructuredReport](../Packages/SBJStructuredReport/README.md) uses the annotations and nomenclature provided by SBJStructure and SBJLocalization to produce a navigable definition report or PDF. It includes the compile-time hierarchy, types, constraints, and nomenclature.

The Rules Publisher can review the defense rating's declared range. QA can identify the relevant acceptance tests. Engineering can regenerate the report from the source corresponding to a particular release. The departments have a common reference without having to adopt the same development tools.

The multitude of spreadsheets are no longer independent authorities that somebody has to remember to update on Wednesday.

## The UI is scheduled for next sprint

QA wants to exercise the new rules. UX is still designing the character sheet. Engineering could write a temporary UI form, but Peter knows that writing temporary UIs is expensive and introduces another source of bugs, confusion, and delay.

Peter wants a working editor derived from the same nomenclature and structural annotations that produced the definition report. The package [SBJStructuredEditor](../Packages/SBJStructuredEditor/README.md) provides `SBJEditorView`. `SBJEditorView` is a feature rich SwiftUI form, ingesting all the annotations and nomenclature.

QA can exercise the model while UX designs the production interface. Developers can easily perform kitchen-sink testing. Individual components such as `SBJEditField` can also be used independently in production, `SBJEditField` is just a standard edit field that ingests the annotations. Remembering every instance of an edit field for HP is no longer a maintenance issue.

[sentence fragment] When a declared authoritative annotation or nomenclature changes the UI in production and test screens just do the right thing. Peter gets independent departmental progress without independent implementations of business knowledge.

## Accessibility is now a release requirement

Somebody asks how the application behaves with an accessibility screen reader. Shortly afterward, somebody asks about a German release. Naturally, the screens are already built and in production.

Peter anticipated this. He wants to enrich existing semantic declarations rather than send developers on a tour of every screen. `SBJNomenclature` already provides accessibility information alongside visual terminology. A spoken label and hint can be added to the same property without altering its visual title or structural definition. The reusable editor components consume that information.

The single source of truth gains another semantic dimension. Accessibility specialists can concentrate on what should be communicated, localization specialists on how it should be expressed, and engineers on delivering those expressions through the interface. They are all looking at the same report with all the information.

Peter would have liked those requirements earlier. He is rather pleased that their late arrival need not require another definition of the character model. He wonders what other interfaces might eventually consume the same knowledge.

## Which healing potion?

The Product Owner demands a more intelligent search. A player searches for a Healing Potion belonging to their character, who has one in a Belt Pouch and another in his associated creature's Backpack. Finding the first matching string is not quite the experience the Product Owner has in mind.

Peter needs semantic discovery but doesn't want to build an entire specialized Character Sheet search engine. He has one sprint to do it in.

The package [SBJStructuredSemantics](../Packages/SBJStructuredSemantics/README.md) builds on the nomenclature and structural metadata to provide semantic discovery and addressing. A search for Healing Potion returns matching items with their ownership context and statistical weight, so the player can distinguish the two potions. Semantic resolution ranks connects those meaningful references to exact paths in the live model.

Peter can build the search experience using the same source of truth for terminology, structure and current values. There is no separate search glossary or manually maintained map of the character model to build and maintain.

## Management has discovered AI

The Character Sheet App is to have a natural-language assistant, because everything now needs AI. The AI team requests the schema, vocabulary, validation rules and supported operations. Peter experiences deja vu. Apparently the spreadsheet request is making another appearance. He provides them the report.

Peter wants to marry two very different capabilities: an AI model that can extract meaning from natural language, and a deterministic application that can locate an exact value at an exact location in computer memory without hallucinating.

The package [SBJStructuredAI](../Packages/SBJStructuredAI/README.md) provides that bridge. When a player asks how much health their character has left, AI interprets the natural language request. The deterministic SBJStructuredSemantics resolves the character's current hit points, retrieves the actual value and supplies the evidence to the AI. The AI model translates between user and SBJStructuredSemantics. Requests to change the character's HP goes through the same resolution but enters a transaction requiring user confirmation and invariant validation. We can't have AI changing values without user verification.

The AI team needs to recognize words and phrases that players might use instead of the application's official terminology. Peter adds aliases such as *vitality* to `SBJNomenclature`: a new dimension of semantics at the single source of truth, without changing any existing labels, symbols or accessibility descriptions. He generates an updated definition report and distributes it to all the departments, including internationalization (i18n), so they can review the new vocabulary in context.

The AI integration does not need to redefine localization, business rules or semantic search. Those layers already provide its foundation. Peter gets the integration done in one sprint. Almost. The teams responsible for the multilingual nomenclature haven't finished supplying the aliases. Peter rests knowing he has delivered the tech on every layer.

Peter has added another way to interact with the Character Sheet App, not another technology web.

## The semantic hierarchy

Each layer introduces a capability while preserving the authority of the layers it builds on.

```mermaid
graph TD
    L["SBJLocalization - Meaning"]
    S["SBJStructure - Representation and rules"]
    R["SBJStructuredReport - Definition reporting"]
    E["SBJStructuredEditor - Inspection and editing"]
    M["SBJStructuredSemantics - Discovery and addressing"]
    A["SBJStructuredAI - Natural-language interaction"]

    L --> S
    S --> R
    S --> E
    S --> M
    M --> A
```

The diagram represents the conceptual hierarchy. Reports and editors consume structural knowledge independently; they are not prerequisites for AI. Nomenclature, annotations, invariants and semantic relationships each have an authoritative home. New consumers reuse that knowledge rather than reproduce it.

## The next release

Peter returns to the original defense-rating requirement. A developer makes a one word code change. The domain expert reviews the report. QA exercises its invariant. UX presents its editor. And AI can explain the permitted range. The customer experiences one coherent application despite the different departments, languages and interfaces involved.

Peter's measure of the architecture is the next change request: how many places must be revisited when a rule changes, a new publisher arrives or the application acquires another way of communicating?

The fewer independent sources of truth there are, the less work that request creates. And if somebody still wants the spreadsheet, a PDF can be generated again on Tuesday.
