// Compile the actual station against deterministic peripheral substitutes.
// Only this native integration test uses the Arduino API stubs.
#define ARDUINO 10800
#include "../../TrainStation/TrainStation.cpp"
#include <unity.h>

static void advanceBy(uint32_t milliseconds) {
  const uint32_t target = millis() + milliseconds;
  while (millis() < target) {
    fakeNow = std::min(target, millis() + 10);
    loop();
  }
}

static const std::vector<uint8_t>& value(const char* address) {
  return *feedback.at(std::string(address) + "-5472-6169-6E20-53746174696F");
}

static void checkRFID(bool tagged) {
  const auto& bytes = value("01000002");
  TEST_ASSERT_TRUE(bytes.size() == (tagged ? 13u : 9u));
  TEST_ASSERT_TRUE(bytes[8] == (tagged ? 4 : 0));
}

static void checkMatrix(const MatrixR4Value::Value& target) {
  const auto& bytes = value("07020000");
  TEST_ASSERT_TRUE(bytes.size() == 12);
  TEST_ASSERT_TRUE(std::memcmp(bytes.data(), target.data(), 12) == 0);
}

static void missingDockHardwareNeverHoldsRFID()
{
  StationRegistry table;
  table.count = 2;
  table.tags[0] = {4, {0xc0, 0x05, 0x1f, 0x3b}, {0xE07F0FD9, 0xBCF3CF3C, 0x63C63C63}};
  table.tags[1] = {4, {0xf0, 0xbe, 0x1f, 0x3b}, {0x20440280, 0x1801A658, 0x6149230C}};
  StationRegistry::Bytes bytes{};
  TEST_ASSERT_TRUE(table.encode(bytes, 1) > 0);
  EEPROM.put(config::registryEEPROMFirstAddress, bytes);

  // A floating or invalid input used to look like Charging. The shipped
  // configuration must not read it or assert presence, even with high ADC.
  fakeDock = 1023;
  setup();
  // The IRQ reservation is a plain input, never a 5 V pull-up or an output.
  TEST_ASSERT_TRUE(config::RFIDBroadcasterTraits::IrqPin::pin == 2);
  TEST_ASSERT_TRUE(fakePinModes[StationPins::rfidIrq] == INPUT);
  TEST_ASSERT_TRUE(fakePinModes[StationPins::lightCalibration] == -1);
  TEST_ASSERT_TRUE(fakePinModes[StationPins::docking] == -1);
  TEST_ASSERT_TRUE(fakePinModes[StationPins::lightA] == -1);
  TEST_ASSERT_TRUE(fakePinModes[StationPins::lightB] == -1);
  TEST_ASSERT_TRUE(!PresenceController::Dock::installed && !PresenceController::Light::installed);
  // Match the deployed GATT characteristic inventory and creation order.
  const std::vector<std::string> expected{
    "07020000", "07020101", "01020002", "01000002", "01010000", "01000102", "01000101"
  };
  TEST_ASSERT_TRUE(characteristics == expected);
  TEST_ASSERT_TRUE(!PresenceController::Dock::isPhysicalPresence(PresenceController::Dock::Docked::Charging));
  TEST_ASSERT_TRUE(value("01020002") == std::vector<uint8_t>{0xff});
  TEST_ASSERT_TRUE(fakeAnalogReads == 0 && fakeDigitalReads == 0);
  checkRFID(false);
  TEST_ASSERT_TRUE(presence.state() == TrainPresence::State::NoDetection);
  checkMatrix(table.idleLogo);

  haveCard = true;
  advanceBy(50);
  checkRFID(true);
  TEST_ASSERT_TRUE(presence.state() == TrainPresence::State::Detected);
  checkMatrix(table.tags[0].logo);
  fakeDock = 10;
  advanceBy(30000);
  checkRFID(true);
  fakeDock = 1023;
  advanceBy(31000);
  checkRFID(false);
  TEST_ASSERT_TRUE(presence.state() == TrainPresence::State::NoDetection);
  checkMatrix(table.idleLogo);
  TEST_ASSERT_TRUE(value("01020002") == std::vector<uint8_t>{0xff});
  TEST_ASSERT_TRUE(fakeAnalogReads == 0 && fakeDigitalReads == 0);
}

