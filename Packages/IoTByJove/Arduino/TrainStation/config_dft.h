#pragma once

#include "StationPins.h"
namespace config
{

inline constexpr const char* serviceName = "Train Station";
using MatrixR4DTraits = MatrixR4DTraitsDft;
// Docking is deliberately unavailable until the analog circuit is installed
// and calibrated. The default traits disable the pin and polling entirely.
using TrainDockSensorTraits = TrainDockSensorTraitsDft;
struct RFIDBroadcasterTraits : RFIDBroadcasterTraitsDft
{
  static constexpr uint8_t SsPin = StationPins::rfidChipSelect;
  using RstPin = PinIO<StationPins::rfidReset, GpioMode::DigitalOut>;
  using IrqPin = PinIO<StationPins::rfidIrq, GpioMode::DigitalIn>;
};
// Reserved: StationPins::docking, lightA, lightB, lightCalibration.
// Keep the adapters disabled until actual wiring and thresholds are known.
using TrainLightSensorTraits = TrainLightSensorTraitsDft;
struct TrainPresenceTraits : TrainPresenceTraitsDft
{
  using RFIDReader = RFIDBroadcasterTraits;
  using Dock = TrainDockSensorTraits;
  using Light = TrainLightSensorTraits;
};
inline constexpr int rfidTimeoutEEPROMAddress = 0;
inline constexpr int registryEEPROMFirstAddress = 1024;
inline constexpr int registryEEPROMSlotStride = 1024;
// Separate erase block for button-triggered optical calibration.
inline constexpr int lightCalibrationEEPROMAddress = 3072;
inline constexpr uint16_t lightCalibrationHardwareVersion = 1;
inline constexpr MatrixR4Value::Value unknownLogo = {0x0f01f811, 0x80180700, 0x60000060};
}
