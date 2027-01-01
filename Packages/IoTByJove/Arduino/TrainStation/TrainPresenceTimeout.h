#pragma once
#include <array>
#include <cstddef>
#include <cstdint>
#include <limits>

// Station-owned absence clock. No BLE or hardware dependencies; expiry is a
// one-shot event. Physical presence holds the current tag and resets the
// absence clock; losing all holding evidence starts a full fallback. Accumulate silence age
// even when disabled so re-enabling cannot resurrect a stale tag after wrap.
class TrainPresenceTimeout
{
public:
  static constexpr uint32_t defaultSeconds = 60;
  static constexpr uint32_t maxSeconds = std::numeric_limits<uint32_t>::max() / 1000u;
  using WireValue = std::array<uint8_t, 4>;
  using StoredValue = std::array<uint32_t, 3>;
  static constexpr uint32_t storageMagic = 0x52464931u; // RFI1 setting version

  static bool valid(uint32_t seconds) { return seconds <= maxSeconds; }

  uint32_t seconds() const { return _seconds; }
  bool setSeconds(uint32_t seconds)
  {
    if (!valid(seconds)) return false;
    _seconds = seconds;
    return true;
  }

  void detected(uint32_t now)
  {
    _active = true;
    _ageMS = 0;
    _lastTick = now;
  }

  // Presence is supplied by a local sensor, not an app connection or RFID
  // event. This clock never synthesizes a tag or decides departure policy.
  void setPhysicalPresence(bool present, uint32_t now)
  {
    if (_present == present) return;
    _present = present;
    _ageMS = 0;
    _lastTick = now;
  }

  void clear() { _active = false; }

  bool expire(uint32_t now)
  {
    if (!_active || _present) return false;
    const uint32_t delta = now - _lastTick;
    _lastTick = now;
    constexpr uint32_t max = std::numeric_limits<uint32_t>::max();
    _ageMS = delta > max - _ageMS ? max : _ageMS + delta;
    if (_seconds == 0 || _ageMS < _seconds * 1000u) return false;
    _active = false;
    return true;
  }

  static WireValue encode(uint32_t seconds)
  {
    return {uint8_t(seconds), uint8_t(seconds >> 8),
      uint8_t(seconds >> 16), uint8_t(seconds >> 24)};
  }

  static bool decode(const uint8_t* p, size_t n, uint32_t& seconds)
  {
    if (n != WireValue{}.size()) return false;
    const uint32_t value = uint32_t(p[0]) | (uint32_t(p[1]) << 8) |
      (uint32_t(p[2]) << 16) | (uint32_t(p[3]) << 24);
    if (!valid(value)) return false;
    seconds = value;
    return true;
  }

  // EEPROM stores this setting independently of the application-owned registry.
  // Reject erased/partial/invalid records on boot.
  static StoredValue stored(uint32_t seconds)
  {
    return {storageMagic, seconds, ~seconds};
  }

  static bool restore(const StoredValue& value, uint32_t& seconds)
  {
    if (value[0] != storageMagic || value[2] != ~value[1] || !valid(value[1])) return false;
    seconds = value[1];
    return true;
  }

private:
  uint32_t _seconds = defaultSeconds;
  uint32_t _lastTick = 0;
  uint32_t _ageMS = 0;
  bool _active = false;
  bool _present = false;
};