static void rfidPathRegression()
{
  using S = TrainPresence::State;
  const std::string timeoutUUID = "01010000-5472-6169-6E20-53746174696F";

  // Both known UIDs must still follow the existing local matrix callback.
  fakeUID = {0xf0, 0xbe, 0x1f, 0x3b};
  haveCard = true;
  const auto start = writes.size();
  advanceBy(50);
  checkRFID(true);
  checkMatrix(registry.tags[1].logo);
  TEST_ASSERT_TRUE(presence.state() == S::Detected);
  TEST_ASSERT_TRUE(std::equal(fakeUID.begin(), fakeUID.begin() + 4, value("01000002").begin()+9));
  unsigned matrixCount = 0;
  unsigned tagCount = 0;
  for (size_t i = start; i < writes.size(); ++i)
  {
    if (writes[i].property == "07020000") ++matrixCount;
    if (writes[i].property == "01000002")
    {
      TEST_ASSERT_TRUE(matrixCount != 0);
      ++tagCount;
    }
  }
  TEST_ASSERT_TRUE(tagCount == 1);

  // An arrival inside the 800 ms cooldown cannot be mistaken for a
  // new tag; after cooldown the exact unknown UID must be published.
  fakeUID = {0x01, 0x02, 0x03, 0x04};
  haveCard = true;
  const auto attempts = readerReadAttempts;
  advanceBy(100);
  TEST_ASSERT_TRUE(readerReadAttempts == attempts);
  checkMatrix(registry.tags[1].logo);
  advanceBy(850);
  checkRFID(true);
  checkMatrix(config::unknownLogo);
  TEST_ASSERT_TRUE(std::equal(fakeUID.begin(), fakeUID.begin() + 4, value("01000002").begin()+9));

  // Apply a short timeout over the real BLE callback. Acknowledged setting
  // is the applied value, and only a changed valid value writes EEPROM.
  BLECharacteristic::receive(timeoutUUID, {2, 0, 0, 0});
  TEST_ASSERT_TRUE((value("01010000") == std::vector<uint8_t>{60, 0, 0, 0}));
  advanceBy(50);
  TEST_ASSERT_TRUE((value("01010000") == std::vector<uint8_t>{2, 0, 0, 0}));
  TrainPresenceTimeout::StoredValue stored{};
  EEPROM.get(config::rfidTimeoutEEPROMAddress, stored);
  uint32_t seconds = 0;
  TEST_ASSERT_TRUE(TrainPresenceTimeout::restore(stored, seconds) && seconds == 2);
  BLECharacteristic::receive(timeoutUUID, {1, 2});
  advanceBy(50);
  TEST_ASSERT_TRUE((value("01010000") == std::vector<uint8_t>{2, 0, 0, 0}));
  advanceBy(2100);
  checkRFID(false);
  checkMatrix(registry.idleLogo);
  TEST_ASSERT_TRUE(presence.state() == S::NoDetection);

  // Reader reset after repeated actual failures is still in the RC522
  // detector, independent of the new station-owned expiry logic.
  const auto resets = readerResets.size();
  fakeReadSuccess = false;
  for (int i = 0; i < 5; ++i)
  {
    haveCard = true;
    advanceBy(50);
  }
  TEST_ASSERT_TRUE(readerResets.size() > resets);
  checkRFID(false);

  // First valid scan after recovery still reaches the local matrix.
  fakeReadSuccess = true;
  fakeUID = {0xc0, 0x05, 0x1f, 0x3b};
  haveCard = true;
  advanceBy(50);
  checkRFID(true);
  checkMatrix(registry.tags[0].logo);
  advanceBy(2100);
  checkRFID(false);
  TEST_ASSERT_TRUE(fakeAnalogReads == 0 && fakeDigitalReads == 0);
}

