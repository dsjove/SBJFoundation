# SBJStructuredReport — domain problems

## Let the people who specified the product review what we built

In a traditional company the rules specialists and business analysts approve requirements, not Swift source files. QA needs a field inventory, constraints and expected behavior for the build under test. If the only readable definition is a spreadsheet maintained by someone on the development team, the company now has another release artifact that can quietly drift away from the code.

SBJStructuredReport generates a definition catalog from SBJStructure: hierarchy, contextual names, Swift identifiers, types, enum cases, annotations and declared methods. Reviewers can inspect a SwiftUI report or receive a PDF from the actual version in question, before the final screens or any live character exists. Sorting and inclusion are independent; definition traversal can include presentation-excluded declarations, while private and fileprivate properties remain undiscoverable. This is a report about implemented declarations, not the printable sheet containing a specific character's statistics.

## Turn disagreements into useful review

Suppose the analyst notices that Defense is optional in the report but is required for a ready character. That is a useful conversation between analyst, QA and developer. Is the requirement conditional? Is a rule missing? Is the declaration correct but the description unclear? The report exposes what the software declares; it does not recover an undeclared requirement, establish enforcement, approve a mutation or replace a behavioral test. It brings reviewers closer to the model without asking them to become Swift engineers.

This is also an opportunity to check consistency before shipping: the business analyst, QA and the feature teams can compare their separate deliverables against the same implemented definition. A report makes discrepancies visible; it does not itself prevent them. For a tiny schema a maintained document may be adequate. Where the company has regular reviews of nested models, compare the effort of revising a field or constraint, regenerating the catalog and reviewing the actual build against maintaining a second field inventory. Archive the report with the build it describes. The value is not more paperwork; it is eliminating a largely mechanical translation step between engineering and the rest of the company.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
