# Vendor verification

The vendor tests cover Circuit Cube wire bytes, name validation/readback, power encoding and parser failure; Jove register feedback; Arduino frame encoding and transformations; ESP URL and response behavior; and Power Functions command packing and identity. Test localizable labels by their semantic mapping, not literal text. Protocol bytes and exported data are stable contracts and should be asserted exactly. Structural vendor tests exercise explicit channel validation without changing the codec, matrix draft mutations and byte fidelity, live register feedback without echoing writes, and passive camera endpoint inspection. Live register and camera regressions verify absence of content/comparison conformances; matrix regressions preserve stored-value comparison without content evaluation.

## Circuit Cubes

Use the [vendor reference](Circuit%20Cubes.pdf). With unloaded motors, verify discovery, UART endpoints, battery reading, individual port commands, stop and reconnect. Read and record the original name. Confirm editing alone sends no request; apply a short valid name, one at the supported length limit and an invalid input. Verify readback and advertising independently, including after power cycle; restore the original name. Exercise rejection, delayed persistence, failed acknowledgments, stale packets and overlapping battery/name requests, and confirm no uncertain write is automatically retried.

Repeat with the optional write-only power mode configured by the sample. Compare firmware behavior, pacing, delayed packets and physical stop. Retain normal paced mode when unsolicited status packets can interfere with other exchanges. Trace flags in the vendor and transport source can aid diagnosis; opt-in traces can contain raw device data.

## Other adapters

- On Jove equipment, check independent motor, light, sensor, calibration and relay registers against reported data. Unrelated operations must not transmit a relay command.
- For an Arduino display, compare rendered feedback with physical pixels. Verify frame bit ordering and independent update feedback after a write.
- For Power Functions, verify the directed transmitter, each intended port and route loss mid-operation. A submission does not confirm receiver motion.
- For ESP, use an explicitly trusted origin, check discovery does not request a capture, request image bytes and exercise rapid light changes and an HTTP failure.

Use [facility testing](../IoTFacilities/Testing.md) for configured wiring, ownership and shutdown.
