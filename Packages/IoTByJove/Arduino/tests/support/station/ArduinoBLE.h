#pragma once
#include <vector>
#include <string>
#include <map>
#include <memory>
#include <cstring>
#include "Arduino.h"
struct BLEDevice { const char* address() { return "offline"; } };
struct BLECharacteristic;
using BLECharacteristicEventHandler = void(*)(BLEDevice, BLECharacteristic);
constexpr int BLEWritten = 1, BLEConnected = 2, BLEDisconnected = 3;
constexpr int BLERead = 1, BLENotify = 2, BLEWrite = 4, BLEWriteWithoutResponse = 8;
inline std::map<std::string, std::shared_ptr<std::vector<uint8_t>>> feedback;
inline std::vector<std::string> characteristics;
struct FakeBLEWrite
{
  uint32_t time;
  std::string property;
  std::vector<uint8_t> bytes;
};
inline std::vector<FakeBLEWrite> writes;
inline std::map<std::string, BLECharacteristicEventHandler> writeHandlers;
struct BLECharacteristic
{
  std::shared_ptr<std::vector<uint8_t>> bytes = std::make_shared<std::vector<uint8_t>>();
  std::string name;
  BLECharacteristic(const char* n, int, size_t) : name(n)
  {
    feedback[name] = bytes;
    characteristics.push_back(name.substr(0, 8));
  }
  void setEventHandler(int event, BLECharacteristicEventHandler callback)
  {
    if (event == BLEWritten) writeHandlers[name] = callback;
  }
  template<class T> int writeValue(const T* p, size_t n)
  {
    auto b = reinterpret_cast<const uint8_t*>(p);
    bytes->assign(b, b + n);
    writes.push_back({millis(), name.substr(0, 8), *bytes});
    return n;
  }
  int writeValue(uint8_t v) { return writeValue(&v, 1); }
  int valueLength() { return static_cast<int>(bytes->size()); }
  template<class T> int readValue(T* p, size_t n)
  {
    n = std::min(n, bytes->size());
    std::memcpy(p, bytes->data(), n);
    return n;
  }
  // Construct a callback handle without registering a new characteristic.
  static void receive(const std::string& uuid, const std::vector<uint8_t>& payload)
  {
    BLECharacteristic c;
    c.name = uuid;
    c.bytes = feedback.at(uuid);
    *c.bytes = payload;
    writeHandlers.at(uuid)(BLEDevice{}, c);
  }
private:
  BLECharacteristic() = default;
};
struct BLEService
{
  BLEService(const char*) {}
  void addCharacteristic(BLECharacteristic&) {}
};
inline bool fakeBLEAvailable = false;
struct BLEFake
{
  bool begin() { return fakeBLEAvailable; }
  void setLocalName(const char*) {}
  void setEventHandler(int, void(*)(BLEDevice)) {}
  void setAdvertisedService(BLEService&) {}
  void addService(BLEService&) {}
  int advertise() { return fakeBLEAvailable ? 1 : 0; }
  void poll() {}
};
inline BLEFake BLE;
