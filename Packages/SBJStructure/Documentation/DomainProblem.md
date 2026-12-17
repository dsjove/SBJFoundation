# SBJStructure — domain problems

## A requirement should not become five implementations

The business analyst specifies a new integer constraint and the rule that a defense rating is optional for drafts but required for ready characters. The form team can implement these checks in its Save button. The import team can put them in its importer. The maintenance tool and automation team can do likewise. All may pass their own tests and still disagree on which changes the application accepts. The model engineer may not even know who copied the original rule.

SBJStructure makes the model the place where these decisions are expressed and made available to other engineers. Generated declarations from @SBJStructure and related annotations expose types, mutability, names, constraints, nested values, construction and declared methods through typed access without requiring Codable. A scalar range can be metadata used by several consumers; a relationship between current and maximum HP or a conditional readiness requirement still needs an executable invariant or operation. A generic consumer cannot infer those rules from an optional integer.

A model-defined restore-health operation is another example. The application owns the arithmetic and permitted arguments instead of allowing every tool to write its own variation. Declaring a method and its arguments does not make it automatically authorized or available through AI. A designated initializer's metadata serves Swift reconstruction, not arbitrary default invention. Collection-aware construction can refuse an insertion; a generic consumer must respect that refusal instead of making up a new instance.

## Agree on the questions before writing the tests

Support asks whether a character has anything worth saving; QA asks whether a migration changed stored state; product asks whether the character may be marked ready. These are different questions. An empty inventory does not imply an empty character. Two records with the same identity can differ in stored state, even privately stored state. A calculated value may be discoverable but not writable; a measurement may be treated atomically by a generic consumer without losing its internal representation.

Shared content, structural comparison, mutability, and invariant contracts keep the answers separate. Structural equivalence inspects logical stored state independently of discovery and with explicit exclusions; it is not business equivalence. Access and authorization remain separate. That distinction also prevents a privacy decision about discovery from accidentally concealing changed state in a regression test.

## Do not implement review and persistence coordination in every interface

A support maintenance tool and a proposed AI edit feature may both need an isolated proposal, validation, differences, candidate-bound approval, revision checks and verified commit. If both teams implement those independently, a stale approval defect is now two defects. SBJStructure supplies common transaction coordination and authorization enforcement with host-provided isolation, policy and persistence. The application remains responsible for atomic persistence and external effects; a copied Swift value cannot undo a physical command. Ordinary direct edits and detached transformations need not use live-document transactions.

For the released product, the same readiness transition should succeed or fail for the same reason whether initiated in the sheet, import or another authorized access path that uses the model rule. Different user interfaces need not offer every operation, but they should not impose contradictory versions of the business rules. One model and one screen rarely justify much generic infrastructure. Where multiple consumers exist, add a constraint and measure how many separate implementations must change. Inspect which metadata is visible, test actual invariant enforcement through each supported entry point, and check that private stored differences are detected without disclosing the private fields. The architecture pays when the company's model decisions survive new teams and new interfaces.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
