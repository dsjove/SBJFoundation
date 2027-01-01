#pragma once

#include <cstdint>

// Unknown is not a negative measurement. Charging and optical observations
// arrive independently; RFID is an event, never a sustained level.
enum class PresenceEvidence : uint8_t
{
  Unknown,
  Clear,
  Occupied
};

// Stable level with asymmetric debounce. Losing a sensor invalidates its
// evidence immediately rather than turning it into a fabricated Clear.
template<typename Value, Value Unknown>
class StableSensorValue
{
public:
  Value value() const { return _value; }

  void update(Value measured, uint32_t now, uint32_t dwellMs)
  {
    if (measured == Unknown)
    {
      _candidate = _value = Unknown;
      return;
    }
    if (measured != _candidate)
    {
      _candidate = measured;
      _since = now;
    }
    if (now - _since >= dwellMs)
    {
      _value = _candidate;
    }
  }

private:
  Value _value = Unknown;
  Value _candidate = Unknown;
  uint32_t _since = 0;
};

