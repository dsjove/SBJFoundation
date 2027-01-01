#pragma once

#include "../ble/IDBTCharacteristic.h"
#include "RFIDDetector.h"

struct RFIDBroadcasterTraitsDft : RFIDDetectorTraitsDft
{
  static constexpr const char* bleProperty = "01000002";
  static constexpr uint32_t loopFrequencyMs = 20;
};

// Hardware and publication adapter. The owning station schedules polling
// and decides when an observation is no longer current.
template<typename Traits = RFIDBroadcasterTraitsDft>
class RFIDBroadcaster
{
public:
  using Detector = RFIDDetector<Traits>;
  using Callback = void (*)(const RFID&);

  RFIDBroadcaster(BLEServiceRunner& ble, Callback callback = nullptr)
  : _rfid()
  , _callback(callback)
  , _idFeedbackChar(ble, writeIndex(Traits::bleProperty, Traits::Number), _rfid.lastID().encode())
  {
  }

  void begin() { _rfid.begin(); }

  // Preserve the existing startup order: the station publishes its applied
  // timeout, then the reader's initial empty observation, without a callback.
  void publishInitial() { publish(_rfid.lastID(), false); }

  const RFID* poll() { return _rfid.loop(); }

  void publish(const RFID& observation, bool notifyOwner = true)
  {
    const auto encoded = observation.encode();
    Serial.print("RFID: ");
    observation.print();
    Serial.println();
    if (notifyOwner && _callback) _callback(observation);
    _idFeedbackChar.ble.writeValue(encoded.data(), observation.encodedSize());
  }

private:
  Detector _rfid;
  Callback _callback;
  IDBTCharacteristic _idFeedbackChar;
};
