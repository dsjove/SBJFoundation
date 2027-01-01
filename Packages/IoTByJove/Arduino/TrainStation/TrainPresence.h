#pragma once

#include "PresenceEvidence.h"
#include "TrainPresenceTimeout.h"

class TrainPresence
{
public:
  enum class State : uint8_t
  {
    NoDetection = 0,
    Detected = 1,
    Suspected = 2
  };

  explicit TrainPresence(uint32_t departureGraceMs)
  : _departureGraceMs(departureGraceMs)
  {
  }

  State state() const { return _state; }
  uint32_t seconds() const { return _timeout.seconds(); }
  bool setSeconds(uint32_t seconds) { return _timeout.setSeconds(seconds); }

  // All readings for this poll are combined before any expiry is considered.
  // Return true once when a previously detected presence ends.
  bool update(uint32_t now, PresenceEvidence dock, PresenceEvidence light, bool arrived)
  {
    const auto occupied = PresenceEvidence::Occupied;
    const auto clear = PresenceEvidence::Clear;
    const bool held = dock == occupied || light == occupied;
    const bool definitive = arrived || dock == occupied;
    const bool active = _state != State::NoDetection;

    if (definitive)
    {
      _state = State::Detected;
    }
    else if (held && !active)
    {
      _state = State::Suspected;
    }

    if (arrived || (!active && _state != State::NoDetection))
    {
      _timeout.detected(now);
    }
    _timeout.setPhysicalPresence(held, now);

    // A new positive wins over stale negative readings, even at the deadline.
    // A continuously clear sensor that never saw this train is not departure.
    if (held || arrived)
    {
      _dockDeparture = _lightDeparture = false;
    }
    else if (active)
    {
      const bool pending = _dockDeparture || _lightDeparture;
      // A clear level only matters if that sensor previously saw this train.
      // If the sensor which furnished departure evidence becomes unavailable,
      // that evidence is no longer trustworthy.
      _dockDeparture = dock == clear && (_dockDeparture || _dock == occupied);
      _lightDeparture = light == clear && (_lightDeparture || _light == occupied);
      const bool departure = _dockDeparture || _lightDeparture;
      if (departure && !pending)
      {
        _departureStart = now;
      }
      else if (pending && !departure)
      {
        _timeout.detected(now);
      }
    }

    _dock = dock;
    _light = light;

    if (_state == State::NoDetection)
    {
      return false;
    }

    // A measured departure is independent of the optional silence fallback.
    const bool departure = _dockDeparture || _lightDeparture;
    if (departure ? now - _departureStart >= _departureGraceMs : _timeout.expire(now))
    {
      _timeout.clear();
      _dockDeparture = _lightDeparture = false;
      _state = State::NoDetection;
      return true;
    }
    return false;
  }

private:
  const uint32_t _departureGraceMs;
  TrainPresenceTimeout _timeout;
  State _state = State::NoDetection;
  PresenceEvidence _dock = PresenceEvidence::Unknown;
  PresenceEvidence _light = PresenceEvidence::Unknown;
  bool _dockDeparture = false;
  bool _lightDeparture = false;
  uint32_t _departureStart = 0;
};
