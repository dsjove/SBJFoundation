# Explorer acceptance

Build and run the sample on each supported destination. Follow [transport](../IoTByJove/Testing.md), [vendor](../IoTVendors/Testing.md), [facility](../IoTFacilities/Testing.md) and [assistant](../IoTAI/Testing.md) verification for the corresponding underlying behavior.

- On non-Watch destinations, retain two connections while switching selection, browsing back and pausing discovery. Disconnect one and check the other remains responsive. Background and reset with multiple connections; check normal shutdown and warnings for incomplete release.
- On Watch, verify navigation owns one connection, stops discovery before opening it and resumes requested scanning only after release. Try Back, explicit disconnect, radio loss and report/name presentation.
- Confirm discovery and diagnostic reports remain usable without an assistant. With inference available, check pre-acquisition/live status arrives once in order and no duplicate prompt or dispatch occurs.
- On desktop, resize the native split panes and assistant transcript; confirm the composer and pending review remain usable. On compact destinations, check report sheets and independent selection. Check layout preferences after relaunch, keyboard and remote focus, accessibility, Crown and gesture controls.
- With unloaded equipment, exercise the catalog's output profiles and stop controls. Verify battery feedback and polling end on shutdown, requested outputs remain distinct from measurements, and independently controlled equipment stays independent.
- Assign a tag, power off the assigned device, and observe the reader while another device is selected. Confirm historical sightings without an inferred connection. Forget and relaunch; verify saved names, tags and sightings follow their supported persistence contract.
- Check an inspection-only peripheral and each registered custom controller. Editing a name draft or display draft must not send a command before applying. Confirm unknown devices never receive vendor operations.

Record hardware and firmware, destination and failures rather than inferring acceptance from a successful build.
