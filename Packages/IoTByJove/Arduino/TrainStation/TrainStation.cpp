#include <Arduino.h>
#include <SPI.h>
#include <EEPROM.h>
#include "src/ble/BLEServiceRunner.h"
#include "src/display/MatrixR4Display.h"
#include "TrainPresenceController.h"
#include "LightCalibrationEEPROM.h"
#include "StationRegistry.h"
#include "RegistryEEPROM.h"
#include "config.h"

Scheduler runner;
BLEServiceRunner ble(runner, config::serviceName);
MatrixR4Display<config::MatrixR4DTraits> matrix(runner, ble);
StationRegistry registry;
RegistryEEPROM<decltype(EEPROM), config::registryEEPROMFirstAddress, config::registryEEPROMSlotStride> storage(EEPROM);
RegistryTransfer transfer;
static_assert(config::rfidTimeoutEEPROMAddress+sizeof(TrainPresenceTimeout::StoredValue) <= config::registryEEPROMFirstAddress,
              "RFID timeout storage overlaps the registry");
#if defined(FLASH_BLOCK_SIZE)
static_assert(config::registryEEPROMFirstAddress % FLASH_BLOCK_SIZE == 0 &&
              config::registryEEPROMSlotStride % FLASH_BLOCK_SIZE == 0,
              "Registry copies must occupy separate flash erase blocks");
#endif
StationTag lastTag;
uint32_t bootReportStart=0;
bool bootReportSent=false;
uint32_t registryPacketsReceived=0;

void showTag() {
  const auto display=registry.displayFor(lastTag, config::unknownLogo);
  // The firmware owns the image. BLE feedback reports the local result.
  matrix.update(display.logo);
  Serial.print("RFID display: ");
  switch (display.kind) {
    case StationRegistry::DisplayKind::idle: Serial.print("idle"); break;
    case StationRegistry::DisplayKind::registered: Serial.print("registered"); break;
    case StationRegistry::DisplayKind::unknown: Serial.print("unknown (?)"); break;
  }
  Serial.print(" (registry tags=");
  Serial.print(registry.count);
  Serial.print("), frame:");
  for (auto word:display.logo) {
    Serial.print(' ');
    Serial.print(word, HEX);
  }
  Serial.println();
}

void bridgeRFID(const RFID& detected) {
  lastTag.length=detected._length;
  lastTag.uid=detected._uuid;
  showTag();
}
// Reader settings are device-owned, independent of the app-published EEPROM table.
uint32_t loadRFIDTimeout() {
  TrainPresenceTimeout::StoredValue stored{};
  EEPROM.get(config::rfidTimeoutEEPROMAddress, stored);
  uint32_t seconds = config::TrainPresenceTraits::timeoutSeconds;
  TrainPresenceTimeout::restore(stored, seconds);
  return seconds;
}

bool saveRFIDTimeout(uint32_t seconds) {
  if (!TrainPresenceTimeout::valid(seconds)) return false;
  auto stored=TrainPresenceTimeout::stored(seconds);
  EEPROM.put(config::rfidTimeoutEEPROMAddress, stored);
  TrainPresenceTimeout::StoredValue verified{};
  EEPROM.get(config::rfidTimeoutEEPROMAddress, verified);
  return verified==stored;
}

using PresenceController = TrainPresenceController<config::TrainPresenceTraits>;
using LightStorage = LightCalibrationEEPROM<PresenceController::Light,
  config::lightCalibrationEEPROMAddress, config::lightCalibrationHardwareVersion>;
static_assert(config::lightCalibrationEEPROMAddress >= config::registryEEPROMFirstAddress +
  2 * config::registryEEPROMSlotStride, "Light calibration overlaps registry");
#if defined(FLASH_BLOCK_SIZE)
static_assert(config::lightCalibrationEEPROMAddress % FLASH_BLOCK_SIZE == 0,
  "Light calibration requires an independent flash erase block");
#endif
bool saveLightCalibration(const PresenceController::Light::Calibration& values)
{
  return LightStorage::save(EEPROM, values);
}
PresenceController presence(runner, ble, bridgeRFID, saveRFIDTimeout);

std::array<uint8_t,5> registryStatus{};
IDBTCharacteristic statusChar(ble,"01000102",registryStatus);

void reportRegistry(RegistryTransfer::Status status) {
  StationRegistry::write32(registryStatus.data(),transfer.token);
  registryStatus[4]=status;
  statusChar.ble.writeValue(registryStatus.data(),registryStatus.size());
}
// Inspect the last verified EEPROM state and live table without accessing
// persistent memory or interfering with RFID polling.
void printRegistrySummary() {
  presence.printSensors();
  Serial.print("Registry EEPROM: ");
  if (!storage.isReady()) {
    Serial.println("unavailable");
  } else if (!storage.hasSavedRegistry()) {
    Serial.println("no valid saved table");
  } else {
    Serial.print("loaded/saved generation=");
    Serial.println(storage.savedGeneration());
  }
  if (const char* reason=storage.failureReason()) {
    Serial.print("Registry EEPROM last error: ");
    Serial.println(reason);
  }
  Serial.print("Registry live tags=");
  Serial.println(registry.count);
  for (size_t i=0; i<registry.count; ++i) {
    Serial.print("  ");
    const auto& tag=registry.tags[i];
    for (size_t j=0; j<tag.length; ++j) {
      if (j) Serial.print('.');
      if (tag.uid[j]<0x10) Serial.print('0');
      Serial.print(tag.uid[j], HEX);
    }
    Serial.println();
  }
  Serial.print("Registry BLE packets received since boot=");
  Serial.println(registryPacketsReceived);
  Serial.print("Registry last commit status (0 idle, 1 saved, 2 invalid, 3 storage error)=");
  Serial.println(registryStatus[4]);
}

