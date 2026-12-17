# Sample domain: Development of a Role Playing Character Sheet App

## The company and its product

Imagine a traditional software company developing a role-playing character sheet application for Apple platforms. The first release may be quite modest: a character model, an editor and a way to save a sheet. The company expects to maintain the product, accommodate different rule publishers and release additional features over time.

Business analysts work with product management and rules specialists to define requirements. Model engineers implement them; UI designers and feature teams build screens and exports. Localization and accessibility specialists need their own representations of the same concepts. QA needs to know what the current build actually does, not just what a requirements document said six months ago. Support, release engineering and security reviewers inherit decisions made by all those groups. Later, a separate team may be assigned an AI interface or a hardware integration.

Product management is accountable for a single coherent application, not merely for completing each department’s assigned feature. QA therefore also compares the customer-facing interfaces: a rule, concept, value or reported outcome should not change meaning simply because a different team implemented that access path. Deliberate differences in layout, language or interaction should serve the audience without contradicting the shared decision.

These are roles, not a required organizational chart. They may be filled by the same people or separate departments. The domain of the problem documents is the **development and maintenance of this application**, not the fictional campaign or the activities of its players. The example is system-neutral and does not specify the existing Character app or a licensed game. No new implementation is implied.

## Shared QA fixture

The teams use a reproducible sample campaign, **Ashen Road**, containing Mira and Rowan. Mira is a draft; Rowan is ready. Mira has current hit points 12 and maximum 20, two inventory entries named Healing Potion (one in Belt Pouch, one in Backpack), and an ordered list of prepared spells (Light, Ward). Each character, container and item has stable identity. Mira has no portrait and no recorded defense rating. Her private GM note is not exposed to the player. A spell definition may be referenced by multiple characters; a prepared entry belongs to one character. An inventory item belongs to its container, not to every character who references its definition.

| Concept | Illustrative product requirement |
|---|---|
| Campaign characters | Zero or many, stable identity |
| Character name | One, not necessarily unique |
| Current / maximum HP | One integer each; 0 <= current <= maximum; maximum positive |
| Defense rating | Optional in draft; required when marked ready |
| Portrait | Optional media reference |
| Inventory containers and entries | Nested owned collections; duplicate display names allowed |
| Prepared spells | Ordered owned entries referencing spell definitions |
| Tags | Optional user classification, not game rules |
| Restore health(amount) | Application-defined operation; positive amount, capped at maximum |

QA should be able to save Mira as a draft without defense; marking ready must fail until a valid rating is supplied. Zero HP is distinct from missing defense. Restoring 5 from 12 yields 17; restoring 50 yields 20. The application owns these rules, not the library or the language model. Preserve the canonical structural recipe test fixture; this is a separate illustrative acceptance scenario.

## Representative development requests

| ID | Request and expected evidence |
|---|---|
| D1 | Product changes the explanation of HP. UI, help, report and discovery retain the distinction between current and maximum while using appropriate representations. |
| D2 | Analysts revise readiness requirements. QA verifies incomplete saves, valid and invalid HP, readiness transitions and resulting changes through relevant entry points. |
| D3 | Rules specialists and QA review the implemented declarations before a live character or final UI exists. |
| D4 | Model and UI development proceed independently; QA can exercise nested and incomplete values before every custom screen is finished. Adding a supported range annotation affects reusable metadata-driven fields. |
| D5 | An automation team needs to resolve Mira's Belt Pouch potion without depending on storage order; ambiguous potion alone must not select one silently. |
| D6 | A new AI team must distinguish general domain knowledge, declared application facts and current instance values. |
| D7 | A proposed health-restoration integration must honor the application's operation, authorization, validation and revision-bound review; verify the outcome rather than report a request as success. |
| D8 | Release QA verifies save/reopen, attachments, print and tag behavior as those features are adopted. |
| D9 | An optional hardware partner prototypes an HP display; failure of physical feedback does not change authoritative sheet data. |

## Scope and evidence

Start with typed Swift models, SwiftUI and explicit functions. Introduce shared metadata when consumers repeatedly copy definitions; generated reports and editors when review bottlenecks and repeated form work warrant them; semantic resolution when several consumers need dynamic access; AI only when natural language is a product requirement. Media, print, tags, location and IoT are independently justified. Real-world venue information is not fictional map data.

Compare representative changes against a direct implementation: independent specifications to revise, teams and release dependencies involved, places where validation can diverge, ambiguous-target failures, invalid writes, stale approvals and live model acceptance. The example is not an instruction to build all proposed features. Adoption has a cost and should earn its place.
