# SBJFoundation — domain problems and package selection

## Why a straightforward feature becomes expensive at a company

Suppose our company is developing a role-playing character sheet application. The first version is straightforward: a Swift model, a few screens and a file format. Nobody needs a semantic framework just to display a character's hit points.

Now consider a second release. Product management approves a distinction between saving a draft and declaring a character ready. A business analyst changes the requirements, an engineer changes the model, a designer updates the form, a report developer changes the PDF, QA revises its test cases, and a help author prepares new instructions. A partner uses different terminology. Six months later a separate team is asked to add an AI interface. Each group is doing its job. Yet each can end up maintaining a different representation of the same decision.

The problem is not that we have separate teams or that they all need different information. It is that a business decision has several independent implementations, and no reliable way to know whether they still agree. The maintenance cost grows even if the feature itself never becomes more complicated. A defect fixed in one interface can remain in another; a new engineer may not know which representation is authoritative. Keeping another spreadsheet or holding another coordination meeting helps only as long as someone remembers every downstream consumer.

The customer experiences one application, not the departments that built it. They should be able to change a field in one view, see its value and meaning reflected in another, print it and ask about it without discovering different rules along the way. A company can deliver every assigned feature on time and still fail to deliver a consistent product. Consistency is not a requirement for identical presentation: a compact label, an accessible explanation and a report heading may intentionally differ while communicating the same meaning.

## Give decisions an owner, and let other teams use them

The semantic packages address different portions of this organizational problem.

| Package | Development problem it addresses | Consistency in the delivered product |
|---|---|---|
| SBJLocalization | Business analysts, UX, translation, accessibility, partners and AI maintain competing terminology for the same concept. | Appropriate expressions of the same definition across audiences. |
| SBJStructure | Model, form, import and automation developers independently reconstruct the types, constraints and permitted changes. | Shared requirements and validation across applicable access paths. |
| SBJStructuredReport | Non-Swift stakeholders cannot review the implemented definition without an engineer maintaining a second specification. | Reviewable implementation evidence against which the product can be assessed. |
| SBJStructuredEditor | Model verification waits for UI delivery; each form rebuilds the same field behavior. | Metadata-driven field behavior across generated and custom interfaces. |
| SBJStructuredSemantics | Every dynamic consumer learns the model's storage layout and writes its own target discovery and operation logic. | Common targeting, ambiguity and operation semantics. |
| SBJStructuredAI | A new AI team builds another representation of the application and another way of deciding what happened. | Conversational access grounded in the same definitions, values and authority as other interfaces. |

The [semantic architecture story](The%20Story%20of%20Semantic%20Architecture.md) explains the relationships among those capabilities. The [shared development domain](DomainExample.md) supplies representative requirements and QA data. No single package is the owner of every kind of knowledge. The app still owns its business decisions, its authorization policy and its persistence.

The other packages address equally familiar but independent costs. When marketing asks for exports, when several screens acquire media, when support investigates a saved file, or when another product needs consistent controls, it is tempting for each feature team to solve its immediate problem locally. The company then pays repeatedly for platform updates, accessibility fixes, lifecycle bugs and data-loss regressions. SBJDocuments, SBJFileResources, SBJCamera, SBJImaging, SBJGauge, SBJLayout, SBJHelp, SBJUIVocabulary, SBJTags, SBJLocation and IoTByJove give those recurring concerns homes of their own. They are not prerequisites for a character model or an AI assistant.

## When is the additional design worthwhile?

It costs time to create, document and maintain reusable contracts. For a small application with one consumer, direct Swift and platform APIs may be the better engineering choice. Nor is it necessary to build the entire semantic stack on the expectation that someday someone will need it. A definition report can help today without an AI feature; a standalone editor field can help without a generated screen; a file-access library can help without adopting the entire document system.

The umbrella provides coordinated package dependencies and a single dependency entry point, not a new API or a requirement to adopt every feature. Choose according to the [package overview](../README.md) and actual [package dependencies](PackageDependencies.md).

To assess the investment, take a real change request. Add a field, constrain it, revise its explanation, change the storage layout or add a new access path. How many independent changes do we need? Can QA review the build while UX is still finishing the interface? Does a correction reach all consumers that use the shared contract? Are there fewer opportunities to ship contradictory behavior? Is the cost of the shared abstraction proportionate to the savings? The answers matter more than the number of abstractions. Development effort and delivered quality are distinct measures of success: verify that the relevant entry points agree about meaning, validation, current values and truthful outcomes, including accessibility, privacy and error cases. Shared contracts reduce opportunities for divergence; they do not remove the need for release acceptance.

The package-level domain documents explain each investment separately. Implementation status belongs with the owning feature guides. Shared [coding standards](CodingStandards.md) and [testing](Testing.md) help keep independently developed packages maintainable. The example is illustrative, not a product roadmap or a replacement for canonical tests.
