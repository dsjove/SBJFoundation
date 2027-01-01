# Arduino firmware

The firmware project is rooted here, independently of the Swift package.
Phase 1 migrates **TrainStation** from the legacy IOT repository. Its
`src/` contains the dependency closure of the BLE helper, matrix, RFID
and PinIO/task scheduling headers. No other legacy sketches or unused
ESP-only storage libraries are migrated. When the second sketch moves,
extract common headers into a shared Arduino library.

- [TrainStation](TrainStation/README.md) — wiring and firmware entry point
- [Station protocol, review and acceptance](../Documentation/Arduino/Station.md)
- [Development environment comparison](../Documentation/Arduino/Development.md)

## Version control

The Arduino root `.gitignore` excludes generated PlatformIO libraries and
builds, local CLion metadata, generated VS Code data, Arduino CLI/IDE
compiler output and serial monitor logs. Keep source, tests, `platformio.ini`,
`TrainStation/config.h` and `TrainStation/config_dft.h` under version
control. The active installation configuration is deliberately included so
a clean checkout can compile without a manually copied header. Do not
commit device credentials or personal IDE state.

## Integrated development on macOS

1. Install [VS Code](https://code.visualstudio.com/) and the
   [PlatformIO IDE extension](https://platformio.org/install/ide?install=vscode).
2. Open **IoTByJove/Arduino** as the folder. PlatformIO reads `platformio.ini`,
   installs the specified platform/toolchain and resolves libraries. The
   firmware is ordinary C++17 (`TrainStation/TrainStation.cpp`), not generated
   C++ from an Arduino sketch.
3. In PlatformIO's **Project Tasks → station**, use **Build**, **Upload**
   and **Monitor**. Select the Uno R4 WiFi USB port if auto-detection fails.
   The monitor runs at 115200 baud, adds timestamps and writes a
   `platformio-device-monitor-*.log` file in the working directory.
4. Under **native**, use **Test** to run the firmware's hardware-independent
   C++ Unity tests on the Mac, including the production-station integration test with simulated peripherals. The station target is separate from host tests.
5. For source-level debugging, select the `station_debug` environment.
   The project enables a debug build and an initial breakpoint at setup;
   the board definition lists CMSIS-DAP as its default/on-board probe.
   Actual target connection and stepping require validation with the physical board. Serial monitoring is the baseline workflow.

The board is `uno_r4_wifi` in the Renesas RA platform. The RA4M1 runs the
station, not the ESP32-S3 connectivity coprocessor. SPI, EEPROM and Arduino_LED_Matrix
are core libraries; ArduinoBLE, TaskScheduler and MFRC522 have explicit
initial version pins in `platformio.ini`. These versions are candidates,
not a certified hardware-tested combination. MFRC522's older manifest does
not list Renesas; framework compatibility is used for library discovery,
and real target compilation and SPI testing are required.

CLion users can open the same PlatformIO project using its integrated
PlatformIO support. Use Tools → PlatformIO → PlatformIO Serial Monitor (or
right-click platformio.ini and choose the same action). Reset the connected
board with the monitor open to capture boot diagnostics. The station logs UID,
registry EEPROM load/save counts, timeout and selected matrix frame. Type `r` in the monitor to report the live registry, storage status and BLE packet count. Arduino IDE 2 remains a fallback: the comment-only
`TrainStation.ino` preserves its expected sketch entry point; the actual
setup/loop implementations are in C++. Choose the UNO R4 WiFi, install
the same libraries, and ensure C++17 compilation.

For CI (not required for daily development), the equivalent operations
are `pio run -e station`, `pio run -e station -t upload`,
`pio device monitor -e station`, and `pio test -e native`.

Configuration parsing succeeded in the delivery environment and the Renesas
platform installed. The target compiler installation did not finish within
the available download window. Native PlatformIO dependencies also timed
out; see the verification section in the station documentation.