// The opt-in path remains functional. These thresholds and pin are purely
// for the simulator, not suggested hardware wiring or calibration.
struct ConfiguredDockTraits : TrainDockSensorTraitsDft {
  using Pin = PinIO<42, GpioMode::AnalogIn>;
  static constexpr int passiveThreshold = 5;
  static constexpr int chargingThreshold = 20;
  static constexpr const char* bleProperty = "01020202";
};
using ConfiguredDock = TrainDockSensor<ConfiguredDockTraits>;
static void configuredDockReportsOnlyMeasuredStates()
{
  ConfiguredDock sensor;
  using D = ConfiguredDock::Docked;
  TEST_ASSERT_TRUE(ConfiguredDock::installed);
  TEST_ASSERT_TRUE(sensor.state() == D::Unknown);
  sensor.begin();
  fakeDock = 0;
  sensor.poll(0);
  TEST_ASSERT_TRUE(sensor.state() == D::Unknown);
  sensor.poll(250);
  TEST_ASSERT_TRUE(sensor.state() == D::None);
  fakeDock = 12;
  sensor.poll(300);
  sensor.poll(550);
  TEST_ASSERT_TRUE(sensor.state() == D::Passive);
  fakeDock = 25;
  sensor.poll(600);
  sensor.poll(850);
  TEST_ASSERT_TRUE(sensor.state() == D::Charging);
  fakeDock = 0;
  sensor.poll(900);
  sensor.poll(950);
  TEST_ASSERT_TRUE(sensor.state() == D::Charging);
  fakeDock = 25;
  sensor.poll(1000); // momentary loss did not un-dock
  sensor.poll(1250);
  TEST_ASSERT_TRUE(sensor.state() == D::Charging);
  fakeDock = 0;
  sensor.poll(1300);
  sensor.poll(1550);
  TEST_ASSERT_TRUE(sensor.state() == D::None);
  fakeDock = 12;
  sensor.poll(1600);
  fakeDock = 25;
  sensor.poll(1700);
  fakeDock = 12;
  sensor.poll(1800);
  fakeDock = 25;
  sensor.poll(1850);
  TEST_ASSERT_TRUE(sensor.evidence() == PresenceEvidence::Occupied);
}

struct BeamA : LightBeamTraitsDft
{
  using Pin = PinIO<43, GpioMode::AnalogIn>;
  static constexpr bool blockedWhenLower = true;
  static constexpr uint16_t adcMax = 1023;
  static constexpr uint16_t blockDelta = 150;
  static constexpr uint16_t clearDelta = 70;
  static constexpr uint16_t maxCalibrationNoise = 20;
};

struct BeamB : BeamA
{
  using Pin = PinIO<44, GpioMode::AnalogIn>;
};

struct Optics : TrainLightSensorTraitsDft
{
  using BeamA = ::BeamA;
  using BeamB = ::BeamB;
  using CalibratePin = PinIO<45, GpioMode::DigitalInPullup>;
};

using OpticalSensor = TrainLightSensor<Optics>;
using CalibrationStorage = LightCalibrationEEPROM<OpticalSensor, 3072>;
static EEPROMClass opticalMemory;
static int calibrationSaves = 0;
static bool saveOptical(const OpticalSensor::Calibration& values)
{
  ++calibrationSaves;
  return CalibrationStorage::save(opticalMemory, values);
}

static void opticalCalibrationAndNoise()
{
  using E = PresenceEvidence;
  OpticalSensor sensor;
  sensor.begin(saveOptical);
  fakeLightA = fakeLightB = 800;
  fakeButton = 0; // held at startup: not a deliberate calibration
  auto poll = [&](uint32_t start, uint32_t end)
  {
    for (auto now = start; now <= end; now += 20) sensor.poll(now);
  };
  poll(0, 1200);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Unknown && calibrationSaves == 0);
  fakeButton = 1;
  poll(1220, 1320);
  fakeButton = 0;
  poll(1340, 2400);
  TEST_ASSERT_TRUE(calibrationSaves == 1);
  poll(2420, 3220);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Clear);
  OpticalSensor::Calibration saved{};
  TEST_ASSERT_TRUE(CalibrationStorage::load(opticalMemory, saved));
  TEST_ASSERT_TRUE(saved[0] == 800 && saved[1] == 800);
  TEST_ASSERT_TRUE(std::all_of(opticalMemory.bytes.begin(), opticalMemory.bytes.begin()+3072,
    [](uint8_t value) { return value == 255; }));

  // Short blocking and clearing glitches must not become stable feedback.
  fakeLightA = 500;
  poll(3240, 3340);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Clear);
  fakeLightA = 800;
  poll(3360, 3400);
  fakeLightA = 500;
  poll(3420, 3580);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Occupied);
  fakeLightA = 800;
  fakeLightB = 500; // movement from beam A to B
  poll(3600, 4400);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Occupied);
  fakeLightB = 800;
  poll(4420, 5140);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Occupied);
  poll(5160, 5220);
  TEST_ASSERT_TRUE(sensor.evidence() == E::Clear);

  // Noisy calibration rejects; original baseline and EEPROM remain intact.
  fakeButton = 1;
  poll(5240, 5340);
  fakeButton = 0;
  poll(5360, 5460);
  for (uint32_t now = 5480; now <= 6500; now += 20)
  {
    fakeLightA = now % 40 ? 500 : 800;
    sensor.poll(now);
  }
  TEST_ASSERT_TRUE(calibrationSaves == 1);
  OpticalSensor rebooted;
  rebooted.begin();
  TEST_ASSERT_TRUE(rebooted.restore(saved));
  fakeLightA = fakeLightB = 800;
  rebooted.poll(6600);
  rebooted.poll(7400);
  TEST_ASSERT_TRUE(rebooted.evidence() == E::Clear);
  opticalMemory.bytes[3072+12] ^= 1;
  TEST_ASSERT_TRUE(!CalibrationStorage::load(opticalMemory, saved));
}

