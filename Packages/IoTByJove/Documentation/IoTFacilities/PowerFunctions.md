# Power Functions and RFID

A station reports a sighting. A roster maps the exact tag bytes to an installed device. An explicitly chosen transmitter carries commands. The station and transmitter may be different peripherals. Renaming either one has no effect on routing.

## One application factory

Keep the identity stable in your installation data. Choose a roster for each tag namespace and transmitter. This example assumes the app already owns the connected reader and bridge.

```swift
import Foundation
import IoTByJove
import IoTVendors
import IoTFacilities

@OutputProfile
enum EquipmentProfile {
	static let drive: PFOutput = .init("Drive", role: .motor(idlePercent: 6.25), ports: [.A])
	static let lamps: PFOutput = .init("Lights", role: .lighting, ports: [.B])
}

@MainActor
func makeFleet(
	identity: UUID,
	reader: BLERFIDProducer,
	transmitter: any PFTransmitter
) throws -> (FacilityRepository, UUID) {
	let fleet = FacilityRepository()
	let installation = try PFInstallation(
		identity: identity, tag: Data([1, 0]), name: "Express",
		channel: 1, mode: .single, timeout: 180, outputs: EquipmentProfile.outputs
	)
	let scanner = try fleet.addPowerFunctions(transmitter: transmitter, installations: [installation])
	let subscription = reader.subscribe(scanner)
	fleet.setScanning(true)
	return (fleet, subscription)
}
```

Retain the repository. Pair the returned key with that specific reader and call `reader.unsubscribe(key)` when removing the source. Call `fleet.shutdown()` before tearing down the transmitter. Scanning controls presence updates. A zero timeout keeps a discovered device until removal. Nonzero timeouts use the existing periodic PFClient pruning. Reader silence and transmitter availability are independent.

The reader seeds its display from cached data. Only new samples reach subscribers. Each nonzero notification yields an event, including a repeat inside the noise window. Use `anotherRound` to distinguish a new observation sequence. Use every sighting for presence. Preserve the sample's reader timestamp and host date independently.

## Wiring and evidence

Use a single output with `ports: [.A, .B], inverted: [.B]` for opposed motors. Omit unused ports. A roster rejects duplicate tags, installation IDs and overlapping channel/port assignments. The app must coordinate any additional rosters sharing a physical transmitter.

`@OutputProfile` collects explicitly typed static constants in source order. A plain array works equally well. Construction and validation remain ordinary Swift. The macro never connects, subscribes or writes.

Motor requests range from −100 to 100 percent. Lighting starts at zero. The adapter rounds calibrated percentages to signed levels from −127 to 127. A pair requires two sequential commands. Losing the route mid-pair may leave only one submitted. PF submission provides no physical acknowledgment. Removal attempts ordinary zeros while the bridge is connected and invalidates retained controls. Call fullStop while the transmitter is available and verify the result on the hardware.
