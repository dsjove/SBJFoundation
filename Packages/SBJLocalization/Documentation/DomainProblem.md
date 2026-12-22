# SBJLocalization — domain problems

## The company does not have just one audience for a requirement

The business analyst defines Current Hit Points. UX puts HP on a compact card. Accessibility needs a spoken description that distinguishes it from Maximum Hit Points. A translation team works in several languages, a publisher uses Health, technical writers write an explanation, and QA has its own glossary. An AI team arrives later and wants to recognize vitality as an alias. None of those groups is wrong to need a different representation.

What costs us money is making each group own the definition as well as its representation. When product changes the meaning, the analyst updates the requirement, but who remembers the accessibility hint, the help page, the vendor terminology and the AI tool description? We may translate every string correctly and still ship inconsistent information.

## One concept, several independently varying dimensions

SBJNomenclature gives a concept a common declaration with titles, semantic type, summary, detail, aliases, symbols, accessibility information and subordinate meanings. Types can supply nomenclature without requiring structural metadata. Contextual overrides can specialize an individual property without copying the whole type definition; attribute precedence and recursive child merging retain defaults where no override is supplied.

The point is not to settle on one perfect label. Consider the independent dimensions the company must manage:

- Language and locale: translated wording, conventions and units.
- Partner or rule publisher: terminology appropriate to the contractual vocabulary.
- Application or document context: a type may be called Character while a collection is titled Party Members.
- Presentation: compact visual labels, full descriptions, symbols and spoken accessibility information.
- Discovery: AI aliases and other lookup vocabulary, distinct from what is displayed or announced.

Adding a new audience should extend the existing concept, not force the other groups to migrate to a new glossary. When the AI team comes aboard, it can enrich the declaration with discovery aliases rather than reverse-engineer the UI's labels. A German accessible label for one publisher need not imply a German-only publisher or a particular AI vocabulary. The canonical meaning and stable keys remain distinct from their representations.

Today's nomenclature supports several of these facets, including contextual and attribute-specific overrides. A general multidimensional resource resolver, sparse vendor layers and independent grammatical, compact and spoken selection remain future architecture. The library does not automatically translate content or settle publisher disagreements. The application must supply those policies.

## Meaning is more than a string

The report team needs a readable value; the editor needs an understandable absence; QA needs to distinguish zero from missing. Runtime presentation through SBJTextPresentable is separate from the declaration: 12/20 is a value, not a field title. Shared content checking, structural comparison and invariants also distinguish whether something is worth retaining, whether logical state agrees, and whether a rule is satisfied. These contracts are available independently of generated structure; none establishes business identity or permission.

For the customer, consistency means that the compact summary, spoken description, help page, publisher vocabulary and assistant all refer to the same declared concept without requiring identical wording. For one screen, ordinary localization may be all we need. For this company's many consumers, consider the next terminology change or the addition of an AI vocabulary. Count how many independent definitions are edited and reviewed. Test the relevant language, accessibility and discovery representations without changing the concept's stable identity. The benefit is less reconciliation and fewer places for the organization to forget what it meant.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
