#pragma once

#include "TrainPresence.h"
#include "TrainDockSensor.h"
#include "TrainLightSensor.h"
#include "src/PinIO/TaskThunk.h"
#include "src/rfid/RFIDBroadcaster.h"

struct TrainPresenceTraitsDft
{
  using RFIDReader = RFIDBroadcasterTraitsDft;
  using Dock = TrainDockSensorTraitsDft;
  using Light = TrainLightSensorTraitsDft;
  static constexpr uint32_t departureGraceMs = 3000;
  static constexpr uint32_t timeoutSeconds = TrainPresenceTimeout::defaultSeconds;
  static constexpr const char* timeoutProperty = "01010000";
};

// One scheduler task owns the station's three sources of evidence. The
// existing RFID adapter and BLE endpoints remain the hardware boundary.
template<typename Traits = TrainPresenceTraitsDft>
class TrainPresenceController : ScheduledRunner
{
public:
  using Reader = typename Traits::RFIDReader;
  using Dock = TrainDockSensor<typename Traits::Dock>;
  using Light = TrainLightSensor<typename Traits::Light>;
  using Docked = typename Dock::Docked;
  using State = TrainPresence::State;
  using Callback = typename RFIDBroadcaster<Reader>::Callback;
  using SaveTimeout = bool (*)(uint32_t);

  TrainPresenceController(Scheduler& scheduler, BLEServiceRunner& ble,
    Callback callback, SaveTimeout saveTimeout)
  : _dockChar(ble, Traits::Dock::bleProperty, &_reportedDock)
  , _rfid(ble, callback)
  , _presence(Traits::departureGraceMs)
  , _saveTimeout(saveTimeout)
  , _timeoutBytes(TrainPresenceTimeout::encode(Traits::timeoutSeconds))
  , _timeoutChar(ble, writeIndex(Traits::timeoutProperty, Reader::Number),
      _timeoutBytes.size(), _timeoutBytes.data(), timeoutWritten, BLEWrite)
  , _task(scheduler, Reader::loopFrequencyMs, this)
  {
    static_assert(Traits::timeoutSeconds <= TrainPresenceTimeout::maxSeconds, "Invalid timeout");
    _instance = this;
  }

  void begin(uint32_t seconds, typename Light::SaveCalibration saveCalibration = nullptr)
  {
    // In RFID-only mode this is the original startup sequence, including
    // the initially enabled 20 ms task and publication order.
    _rfid.begin();
    if (!_presence.setSeconds(seconds))
    {
      _presence.setSeconds(Traits::timeoutSeconds);
    }
    publishTimeout();
    _rfid.publishInitial();
    if constexpr (Dock::installed)
    {
      _dock.begin();
    }
    if constexpr (Light::installed)
    {
      _light.begin(saveCalibration);
    }
  }

  bool restoreLightCalibration(const typename Light::Calibration& values)
  {
    return _light.restore(values);
  }

  State state() const { return _presence.state(); }

  void printSensors() const
  {
    Serial.println(Dock::installed ? "Docking: configured" : "Docking: disabled");
    Serial.println(Light::installed ? "Light: configured" : "Light: disabled");
    Serial.print("Presence (0 no detection, 1 detected, 2 suspected): ");
    Serial.println(uint8_t(state()));
  }

private:
  // The exact deployed GATT insertion order is important: docking,
  // RFID feedback, timeout. No additional characteristic is registered.
  Dock _dock;
  Docked _reportedDock = Docked::Unknown;
  IDBTCharacteristic _dockChar;
  RFIDBroadcaster<Reader> _rfid;
  Light _light;
  TrainPresence _presence;
  SaveTimeout _saveTimeout;
  TrainPresenceTimeout::WireValue _timeoutBytes;
  IDBTCharacteristic _timeoutChar;
  TaskThunk _task;
  uint32_t _pendingSeconds = 0;
  bool _pending = false;
  bool _hasTag = false;
  PresenceEvidence _reportedLight = PresenceEvidence::Unknown;
  State _reportedPresence = State::NoDetection;

  inline static TrainPresenceController* _instance = nullptr;

  static void timeoutWritten(BLEDevice, BLECharacteristic characteristic)
  {
    if (!_instance) return;
    auto& self = *_instance;
    TrainPresenceTimeout::WireValue bytes{};
    uint32_t seconds;
    if (characteristic.valueLength() == int(bytes.size()) &&
        characteristic.readValue(bytes.data(), bytes.size()) == int(bytes.size()) &&
        TrainPresenceTimeout::decode(bytes.data(), bytes.size(), seconds))
    {
      self._pendingSeconds = seconds;
      self._pending = true;
    }
    // Report applied settings, never optimistic callback-side writes.
    self.publishTimeout();
  }

  void publishTimeout()
  {
    _timeoutBytes = TrainPresenceTimeout::encode(_presence.seconds());
    _timeoutChar.ble.writeValue(_timeoutBytes.data(), _timeoutBytes.size());
  }

  void applyPendingTimeout()
  {
    if (!_pending) return;
    _pending = false;
    if (_pendingSeconds != _presence.seconds())
    {
      if (!_saveTimeout || _saveTimeout(_pendingSeconds))
      {
        _presence.setSeconds(_pendingSeconds);
        Serial.print("RFID timeout (seconds): ");
        Serial.println(_presence.seconds());
      }
      else
      {
        Serial.println("RFID timeout setting could not be saved");
      }
    }
    publishTimeout();
  }

  void publishRFID(const RFID& observation)
  {
    _hasTag = observation.hasContent();
    _rfid.publish(observation);
  }

  void reportSensors()
  {
    if constexpr (Dock::installed)
    {
      if (_reportedDock != _dock.state())
      {
        _reportedDock = _dock.state();
        _dockChar.ble.writeValue(uint8_t(_reportedDock));
        Serial.print("Docking: ");
        Serial.println(uint8_t(_reportedDock));
      }
    }
    if constexpr (Light::installed)
    {
      const auto light = _light.evidence();
      if (_reportedLight != light)
      {
        _reportedLight = light;
        Serial.print("Light (0 unknown, 1 clear, 2 occupied): ");
        Serial.println(uint8_t(light));
      }
    }
    // RFID-only reports retain their original serial format and traffic.
    if constexpr (Dock::installed || Light::installed)
    {
      if (_reportedPresence != state())
      {
        _reportedPresence = state();
        Serial.print("Presence: ");
        Serial.println(uint8_t(_reportedPresence));
      }
    }
  }

  virtual void loop(Task&) override
  {
    applyPendingTimeout();
    auto dock = PresenceEvidence::Unknown;
    auto light = PresenceEvidence::Unknown;
    // Compile out all polling, pin IO and calibration activity when absent.
    if constexpr (Dock::installed)
    {
      _dock.poll(millis());
      dock = _dock.evidence();
    }
    if constexpr (Light::installed)
    {
      _light.poll(millis());
      light = _light.evidence();
    }

    // Do not insert any BLE writes or serial logging between this poll
    // and a valid arrival publication. Use the exact reader timestamp.
    const RFID* scanned = _rfid.poll();
    if (scanned && scanned->hasContent())
    {
      _presence.update(scanned->_timestamp, dock, light, true);
      publishRFID(*scanned);
    }
    else
    {
      const uint32_t now = millis();
      if (_presence.update(now, dock, light, false) && _hasTag)
      {
        RFID expired(Reader::Number);
        expired._timestamp = now;
        publishRFID(expired);
      }
    }
    reportSensors();
  }
};
