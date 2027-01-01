# Facility verification

Tests use in-memory scanner sources and the production repository to exercise matching, shared connection leases, duplicate identities, sorting after renames, replacement, removal, rediscovery and retained control/feedback. Device report tests verify detached snapshots, independent name sources, disclosure and no writes from inspection. Power tests cover calibration, replacement keys, late results, repeat stop, route loss and wiring validation. RFID tests cover exact assignment, independent observations and detached reports. Matrix gesture tests cover painting, interpolation, bounds and movement without hardware calls.

## Equipment acceptance

- Connect configured equipment with unloaded motors. Verify independent and coordinated outputs, inversion, threshold behavior on both sides of the boundary, lighting range, omitted ports and monitoring-only profiles. Adjust a threshold during a nonzero request and check reapplication; changing it at zero must not regenerate a pending stop.
- Confirm stop and disconnect use their distinct paths; abrupt link loss makes the result uncertain. Confirm retained controls from a removed session cannot issue new commands. For Power Functions check duplicate or overlapping roster assignments, tag identity and transmitter loss.
- Exercise RFID assignment and independent reader samples; an inactive tagged device may have a current report at a connected reader but not an active command route; empty feedback or disconnect removes the report without editing the registry.
- Verify an inspector presents the declared capabilities and cached feedback without automatic reads, writes or subscriptions. Check that reported name changes do not write vendor names.
- Verify display feedback populates an unedited draft; drawing, movement, exporting and loading feedback never write. Only Apply requests transmission. Subsequent feedback remains independently visible.

The [power guide](PowerCapabilities.md) and [facility ownership](Facilities.md) explain these contracts. Test vendor framing separately with [vendor checks](../IoTVendors/Testing.md).

## Composed equipment

The composition regressions use actual facility adapters with in-memory scanner snapshots. Verify missing and ambiguous roles, independent presentation identity, shared leases, partial connection failure, rediscovery, removal of stale entries, and one component construction per physical session. A hidden physical power component remains eligible for the existing reviewed system stop while its composition leases the route; check stale review rejection against that component's request revision. On real hardware, verify multiple logical panels can share a connection, one panel's release leaves the other operating, and a required peripheral's disappearance removes the corresponding composite without issuing new commands through stale controls.

The structural inspection regression checks the production power channel rather than a parallel fixture: requested output is read-only metadata, the property overlay selects feedback for reading and the existing control setter for writing, the request/calibration helpers are excluded from structural method dispatch, and reading definitions does not submit commands. The live precheck rejects unavailable or out-of-range proposals without issuing a command. Controller session tests also retain an old component across reconnection to verify it cannot submit into the replacement session.


The composition integration tests also verify that a presentation is associated with the actual discovered model, that rendering is deferred, and typed facility groups follow the actual model instances and their removal. Projected component groups share a single reconnectable physical session; verify application-defined groupings during Explorer acceptance.


Scoped lifetime tests verify reverse cleanup order, one generation across shared logical roles, deferred live view construction, replacement view identity, and rejection of operations through retired components. Scoped relay and RFID regressions verify that a retained relay stays unavailable after another generation connects, and that a retired reader cannot update the observation registry. Facility context bindings reject requests when host admission changes or an entry releases ownership. Test component views on supported Apple destinations, including draft reset on reconnection and direct controller calibration.

Verify docking feedback distinguishes absent, unrecognized, undocked and charging observations without writing; verify registration and shared session teardown. Test the event log with explicit timestamps, repeated messages and capacity. On each supported UI destination verify the optional host, browser, control and report surfaces, including reset, saved labels and navigation-owned connection release.


### Facility registry

`FacilityRegistryTests` covers typed stable identities, label and binding independence,
scoped role collisions, exact UID bytes, atomic rejection, passive RFID registrations,
current observations with no registry mutation, durable-snapshot publication authorization (including
the empty-table distinction), record coding and malformed images. Exercise the
application document and real persistence confirmation using [Explorer acceptance](../IoTExplorer/Testing.md).
