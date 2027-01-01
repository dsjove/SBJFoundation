#pragma once

#include <Arduino.h>

// UNO R4 WiFi station connector assignments. Reserved inputs do not
// enable their adapters: actual hardware traits still live in config.h.
namespace StationPins
{
  inline constexpr int rfidIrq = 2;
  inline constexpr int lightCalibration = 4;
  inline constexpr int rfidReset = 9;
  inline constexpr int rfidChipSelect = 10;
  // Default SPI bus: D11 COPI, D12 CIPO, D13 SCK.
  inline constexpr int docking = A0;
  inline constexpr int lightA = A1;
  inline constexpr int lightB = A2;
}
