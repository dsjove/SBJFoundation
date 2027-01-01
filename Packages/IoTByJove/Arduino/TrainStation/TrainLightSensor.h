#pragma once

#include <array>
#include "PresenceEvidence.h"
#include "src/PinIO/PinIO.h"

struct LightBeamTraitsDft
{
  using Pin = PinIO<PINIO_DISABLED_PIN, GpioMode::AnalogIn>;
};

struct TrainLightSensorTraitsDft
{
  using BeamA = LightBeamTraitsDft;
  using BeamB = LightBeamTraitsDft;
  using CalibratePin = PinIO<PINIO_DISABLED_PIN, GpioMode::DigitalInPullup>;
  static constexpr uint32_t buttonDebounceMs = 50;
  static constexpr uint32_t calibrationMs = 1000;
  static constexpr uint32_t occupiedMs = 150;
  static constexpr uint32_t clearMs = 750;
};

// One independently calibrated optical beam. Calibration assumes an empty
// track and an unobstructed focused light; it rejects unstable samples.
template<typename Traits>
class LightBeam
{
public:
  static constexpr bool installed = Traits::Pin::enabled;

  void begin()
  {
    if constexpr (installed)
    {
      static_assert(Traits::blockDelta > Traits::clearDelta && Traits::clearDelta > 0,
        "Supply measured optical hysteresis");
      static_assert(Traits::adcMax > Traits::blockDelta, "Supply ADC range");
      Traits::Pin::begin();
    }
  }

  PresenceEvidence evidence() const { return _stable.value(); }
  uint16_t baseline() const { return _baseline; }

  bool validBaseline(uint16_t value) const
  {
    if constexpr (installed)
    {
      return value <= Traits::adcMax && (Traits::blockedWhenLower ?
        value >= Traits::blockDelta : Traits::adcMax - value >= Traits::blockDelta);
    }
    return value == 0;
  }

  void restore(uint16_t value)
  {
    _baseline = value;
    _calibrated = installed && validBaseline(value);
    _stable = {};
  }

  void startCalibration()
  {
    _count = _sum = 0;
    _calibrationFailed = false;
    _minimum = 0xffff;
    _maximum = 0;
    _stable = {};
  }

  void sampleCalibration()
  {
    if constexpr (installed)
    {
      if (!Traits::Pin::isReady())
      {
        _calibrationFailed = true;
        return;
      }
      if (_count < 65535u)
      {
        const auto sample = Traits::Pin::read();
        if (sample <= Traits::adcMax)
        {
          _sum += sample;
          ++_count;
          if (sample < _minimum) _minimum = sample;
          if (sample > _maximum) _maximum = sample;
        }
        else
        {
          _calibrationFailed = true;
        }
      }
    }
  }

  bool calibrationResult(uint16_t& baseline) const
  {
    baseline = 0;
    if constexpr (installed)
    {
      if (_calibrationFailed || _count < 10 || _maximum - _minimum > Traits::maxCalibrationNoise)
      {
        return false;
      }
      baseline = uint16_t(_sum / _count);
      return validBaseline(baseline);
    }
    return true;
  }

  void poll(uint32_t now, uint32_t occupiedMs, uint32_t clearMs)
  {
    if constexpr (installed)
    {
      auto measured = PresenceEvidence::Unknown;
      if (_calibrated && Traits::Pin::isReady())
      {
        const auto sample = Traits::Pin::read();
        if (sample <= Traits::adcMax)
        {
          const int32_t delta = Traits::blockedWhenLower ?
            int32_t(_baseline) - sample : int32_t(sample) - _baseline;
          if (delta >= int32_t(Traits::blockDelta))
          {
            measured = PresenceEvidence::Occupied;
          }
          else if (delta <= int32_t(Traits::clearDelta))
          {
            measured = PresenceEvidence::Clear;
          }
          else
          {
            // Deadband must not promote an uncommitted noisy transition.
            measured = _stable.value();
          }
        }
      }
      _stable.update(measured, now,
        measured == PresenceEvidence::Occupied ? occupiedMs : clearMs);
    }
  }

private:
  StableSensorValue<PresenceEvidence, PresenceEvidence::Unknown> _stable;
  uint16_t _baseline = 0;
  bool _calibrated = false;
  bool _calibrationFailed = false;
  uint32_t _sum = 0;
  uint32_t _count = 0;
  uint16_t _minimum = 0xffff;
  uint16_t _maximum = 0;
};