void registrationWrite(BLEDevice, BLECharacteristic characteristic) {
  ++registryPacketsReceived;
  uint8_t packet[20]{};
  int n=characteristic.valueLength();
  if (n<=0 || n>int(sizeof(packet)) || characteristic.readValue(packet,n)!=n) {
    Serial.print("Registry BLE: invalid packet length/read, bytes=");
    Serial.println(n);
    transfer.rejectPacket();
    return;
  }
  Serial.print("Registry BLE: opcode=");
  Serial.print(packet[0]);
  Serial.print(" bytes=");
  Serial.print(n);
  if (packet[0]==0 && n==6) {
    Serial.print(" begin token=");
    Serial.print(StationRegistry::read32(packet+1));
    Serial.print(" tags=");
    Serial.print(packet[5]);
  }
  Serial.println();
  const bool commit=transfer.receive(packet,n);
  if (commit && !transfer.pending) {
    Serial.println("Registry: rejected incomplete or invalid table");
    reportRegistry(RegistryTransfer::invalid);
  } else if (commit) {
    Serial.println("Registry BLE: commit accepted; saving to EEPROM");
  } else if (packet[0]==3) {
    Serial.println("Registry BLE: commit rejected (invalid length, token, or busy)");
  }
}
IDBTCharacteristic registrationChar(ble,"01000101",20,nullptr,registrationWrite,BLEWrite);

void setup() {
  Serial.begin(115200);
  Serial.println("Train Station starting; type r for RFID registry diagnostics");
  bootReportStart=millis();
  // The RC522 is the only SPI peripheral; registry storage is onboard.
  pinMode(config::RFIDBroadcasterTraits::SsPin,OUTPUT);
  digitalWrite(config::RFIDBroadcasterTraits::SsPin,HIGH);
  SPI.begin();
  if (!storage.begin(registry)) {
    Serial.print("Registry EEPROM unavailable: ");
    Serial.println(storage.failureReason());
  } else if (storage.hasSavedRegistry()) {
    Serial.print("Registry EEPROM: loaded tags=");
    Serial.println(registry.count);
  } else {
    Serial.println("Registry EEPROM: no valid saved table; publish once from app");
  }
  matrix.begin();
  const auto seconds=loadRFIDTimeout();
  Serial.print("RFID timeout (seconds): ");
  Serial.println(seconds);
  presence.begin(seconds, saveLightCalibration);
  if constexpr (PresenceController::Light::installed)
  {
    PresenceController::Light::Calibration values{};
    if (LightStorage::load(EEPROM, values) && presence.restoreLightCalibration(values))
    {
      Serial.println("Light: restored calibration");
    }
    else
    {
      Serial.println("Light: no valid calibration; clear the track and press the calibration button");
    }
  }
  presence.printSensors();
  showTag();
  ble.begin();
}
void loop() {
  runner.execute();
  // USB CDC often reconnects after setup has already printed. Report again
  // after startup without delaying autonomous operation. An explicit read-only
  // command works even when the monitor connects later.
  if (!bootReportSent && millis()-bootReportStart>=3000u) {
    bootReportSent=true;
    printRegistrySummary();
  }
  for (int i=0; i<8 && Serial.available()>0; ++i) {
    const int command=Serial.read();
    if (command=='r' || command=='R' || command=='?') printRegistrySummary();
  }
  // EEPROM I/O runs outside ArduinoBLE's characteristic callback.
  if (transfer.pending) {
    // Re-evaluate the latest scan (or idle frame) when the saved image changes.
    // An identical/unrelated registration update does not interrupt live drawing.
    const auto previous=registry.displayFor(lastTag, config::unknownLogo);
    const auto next=transfer.staged.displayFor(lastTag, config::unknownLogo);
    if (storage.save(transfer.staged,registry)) {
      registry=transfer.staged;
      Serial.print("Registry EEPROM: saved tags=");
      Serial.println(registry.count);
      if (previous.logo != next.logo || previous.kind != next.kind) showTag();
      reportRegistry(RegistryTransfer::saved);
    } else {
      Serial.print("Registry EEPROM: save failed: ");
      Serial.println(storage.failureReason());
      Serial.println("Registry EEPROM: continuing with previous table");
      reportRegistry(RegistryTransfer::storageError);
    }
    transfer.finish();
  }
}
