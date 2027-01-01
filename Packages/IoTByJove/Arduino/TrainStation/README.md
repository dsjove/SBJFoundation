# Train Station

Arduino UNO R4 WiFi (RA4M1) with 12×8 onboard LED matrix, MFRC522 RFID reader,
optional optical and docking sensors, and onboard EEPROM registry storage.

| Hardware | Configuration |
| --- | --- |
| RFID RC522 | SPI, CS D10, reset D9, IRQ D2 input |
| Registry | Built-in EEPROM, alternating 1 KiB blocks at addresses 1024 and 2048 |
| Docking | Disabled (no verified wiring); feedback is Unknown |
| Light | Both beams and calibration button disabled; calibration block at 3072 |
| LED matrix | Existing physical X and Y flips, 100 ms animation frames |
| BLE | Train Station, deployed UUID namespace unchanged |

## Full station pinout (UNO R4 WiFi)

Existing RFID wiring is retained. New connector reservations are defined in
`StationPins.h`. Both alternate sensor adapters are still disabled in the
supplied configurations; reserving pins does not activate hardware.

| UNO R4 pin | Peripheral connection | Configuration |
| --- | --- | --- |
| 3.3V | RC522 3.3V/VCC | Existing power |
| GND | RC522 GND; signal circuit common reference | Existing power |
| D2 | RC522 IRQ | New plain input, no pull-up; not yet used for interrupts |
| D4 | Calibration pushbutton to GND | Reserved; internal pull-up when enabled |
| D9 | RC522 RST | Existing output |
| D10 | RC522 SDA/SS (SPI chip select, not I2C) | Existing output |
| D11 | RC522 MOSI/COPI | Existing SPI output |
| D12 | RC522 MISO/CIPO | Existing SPI input |
| D13 | RC522 SCK | Existing SPI clock |
| A0 | Conditioned docking/charging sense voltage | Reserved, disabled |
| A1 | Conditioned optical beam A analog signal | Reserved, disabled |
| A2 | Conditioned optical beam B analog signal | Reserved, disabled |

D0/D1 (hardware UART), D3, D5–D8, A3, A4/A5 (I2C) remain available.
The onboard matrix, BLE, EEPROM and USB serial require no additional external
signal pins. Optical light sources need appropriate power/current limiting;
no software-controlled emitter pin is currently assigned.

The R4 digital headers use 5 V logic; the RC522 is a 3.3 V device. Preserve
suitable SPI/reset level translation and use an appropriate IRQ level
interface; never enable a 5 V pull-up on the reader's IRQ or wire 5 V directly
to its logic inputs. Verify optical and docking signals remain within the
ADC's configured input range; do not connect charging power directly to A0.
Before enabling the sensors, configure measured polarity, hysteresis, noise
limits and thresholds in the installation traits. Docking needs a defined
idle voltage even when unplugged. The old D7 docking assignment is not an
analog input on the R4 and is superseded by the A0 reservation.

Sources: [UNO R4 WiFi full pinout](https://docs.arduino.cc/resources/pinouts/ABX00087-full-pinout.pdf),
[board datasheet](https://docs.arduino.cc/resources/datasheets/ABX00087-datasheet.pdf),
[MFRC522 datasheet](https://www.nxp.com/docs/en/data-sheet/MFRC522.pdf).

The app supplies RFID-to-logo associations. Boot loads the newest valid EEPROM
snapshot; an unknown tag uses the built-in question mark. There is no hard-coded
tag roster and no firmware-side registration on Apply. Live drawing is
transient. Normal Apply and RFID detection retain the transition algorithm.
A valid RFID scan selects the tag and signals arrival. The station's
`TrainPresenceController` combines all evidence, owns the absence timer,
and preserves the existing RFID scan/recovery and BLE protocol. RFID-only
behavior is unchanged. Default silence fallback: 60 seconds (saved settings
retained). Docking Passive/Charging and a stable interrupted optical beam
hold the selection. Once previously occupied sensors clear, a 3-second
departure grace allows a new sighting or physical presence to cancel expiry.
Unknown inputs do not assert presence or departure. Zero disables the
silence fallback, not measured departure. Neither optical nor docking
detection creates a tag identity.

For optical hardware, define one or two beam traits with measured ADC range,
polarity, clear/block hysteresis and calibration noise limit, plus a physical
pull-up button. Press the button on an empty track to collect a one-second
unobstructed baseline without blocking the scheduler. Calibration is saved
in EEPROM and checked on boot; invalid readings are rejected. Optical input
is debounced, and the two-beam configuration requires both clear for negative
evidence. The default disabled traits perform no sensor I/O. The serial
registry report (`r`) includes sensor configuration and presence state.
Read the station protocol guide for the full timing and acceptance details.

The firmware entry point is `TrainStation.cpp` (setup and loop); the minimal
`TrainStation.ino` only supports opening this directory in Arduino IDE.

See [build and tests](../README.md) and [BLE protocol and checklist](../../Documentation/Arduino/Station.md).
