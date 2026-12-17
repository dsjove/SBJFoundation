# SBJUIVocabulary — domain problems

## The design system should not exist only in the design files

Several teams build the sheet, inventory, journal and attachments. They all need selection, numeric entry, sharing and similar actions. Their screens look nearly alike, but one Delete button destroys a resource while another merely removes an association. Numeric parsing and disabled behavior differ. Designers and testers spend time reviewing unintended variations. One accessibility correction can become a backlog of tickets distributed among screen owners.

SBJUIVocabulary is a reusable SwiftUI home for those common interactions. Delete and Remove intentionally describe different effects. Numeric and parsed-text entry, selection, color/font/appearance adapters, attachment presentation and native share/export surfaces can be shared independently of a generated editor. Domain nomenclature and value representations belong to their owning packages; a share view is not a persistence owner. A common visual behavior does not decide business permissions or guarantee success in every language and layout.

The user should be able to transfer what they have learned on one screen to another: analogous actions should have recognizable presentation and effects, including the distinction between deletion and removal. Native controls are appropriate where no meaningful duplication exists. When the same interaction occurs across features or products, verify changes to parsing, disabled states and accessibility at the common boundary and inspect actual platform presentation. The goal is to allow feature teams to focus on distinctive application behavior, with fewer visual and behavioral conventions to rediscover or correct.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
