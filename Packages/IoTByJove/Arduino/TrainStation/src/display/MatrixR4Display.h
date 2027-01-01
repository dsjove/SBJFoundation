#pragma once

#include "../PinIO/TaskThunk.h"
#include <Arduino_LED_Matrix.h>
#include "../ble/IDBTCharacteristic.h"
#include "MatrixR4Value.h"

struct MatrixR4DTraitsDft
{
  constexpr static const char* bleProperty = "07020000";
  constexpr static const char* liveProperty = "07020101";
  constexpr static bool flipY = false;
  constexpr static bool flipX = false;
  constexpr static bool invert = false;
  constexpr static int animateMS = 100;
};

template <typename Traits = MatrixR4DTraitsDft>
class MatrixR4Display : ScheduledRunner
{
public:
  using Value = MatrixR4Value;
  MatrixR4Display(Scheduler& scheduler, BLEServiceRunner& ble)
  : _current(Traits::invert)
  , _displayChar(ble, Traits::bleProperty, sizeof(Value::Value), _logical.data(), bleUpdate,
                 BLEWrite | BLEWriteWithoutResponse)
  , _liveChar(ble, Traits::liveProperty, sizeof(Value::Value), nullptr, bleLive, BLEWrite)
  , _animationTask(scheduler, Traits::animateMS, this, false)
  {
    matrixRefR4 = this;
  }

  void begin()
  {
    _matrix.begin();
    _showing = _current;
    _matrix.loadFrame(_showing.data());
  }

  // Logical (wire) frame is independent of the physical mounting orientation.
  void update(const Value::Value& value, bool animated = true)
  {
    _logical = value;
    const bool changed = _current.update(value, Traits::flipY, Traits::flipX, Traits::invert);
    if (!animated) {
      _animationTask.disable();
      _frameCount = _frameIndex = 0;
      _showing = _current;
      _matrix.loadFrame(_showing.data());
    } else if (changed || _frameCount == 0) {
      // Repeated scans must not keep restarting the same transition.
      startAnimation();
    }
    // The local display is dispatched first, regardless of BLE availability.
    // Always republish the full logical frame, including after a malformed write.
    _displayChar.ble.writeValue(_logical.data(), sizeof(_logical));
  }

private:
  Value::Value _logical = Value::allOff;
  Value _current;
  Value _showing;
  IDBTCharacteristic _displayChar;
  IDBTCharacteristic _liveChar;
  TaskThunk _animationTask;
  ArduinoLEDMatrix _matrix;
  MatrixR4Value::Frames _frames{};
  int _frameCount = 0;
  int _frameIndex = 0;

  inline static MatrixR4Display* matrixRefR4 = nullptr;
  static void receive(BLECharacteristic characteristic, bool animated)
  {
    if (!matrixRefR4) return;
    Value::Value value{};
    if (characteristic.valueLength() == sizeof(value) &&
        characteristic.readValue(value.data(), sizeof(value)) == sizeof(value)) {
      matrixRefR4->update(value, animated);
    } else if (animated) {
      auto& self = *matrixRefR4;
      self._displayChar.ble.writeValue(self._logical.data(), sizeof(self._logical));
    }
  }
  static void bleUpdate(BLEDevice, BLECharacteristic c) { receive(c, true); }
  static void bleLive(BLEDevice, BLECharacteristic c) { receive(c, false); }

  void startAnimation()
  {
    _animationTask.disable();
    _frameCount = _frameIndex = 0;
    if (Traits::animateMS > 0 && _showing.value() != _current.value())
      _showing.animateTo(_current, _frames, _frameCount);
    if (_frameCount == 0) {
      _showing = _current;
      _matrix.loadFrame(_showing.data());
    } else {
      _animationTask.enable();
    }
  }

  void loop(Task&) override
  {
    if (_frameIndex < _frameCount) {
      _showing = _frames[_frameIndex++];
      _matrix.loadFrame(_showing.data());
    }
    if (_frameIndex >= _frameCount) {
      _showing = _current;
      _frameCount = _frameIndex = 0;
      _animationTask.disable();
    }
  }
};