template<typename Traits = TrainLightSensorTraitsDft>
class TrainLightSensor
{
public:
  using Calibration = std::array<uint16_t, 2>;
  using SaveCalibration = bool (*)(const Calibration&);
  static constexpr bool installed = Traits::BeamA::Pin::enabled || Traits::BeamB::Pin::enabled;
  static constexpr uint16_t beamMask = (Traits::BeamA::Pin::enabled ? 1 : 0) |
                                      (Traits::BeamB::Pin::enabled ? 2 : 0);

  void begin(SaveCalibration save = nullptr)
  {
    if constexpr (installed)
    {
      static_assert(Traits::CalibratePin::enabled, "Configure a physical calibration button");
      _save = save;
      _a.begin();
      _b.begin();
      Traits::CalibratePin::begin();
    }
  }

  bool restore(const Calibration& values)
  {
    if (!installed || !_a.validBaseline(values[0]) || !_b.validBaseline(values[1]))
    {
      return false;
    }
    _a.restore(values[0]);
    _b.restore(values[1]);
    return true;
  }

  PresenceEvidence evidence() const
  {
    using Evidence = PresenceEvidence;
    if (!installed || _calibrating) return Evidence::Unknown;
    if (_a.evidence() == Evidence::Occupied || _b.evidence() == Evidence::Occupied)
    {
      return Evidence::Occupied;
    }
    // All installed beams must say clear. Missing evidence is not clear.
    if ((!Traits::BeamA::Pin::enabled || _a.evidence() == Evidence::Clear) &&
        (!Traits::BeamB::Pin::enabled || _b.evidence() == Evidence::Clear))
    {
      return Evidence::Clear;
    }
    return Evidence::Unknown;
  }

  void poll(uint32_t now)
  {
    if constexpr (installed)
    {
      pollButton(now);
      if (_calibrating)
      {
        _a.sampleCalibration();
        _b.sampleCalibration();
        if (now - _calibrationStart >= Traits::calibrationMs)
        {
          Calibration values{};
          if (_a.calibrationResult(values[0]) && _b.calibrationResult(values[1]) &&
              (!_save || _save(values)))
          {
            restore(values);
            Serial.print("Light: calibration saved; baseline A=");
            Serial.print(values[0]);
            Serial.print(" B=");
            Serial.println(values[1]);
          }
          else
          {
            Serial.println("Light: calibration rejected; retaining previous calibration");
          }
          _calibrating = false;
        }
      }
      else
      {
        _a.poll(now, Traits::occupiedMs, Traits::clearMs);
        _b.poll(now, Traits::occupiedMs, Traits::clearMs);
      }
    }
  }

private:
  enum class Button : uint8_t { Unknown, Released, Pressed };
  StableSensorValue<Button, Button::Unknown> _button;
  LightBeam<typename Traits::BeamA> _a;
  LightBeam<typename Traits::BeamB> _b;
  SaveCalibration _save = nullptr;
  uint32_t _calibrationStart = 0;
  bool _calibrating = false;
  bool _armed = false;

  void pollButton(uint32_t now)
  {
    const auto previous = _button.value();
    const auto measured = !Traits::CalibratePin::isReady() ? Button::Unknown :
      Traits::CalibratePin::read() == GpioLevel::Low ? Button::Pressed : Button::Released;
    _button.update(measured, now, Traits::buttonDebounceMs);
    if (_button.value() == Button::Unknown)
    {
      _armed = false;
    }
    else if (_button.value() == Button::Released)
    {
      _armed = true;
    }
    else if (_armed && previous != Button::Pressed)
    {
      _armed = false;
      if (!_calibrating)
      {
        _calibrating = true;
        _calibrationStart = now;
        _a.startCalibration();
        _b.startCalibration();
        Serial.println("Light: calibrating unobstructed beams");
      }
    }
  }
};
