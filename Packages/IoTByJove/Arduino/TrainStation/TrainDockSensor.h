#pragma once

#include "PresenceEvidence.h"
#include "src/PinIO/PinIO.h"

struct TrainDockSensorTraitsDft
{
  // Actual input circuitry and thresholds must be verified before enabling.
  using Pin = PinIO<PINIO_DISABLED_PIN, GpioMode::AnalogIn>;
  static constexpr const char* bleProperty = "01020002";
  static constexpr uint32_t debounceMs = 250;
};

template<typename Traits = TrainDockSensorTraitsDft>
class TrainDockSensor
{
public:
  enum class Docked : uint8_t
  {
    None = 0,
    Passive = 1,
    Charging = 2,
    Unknown = 0xff
  };

  static constexpr bool installed = Traits::Pin::enabled;

  void begin()
  {
    if constexpr (installed)
    {
      Traits::Pin::begin();
    }
  }

  Docked state() const { return _state; }

  static constexpr bool isPhysicalPresence(Docked state)
  {
    return installed && (state == Docked::Passive || state == Docked::Charging);
  }

  PresenceEvidence evidence() const
  {
    return _presence.value();
  }

  void poll(uint32_t now)
  {
    if constexpr (installed)
    {
      static_assert(Traits::passiveThreshold > 0 &&
        Traits::chargingThreshold > Traits::passiveThreshold,
        "Supply calibrated docking thresholds");
      auto measured = Docked::Unknown;
      if (Traits::Pin::isReady())
      {
        const auto value = Traits::Pin::read();
        measured = value < Traits::passiveThreshold ? Docked::None :
          value < Traits::chargingThreshold ? Docked::Passive : Docked::Charging;
      }
      const auto evidence = isPhysicalPresence(measured) ? PresenceEvidence::Occupied :
        measured == Docked::None ? PresenceEvidence::Clear : PresenceEvidence::Unknown;
      _presence.update(evidence, now, Traits::debounceMs);
      _stable.update(measured, now, Traits::debounceMs);
      switch (_presence.value())
      {
        case PresenceEvidence::Unknown:
          _state = Docked::Unknown;
          break;
        case PresenceEvidence::Clear:
          _state = Docked::None;
          break;
        case PresenceEvidence::Occupied:
          // Passive and Charging are equally positive, even if the
          // subtype fluctuates around its threshold during docking.
          if (isPhysicalPresence(_stable.value()))
          {
            _state = _stable.value();
          }
          else if (!isPhysicalPresence(_state) && isPhysicalPresence(measured))
          {
            _state = measured;
          }
          break;
      }
    }
  }

private:
  StableSensorValue<Docked, Docked::Unknown> _stable;
  StableSensorValue<PresenceEvidence, PresenceEvidence::Unknown> _presence;
  Docked _state = Docked::Unknown;
};
