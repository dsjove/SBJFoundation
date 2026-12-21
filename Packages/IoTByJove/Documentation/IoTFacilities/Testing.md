# Facility verification

Tests use in-memory scanner sources and the production repository to exercise matching, shared connection leases, duplicate identities, sorting after renames, replacement, removal, rediscovery and retained control/feedback. Device report tests verify detached snapshots, independent name sources, disclosure and no writes from inspection. Power tests cover calibration, replacement keys, late results, repeat stop, route loss and wiring validation. RFID tests cover exact assignment, independent observations and detached reports. Matrix gesture tests cover painting, interpolation, bounds and movement without hardware calls.

## Equipment acceptance

- Connect configured equipment with unloaded motors. Verify independent and coordinated outputs, inversion, threshold behavior on both sides of the boundary, lighting range, omitted ports and monitoring-only profiles. Adjust a threshold during a nonzero request and check reapplication; changing it at zero must not regenerate a pending stop.
- Confirm stop and disconnect use their distinct paths; abrupt link loss makes the result uncertain. Confirm retained controls from a removed session cannot issue new commands. For Power Functions check duplicate or overlapping roster assignments, tag identity and transmitter loss.
- Exercise RFID assignment and independent reader samples; an inactive tagged device can have a historical sighting but not an active command route.
- Verify an inspector presents the declared capabilities and cached feedback without automatic reads, writes or subscriptions. Check that reported name changes do not write vendor names.
- Verify display feedback populates an unedited draft; drawing, movement, exporting and loading feedback never write. Only Apply requests transmission. Subsequent feedback remains independently visible.

The [power guide](PowerCapabilities.md) and [facility ownership](Facilities.md) explain these contracts. Test vendor framing separately with [vendor checks](../IoTVendors/Testing.md).
