# IoT Explorer

Open [the sample project](../../IoTExplorer/IoTExplorer.xcodeproj) with a compatible Xcode and the sibling Foundation packages. The sample shows discovery, configured Cube and Jove controls, characteristic inspection, a display/RFID station and optional assistance. The [configuration](../../IoTExplorer/Composition/ExplorerConfiguration.swift) is the application-specific composition and the source of truth for registered services and output mappings. It preserves deployed service identities independently of displayed names.

[BLEFacilityHost](../../Sources/IoTFacilities/Hosting/BLEFacilityHost.swift) owns discovery intent, selection, connection sessions and lifecycle. Navigation does not own the physical connection on Mac, phone, tablet, TV or Vision Pro: changing selection retains connected sessions. Watch allows one connection owned by the navigation destination. A scan pause survives navigation and lifecycle changes. Reset scanner closes existing sessions and constructs fresh discovery state; it does not reset peripheral firmware.

The app composes [facility presentation](../IoTFacilities/Presentation.md) with a browser, controls, diagnostic report and a status/assistant surface. Preferences are application-owned. [AssistantView](../../IoTExplorer/Presentation/AssistantView.swift) supplies the structured installation to the reusable IoTAI presentation; unsupported or unready destinations show a chronological time-stamped event log. The assistant uses full tool scope and sibling-first traversal of the actual facility models. Shared tools are registered from the model and host capabilities. Validated live property assignments can request connection, disconnection and power without a separate review step; physical confirmation remains independent. The installed Cube has one Motor and one Lights output. See [assistant integration](../IoTAI/AI.md). The device browser offers the structured editor on macOS, iOS and visionOS (including Mac Catalyst). Its sheet presents the entire live configuration, independent of device selection, using the editor’s prospective automatic transaction mode. Both editor and assistant obtain a live document from the facility host, with topology revision and admission checks; neither edits a detached snapshot. This editor is independent of model availability.

## Station configuration

[StationComponents](../../IoTExplorer/Equipment/StationComponents.swift) declares the installed matrix, RFID reader, optional Power Functions transmitter and read-only docking feedback as typed members of one BLE session. The scoped factories own subscriptions and route retirement; the application selects groupings and views without duplicating cleanup. [Station registration](../../IoTExplorer/Equipment/StationRegistration.swift) selects presentation; the physical component declaration retains the deployed characteristic identities. [Circuit Cube registration](../../IoTExplorer/Equipment/CircuitCubeRegistration.swift) selects wiring and [Jove controller registration](../../IoTExplorer/Equipment/JoveControllerRegistration.swift) selects installed roles. The configuration declares typed facility groups over a common repository and registers their rules with one scanner; [storage](../../IoTExplorer/Persistence/ExplorerStorage.swift) owns persistence. The [root view](../../IoTExplorer/Presentation/ContentView.swift) composes the generic facility navigation and optional assistant. Choose the grouping in the Swift configuration and rebuild: the sample presents one station. To split it, declare two facilities using the session’s typed key-path projections, as described in the [acceptance sequence](Testing.md). Each can independently choose its controls using the live component view builder. Device Information remains a generic read-only diagnostic view. Both lease the same physical session. Releasing a role does not tear down the link or subscriptions while the other role remains connected; the final release invalidates the session. Watch still allows only one navigation-owned connection.

The optional relay factory is omitted in the supplied configuration because the station has no configured Power Functions roster. Enabling a known firmware relay does not automatically create installed output channels or grant command authority. Define a roster and an explicit installation policy before offering PF requests. Docking reports the known firmware states; missing or unrecognized codes remain unknown, not an inferred charging state. The default station firmware has its docking input disabled and reports Unknown until verified hardware is configured in the firmware.

## Installation registry

The Facility Registry button in discovery opens independent registration management,
including disconnected and passive equipment. It is separate from the structure
editor: composition still specifies capabilities and routes; registration describes
the logical equipment. See the [registry contract](../IoTFacilities/Registration.md).

[ExplorerRegistryDocument](../../IoTExplorer/Persistence/ExplorerRegistryDocument.swift)
uses the sibling SBJDocuments package and stores one selected local installation
in Documents/IoTExplorer Installations as an `.iotinstallation` package. The
application retains the document ID in preferences, not the registration table.
Legacy label, tag and matrix preferences are imported once, with
the marker saved in the document. Retired observation fields are discarded
from existing installation packages and legacy preferences; other configuration
is retained. The version-one document writes an empty deprecated array only
for backward decoding compatibility. RFID feedback never schedules a document
save or registry publication. On
Apple Watch, where SBJDocuments does not provide package sessions, the registry
is a read-only view of locally available legacy registrations; Watch does not publish tables. No local or cloud cross-device
document synchronization or installation picker is introduced in this phase.

For Debug builds with a document-backed registry, Explorer also imports the two
original TrainStation firmware tag/matrix rows once per installation, after the
ordinary legacy migration. Existing records using either RFID (as primary or
secondary identity) remain unchanged. The seed marker is saved with the document;
removing a seeded record does not recreate it on the next launch. New debug seeds are Maersk and 58OO8; an existing 8OO8/8008 label on the second known UID is corrected in Debug without altering its matrix or identity. Release builds
do not seed records, but continue to respect any records already saved in the
installation. The original unknown-tag fallback is not a registration, and
seeding grants no station publication permission. Debug also seeds the station's
own logical facility with the legacy diamond on its first ready connection,
including documents with the two older seeds. Existing custom station images
are preserved and a separate marker prevents reseeding on subsequent connections.

The main station page offers explicit publication authorization immediately below the
RFID label, above the matrix and docking controls. Authorizing it replaces the
EEPROM table with the entire saved application projection, including the station's
own idle image. Device Information has only generic identity, output and
characteristic data; it has no publish button or custom matrix renderer. Thereafter
connected authorized stations receive saved changes, including explicit removals.
Disabling publication leaves the existing station EEPROM table intact. A station
does not need Explorer to resolve tags and display its saved images.

The station's typed Arduino RFID component includes its firmware timeout.
The main station UI groups current RFID identity, registry
status/actions, and timeout above the matrix. Timeout uses the shared
SBJStructure duration formatter (minutes:seconds); the explicit timeout draft
accepts m:ss or seconds, with Apply and zero meaning off. The firmware has a
60-second factory default, retains previously saved settings, and holds the
current tag and image during Passive or Charging docking only when the sensor
is explicitly configured. Unknown feedback never holds the RFID timeout. A
transition out of confirmed docking starts a full fresh timeout. The firmware restores its idle matrix after
undocked expiry even without Explorer. No host timer races the reader's
empty-UID feedback.
The old firmware has no timeout property; upload the updated station sketch.

The station label only presents current reader feedback and otherwise says
Unknown. The browser and system reports project currently reported tags; when
a reader clears or disconnects its report disappears. Neither RFID status nor
history is part of the registry editor. An RFID report does not imply that the
tagged equipment is connected or moving.  Backgrounding or explicit exit attempts the ordinary shutdown sequence; confirm physical outputs before leaving connected equipment unattended.

Follow [Explorer acceptance](Testing.md) on the supported destinations. For reuse in applications with other equipment, use the [facility factory](../IoTFacilities/Facilities.md) rather than copying the sample's service registrations.