// Exercise the actual production controller with all three sensors enabled.
// Separate scheduler (the station owns exactly one scheduler on hardware).
struct EnabledPresence : TrainPresenceTraitsDft
{
  using Dock = ConfiguredDockTraits;
  using Light = Optics;
};
static unsigned observedTags = 0;
static unsigned clearedTags = 0;
static void observeTag(const RFID& tag)
{
  if (tag.hasContent()) ++observedTags;
  else ++clearedTags;
}

static void coordinatedSensorIntegration()
{
  Scheduler scheduler;
  BLEServiceRunner service(scheduler, "Train Station");
  TrainPresenceController<EnabledPresence> controller(scheduler, service, observeTag, nullptr);
  fakeDock = 0;
  fakeLightA = fakeLightB = 800;
  fakeButton = 1;
  controller.begin(60);
  TEST_ASSERT_TRUE(controller.restoreLightCalibration({800, 800}));
  service.begin();
  auto advance = [&](uint32_t duration)
  {
    const uint32_t until = millis() + duration;
    while (millis() < until)
    {
      fakeNow = std::min(until, millis() + 20);
      scheduler.execute();
    }
  };
  advance(1000);
  checkRFID(false);
  TEST_ASSERT_TRUE(controller.state() == TrainPresence::State::NoDetection);

  // Anonymous optical presence is reported without inventing a UID.
  fakeLightA = 500;
  advance(300);
  TEST_ASSERT_TRUE(controller.state() == TrainPresence::State::Suspected);
  checkRFID(false);
  fakeDock = 25;
  advance(300);
  TEST_ASSERT_TRUE(controller.state() == TrainPresence::State::Detected);
  checkRFID(false);

  // RFID can arrive well after the other sensors. Docking holds the
  // selected UID across timeouts and optical glitches.
  haveCard = true;
  advance(100);
  checkRFID(true);
  TEST_ASSERT_TRUE(observedTags == 1 && clearedTags == 0);
  fakeLightA = 800;
  advance(61000);
  checkRFID(true);
  fakeDock = 0;
  advance(2000);
  checkRFID(true);
  fakeLightB = 500;
  advance(5000);
  checkRFID(true); // second positive cancels departure
  fakeLightB = 800;
  advance(4000);
  checkRFID(false);
  TEST_ASSERT_TRUE(controller.state() == TrainPresence::State::NoDetection);
  TEST_ASSERT_TRUE(clearedTags == 1);
  advance(61000);
  TEST_ASSERT_TRUE(clearedTags == 1);

  // A late fresh docking detection cannot resurrect a departed tag.
  fakeDock = 12;
  advance(500);
  TEST_ASSERT_TRUE(controller.state() == TrainPresence::State::Detected);
  checkRFID(false);
  TEST_ASSERT_TRUE(observedTags == 1 && clearedTags == 1);
}

void setUp() {}
void tearDown() {}

int main() {
  UNITY_BEGIN();
  RUN_TEST(missingDockHardwareNeverHoldsRFID);
  RUN_TEST(rfidPathRegression);
  RUN_TEST(configuredDockReportsOnlyMeasuredStates);
  RUN_TEST(opticalCalibrationAndNoise);
  RUN_TEST(coordinatedSensorIntegration);
  return UNITY_END();
}
