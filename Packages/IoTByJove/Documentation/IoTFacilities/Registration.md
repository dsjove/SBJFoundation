# Facility registry

The registry describes the logical equipment in an installation. The existing
facility composition model defines its capabilities, component selection,
transport routes and shared leases. Neither replaces the other.

| Value | Meaning |
| --- | --- |
| Record UUID | Immutable internal key for resources and edits |
| Stable identity | RFID bytes, explicit identification name, namespaced hardware ID, or assigned UUID |
| Association | Optional logical facility UUID, optionally qualified by source when a role UUID is reused |
| Reported label | Optional application name; existing vendor, advertised, hardware and fallback name precedence otherwise remains |
| RFID | The primary UID if identity is RFID, otherwise an optional secondary UID |
| Matrix | Optional exact packed 12 × 8 Arduino frame |
| PNG | Optional independently chosen image, limited to 8 MB and 4096 × 4096 |
| Registry recipient | Explicit permission to project the installation to a station |

A passive tagged object can have a record with no discoverable device. Discovery
does not generate records or infer associations from a name or an RFID sample.
An explicit Match by name action in the registration editor is available for
an unbound RFID record.
Explorer's explicit Debug-only fixture is seeded after station readiness.
A person explicitly associates a record with a logical facility and can rebind
it when hardware moves. Stable composition IDs remain meaningful even when
their backing sources change; the registry does not move the components or
services itself. Source qualification disambiguates roles reused across
peripherals. A binding does not contain BLE service or characteristic addresses.
A change of association in the editor removes station publication permission.

RFID identity is the exact byte sequence including length and leading zeros.
Identity and optional tag are separately validated for uniqueness. A registered
name used as identity is independent of the optional editable label.
A malformed record or collision rejects the entire proposed change.

## Current RFID feedback

A facility's identity is independent of the reader and station. The reader
component owns its current RFID sample. The repository projects feedback from
connected, presented facilities into current observations; this is not a
separate location store. Empty feedback or a disconnected reader means unknown.
Two readers may report the same UID without creating two registrations or
inferring which location is correct. No observation changes the registry,
becomes document data, or triggers station publication.

## Presentation

`FacilityRegistryView` shows only saved registration configuration, without
operational status or discovery lists. It can create passive or offline records
and edit them without a connection. The association picker lists logical
facility entries. A station may open the same editor for an unregistered
current UID; saving is an explicit registration edit. To associate a train with both RFID and BLE, open its RFID
record, enter the exact logical facility name, select Match by name and Save.
Matching uses the existing discovered logical facility names and registered
names (including stable name identities), not BLE addresses. Multiple matching
bindings are ambiguous and must be disambiguated. If a matching facility has
already been registered without a tag, saving explicitly combines the two rows:
the RFID record UUID is retained, a name or hardware stable identity
from the BLE record is retained if compatible, and nonconflicting images are
preserved. Conflicting stable identities, images, other RFID tags or station
publication authorizations are rejected atomically; no automatic merging.
PNG import and matrix sketching are independent; the registry editor does not call BLE. The browser and controls use the PNG in preference to
the matrix, then the facility's original icon. Label edits do not rename a
device via the vendor API. Multiple projected roles sharing a BLE device do
not overwrite each other's labels.

## Persistence and projection

The host owns document selection, migration, durability, publishing authority
and offline copies. IoTFacilities does not depend on SBJDocuments.
[Explorer](../IoTExplorer/Explorer.md) demonstrates the document integration
using one app-owned installation and the shared SBJDocuments library.

A station's projection is a complete, sorted UID/matrix table plus its own idle
image, derived from the durably saved registry. The idle image comes from the
recipient's saved logical facility record and does not require a tag. A separate
fallback is supplied when the recipient has no registered image. It includes passive and offline records. The station's
existing vendor adapter validates its own UID lengths (4, 7 or 10 bytes) and
capacity (32 entries), stages the transaction and waits for the existing EEPROM
persistence confirmation. Unsupported UIDs or too many tags reject the complete
projection rather than silently truncating it. A nil projection means no
authorization or no durable data; a valid empty projection means explicitly
remove all tag registrations, while preserving the projected idle image. The application supplies the fallback matrix for
records without one.

Use device-managed setup and connection-generation teardown, never a view
appearance or direct registry write to dispatch packets. Explorer passes a
logical recipient binding to its station component factory; by default the
sample uses the one whole-device station facility. A differently composed app
can supply its own logical recipient and physical route. Registry changes do
not change deployed transport identities. See the [station contract](../Arduino/Station.md).
