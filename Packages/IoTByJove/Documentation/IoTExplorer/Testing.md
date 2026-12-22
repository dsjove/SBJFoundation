# Explorer acceptance

IoT Explorer is the hands-on acceptance test for API usability and real equipment operations. Build and run the sample on each supported destination; no application unit-test target is required. Evaluate how naturally the framework expresses the installed equipment, groupings, and view selection. Follow [transport](../IoTByJove/Testing.md), [vendor](../IoTVendors/Testing.md), [facility](../IoTFacilities/Testing.md) and [assistant](../IoTAI/Testing.md) verification for the corresponding underlying behavior.

- On non-Watch destinations, retain two connections while switching selection, browsing back and pausing discovery. Disconnect one and check the other remains responsive. Background and reset with multiple connections; check normal shutdown and warnings for incomplete release.
- On Watch, verify navigation owns one connection, stops discovery before opening it and resumes requested scanning only after release. Try Back, explicit disconnect, radio loss and report/name presentation.
- Confirm discovery and diagnostic reports remain usable without an assistant, and the timestamped bounded log scrolls back through earlier messages on both unsupported and unavailable-model destinations. With inference available, check pre-acquisition/live status arrives once in order and no duplicate prompt occurs.
- On desktop, resize the native split panes and assistant panel; confirm the composer remains usable. On compact destinations, resize the entire assistant panel and check report sheets and independent selection. Check layout preferences after relaunch, keyboard and remote focus, accessibility, Crown and gesture controls.
- With unloaded equipment, exercise the configured output profiles and stop controls. Verify battery feedback and polling end on shutdown, requested outputs remain distinct from measurements, and independently controlled equipment stays independent.
- Assign a tag, power off the assigned device, and observe the reader while another device is selected. Confirm historical sightings without an inferred connection. Forget and relaunch; verify saved names, tags and sightings follow their supported persistence contract.
- Check an inspection-only peripheral and each registered custom controller. Editing a name draft or display draft must not send a command before applying. Confirm unknown devices never receive vendor operations.

Record hardware and firmware, destination and failures rather than inferring acceptance from a successful build.

- Rebuild with the split station grouping. On non-Watch destinations, connect both roles in either order and switch selection. Release the first role while the second remains available; then release the last and check that the physical link and subscriptions end. Reconnect and verify fresh components and names. On Watch, verify the single connection rule remains in effect.
- Observe docking feedback for none, passive and charging on the deployed firmware; absent and unrecognized codes must remain unknown. Verify the default setup has no PF command route and the display draft still requires explicit Apply.
- With inference available, resolve and read a configured Cube or Jove output, comparing requested values and feedback with manual controls. Ask for a change and verify no command is offered or dispatched. Repeat after removal and reconnect.
