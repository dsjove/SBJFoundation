# Arduino development environments — December 2026

The choice for IoTByJove is not just an IDE. The project has multi-file
C++ firmware, shared code, Renesas UNO R4 today and possible ESP32 targets,
Swift in the same repository, and a need for explicit dependency versions,
real compiler diagnostics, serial upload and CI/host testing. Choose a build
authority first, then an editor. Keep board control outside the editor where
possible.

| Environment | Advantages | Disadvantages / fit |
| --- | --- | --- |
| Arduino IDE 2 | Official board/library manager, directly opens sketch, USB upload, serial monitor/plotter, simple hardware bring-up; basic C++ completion | Sketch-oriented project model, dependency/version state not inherently tied to repo, less powerful refactoring and multi-project navigation. Best as a hardware diagnostic/fallback rather than main editor. |
| Arduino CLI + build scripts | Official board packages, repeatable commands, scripts/CI, upload and monitor, compile database, sketch.yaml supports pinning core/library versions | You supply the editor, index configuration and good debugging UX. Pin versions after first verified target build. |
| VS Code + clangd + Arduino CLI | C++ indexing and navigation using actual compiler flags, Git, tasks, terminal, workspaces spanning Swift and firmware, tools remain independent of editor | clangd needs accurate compile commands and often cross-compiler query-driver configuration; .ino preprocessing can give imperfect indexing; no one-click product workflow without task setup. |
| VS Code + PlatformIO (selected) | Rich embedded project model, platformio.ini, dependency manager, serial monitor, test host/target, board-specific configurations and upload/debug workflows; Renesas RA platform lists UNO R4 WiFi | Different board/core package distribution and conventions from Arduino CLI; versions can lag or differ from official core. Existing sketches/library layouts need integration and board regression testing. |
| CLion + PlatformIO | Strong C++ navigation, inspections, refactoring, templates; embedded project/debug tooling; bundled PlatformIO integration in current CLion | More setup/resource overhead, possible licensing considerations, same PlatformIO board-core differences. Excellent if C++ editing experience is priority; test with current R4 libraries. |
| CLion + compilation database + CLI | Strong C++ editor without switching the build authority | Compilation database project support is not a fully integrated sketch upload/debug environment; generated .ino source and headers may need indexing configuration. |
| Xcode with external Make/CLI commands | Familiar macOS workflow and same repo as Swift; native C++ editing and source control, external build commands possible | Native indexing assumes Apple toolchains/configurations; Arduino board libraries/compiler flags and serial monitor aren't integrated. Avoid pretending firmware is an Apple executable or maintaining duplicate build settings. |
| VS Code Arduino Community Edition | Sketch-oriented controls in familiar VS Code; community fork integrates CLI, Board Manager, upload and serial monitor | The original Microsoft extension was retired in 2024; the fork is not the original vendor and needs maintenance/compatibility evaluation. Prefer CLI directly if extension is the source of friction. |
| Arduino Cloud Editor | Browser-based, board setup, cloud compilation and a local agent for USB upload, portable access | Online workflow, cloud sketch storage and agent, poor fit for local multi-language package and Git-first dependency ownership. |
| Arduino IDE 1.x | Familiar, lightweight for some legacy sketches | Older tooling and weak code navigation, not a strategic choice for a new consolidation. |
| Vendor-native IDEs (Renesas e2 studio/FSP; ESP-IDF for ESP32) | Fine-grained MCU debugging, peripheral control, RTOS/native framework access | Switches abstraction/core and library compatibility; overhead disproportionate for this ArduinoBLE station. Consider for a future target only when Arduino APIs are the limiting factor. |

## Recommendation for the integrated workflow

1. Standardize on **PlatformIO** as the firmware project and build authority,
   with **VS Code + PlatformIO IDE** as the first integrated editor. Open
   Arduino/ directly: build, upload, monitor and run host tests through Project
   Tasks. The checked-in platformio.ini owns compiler options, board and
   dependency versions. The project no longer requires a Makefile or shell
   test runner.
2. If the C++ editing experience is unsatisfactory, open the same project
   with **CLion + PlatformIO**. Its indexing, navigation and refactoring are
   attractive for the multi-file station; the firmware build configuration
   need not be rewritten. This is a particularly worthwhile trial for someone
   accustomed to Xcode's integrated project experience.
3. Serial logs at 115200 baud with timestamps and automatic capture are the
   standard diagnostics. The debug environment is available for an actual
   probe/board trial. A debug build does not itself establish that hardware
   stepping or breakpoints work.
4. Verify the installed board/core and library combination on the UNO R4 WiFi.
   Initial pins in platformio.ini are explicit, but not yet proven by a complete
   target build. Verify BLE, matrix, RFID and EEPROM on hardware, especially the
   legacy MFRC522 library. Keep Arduino IDE 2 for official-board troubleshooting
   rather than daily firmware development.
5. Keep SwiftPM and the firmware project separate in the same repository.
   They share wire contracts, not compilers. Arduino/ is the portable firmware
   root. Ordinary .cpp and .h source files improve C++ indexing across editors.

## Official references

- Arduino CLI [compile command](https://docs.arduino.cc/arduino-cli/commands-reference/arduino-cli_compile) and [build profiles](https://docs.arduino.cc/arduino-cli/sketch-project-file/).
- Arduino IDE 2 [serial monitor](https://docs.arduino.cc/software/ide-v2/tutorials/ide-v2-serial-monitor/).
- [clangd project setup](https://clangd.llvm.org/installation).
- PlatformIO [IDE for VS Code](https://docs.platformio.org/en/latest/integration/ide/vscode.html), [device monitor](https://docs.platformio.org/en/latest/core/userguide/device/cmd_monitor.html), [test runner](https://docs.platformio.org/en/latest/advanced/unit-testing/index.html).
- PlatformIO [UNO R4 WiFi board](https://docs.piolabs.com/hardware/boards/renesas-ra/uno-r4-wifi) and [Renesas RA platform](https://docs.piolabs.com/hardware/platforms/renesas-ra).
- CLion [PlatformIO integration](https://www.jetbrains.com/help/clion/platformio.html), [embedded development](https://www.jetbrains.com/help/clion/embedded-overview.html).
- [Microsoft Arduino extension retirement](https://github.com/microsoft/vscode-arduino/issues/1760); [Community Edition](https://marketplace.visualstudio.com/items?itemName=vscode-arduino.vscode-arduino-community).
- [Arduino Cloud Editor](https://docs.arduino.cc/arduino-cloud/sketches-editor/cloud-editor-overview).
