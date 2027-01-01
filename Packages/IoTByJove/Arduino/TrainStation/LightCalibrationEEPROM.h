#pragma once

#include <array>
#include <cstdint>

// A small versioned record; invalid or erased data never enables a beam.
// The hardware configuration version must change when wiring/calibration
// parameters change. No writes on boot, and no writes for unchanged values.
template<typename Light, int Address, uint16_t HardwareVersion = 1>
class LightCalibrationEEPROM
{
public:
  using Calibration = typename Light::Calibration;
  using Record = std::array<uint32_t, 4>;

  template<typename Memory>
  static bool load(Memory& memory, Calibration& values)
  {
    if constexpr (!Light::installed)
    {
      return false;
    }
    else
    {
      if (int(memory.length()) < Address + int(sizeof(Record))) return false;
      Record record{};
      memory.get(Address, record);
      if (record[0] != magic || record[1] != configuration ||
          record[3] != ~record[2])
      {
        return false;
      }
      values = {uint16_t(record[2]), uint16_t(record[2] >> 16)};
      return true;
    }
  }

  template<typename Memory>
  static bool save(Memory& memory, const Calibration& values)
  {
    if constexpr (!Light::installed)
    {
      return false;
    }
    else
    {
      if (int(memory.length()) < Address + int(sizeof(Record))) return false;
      const uint32_t packed = uint32_t(values[0]) | (uint32_t(values[1]) << 16);
      const Record record{magic, configuration, packed, ~packed};
      Record verified{};
      memory.get(Address, verified);
      if (verified == record) return true;
      memory.put(Address, record);
      memory.get(Address, verified);
      return verified == record;
    }
  }

private:
  static constexpr uint32_t magic = 0x4c434131u; // LCA1
  static constexpr uint32_t configuration = (uint32_t(HardwareVersion) << 16) | Light::beamMask;
};
