# SBJDocuments — domain problems

## We have to support the files we shipped, not just this month's code

The first release stores a character in a simple Codable file. Later, the product team asks for built-in templates, attachments, a library browser and export; another team needs a database-backed catalog. Each feature may meet its own acceptance criteria while implementing different ideas of document identity, initialization, recovery, duplication and failure. The support team is the one that discovers the differences when an old customer file no longer opens.

SBJDocuments consolidates reusable document package and persistence lifecycle behavior. The app owns its schema while using shared file-package creation, library operations, attachment integration and persistence status. A canonical live document per stable ID, distinct from its display name, prevents each window or feature from independently managing the same file. Coordinated access, external changes and conflicts have a common home rather than being handled ad hoc by the feature that happens to be open. Its Core Data/SwiftData facilities address separate recurring model-container and database lifecycle needs; logical roots and ordered relationships can remove repetitive model work. Export preparation and destinations need not be reimplemented by every document view.

## Do not make recovery an afterthought owned by whichever team last touched Save

A built-in template and the customer's editable copy are different responsibilities. A failed write, missing attachment or recovery archive needs a clear outcome rather than an optimistic Saved message. When recovery, duplicate handling or export changes, the company wants one relevant implementation to fix and a stable contract for the consuming feature teams. A new implementation must continue to read the files earlier releases created, regardless of which engineer originally wrote them.

The same document identity, save status and conflict outcome should be represented consistently across the library browser and document windows; a customer should not need to learn which save implementation a particular feature uses. For a single simple file, keep the direct implementation. Reuse becomes worthwhile when multiple document types or products require the same lifecycle and the cost of a data-loss regression is substantial. Release QA should exercise creation, save, reopen, export, missing attachments and recovery with representative prior-version files. The app still owns migration, concurrency policy and any integration with structural transaction revisions. Local persistence is not automatic collaborative synchronization.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
