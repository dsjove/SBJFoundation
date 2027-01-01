#include "../../TrainStation/StationRegistry.h"
#include "../../TrainStation/RegistryEEPROM.h"
#include <cstring>
#include "../../TrainStation/src/ble/BLEUUID.h"
#include "../../TrainStation/TrainPresenceTimeout.h"
#include "../../TrainStation/TrainPresence.h"
#include <unity.h>

static void matrixTests() {
  MatrixR4Value value;
  MatrixR4Value::Value corner{0x80000000u,0,0};
  TEST_ASSERT_TRUE(value.update(corner,true,true));
  TEST_ASSERT_TRUE((value.value()==MatrixR4Value::Value{0,0,1}));
  TEST_ASSERT_TRUE(value.update(corner,true,false));
  TEST_ASSERT_TRUE((value.value()==MatrixR4Value::Value{0,0,0x00000800u}));
  TEST_ASSERT_TRUE(value.update(corner,false,true));
  TEST_ASSERT_TRUE((value.value()==MatrixR4Value::Value{0x00100000u,0,0}));
  TEST_ASSERT_TRUE(value.update(corner,false,false,true));
  TEST_ASSERT_TRUE((value.value()==MatrixR4Value::Value{0x7fffffffu,0xffffffffu,0xffffffffu}));
  const MatrixR4Value targets[]={MatrixR4Value{},MatrixR4Value(MatrixR4Value::allOn),MatrixR4Value(corner),MatrixR4Value(MatrixR4Value::circle)};
  for(auto& a:targets) for(auto& b:targets) {
    MatrixR4Value::Frames frames{};
    int count=0;
    a.animateTo(b,frames,count);
    TEST_ASSERT_TRUE(count>0 && count<=int(frames.size()));
    TEST_ASSERT_TRUE(frames[count-1].value()==b.value());
  }
}

static void registrationTests() {
  RegistryTransfer tx;
  const uint8_t begin[]={0,0x78,0x56,0x34,0x12,1};
  const uint8_t tag[]={1,0,4,0xc0,5,0x1f,0x3b};
  const uint8_t logo[]={2,0,0,0,0,0x80,0,0,0,0,1,0,0,0};
  const uint8_t commit[]={3,0x78,0x56,0x34,0x12};
  const uint8_t idle[]={4,0x10,0x90,0,0x06,0x41,0x20,0x04,0x82,0x60,0,0x09,0x08};
  const uint8_t customIdle[]={4,0,0,0,0x80,0,0,0,0,0,0,0,0};
  TEST_ASSERT_TRUE(!tx.receive(begin,sizeof(begin)));
  TEST_ASSERT_TRUE(!tx.receive(tag,sizeof(tag)));
  TEST_ASSERT_TRUE(!tx.receive(logo,sizeof(logo)));
  TEST_ASSERT_TRUE(!tx.receive(customIdle,sizeof(customIdle)));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)));
  TEST_ASSERT_TRUE(tx.pending && tx.token==0x12345678u);
  TEST_ASSERT_TRUE(tx.staged.count==1 && tx.staged.valid());
  TEST_ASSERT_TRUE((tx.staged.tags[0].logo==MatrixR4Value::Value{0x80000000u,0,1}));
  TEST_ASSERT_TRUE((tx.staged.idleLogo==MatrixR4Value::Value{0x80000000u,0,0}));
  auto registry=tx.staged;
  StationRegistry::Bytes disk{};
  const auto size=registry.encode(disk,7);
  StationRegistry restored; uint32_t version=0;
  TEST_ASSERT_TRUE(StationRegistry::decode(disk,size,restored,version));
  TEST_ASSERT_TRUE(restored==registry && version==7);
  TEST_ASSERT_TRUE(size==25+23 && disk[3]==2);
  // Version 1 snapshots omit the idle image. Read them without data loss.
  StationRegistry::Bytes legacy{};
  std::copy_n(disk.begin(),9,legacy.begin());
  legacy[3]=1;
  std::copy_n(disk.begin()+21,23,legacy.begin()+9);
  const size_t legacySize=13+23;
  StationRegistry::write32(legacy.data()+legacySize-4,StationRegistry::crc(legacy.data(),legacySize-4));
  StationRegistry migrated;
  TEST_ASSERT_TRUE(StationRegistry::decode(legacy,legacySize,migrated,version));
  TEST_ASSERT_TRUE(version==7 && migrated.count==1 && migrated.tags[0]==registry.tags[0]);
  TEST_ASSERT_TRUE(migrated.idleLogo==MatrixR4Value::circle && !(migrated==registry));
  TEST_ASSERT_TRUE(restored.find(registry.tags[0])!=nullptr);
  auto different=registry.tags[0]; different.length=7;
  TEST_ASSERT_TRUE(restored.find(different)==nullptr);
  disk[12]^=1;
  TEST_ASSERT_TRUE(!StationRegistry::decode(disk,size,restored,version));
  disk[12]^=1;
  TEST_ASSERT_TRUE(!StationRegistry::decode(disk,size-1,restored,version));

  // Interrupted transfer cannot commit; a fresh BEGIN clears staging.
  tx.finish();
  tx.receive(begin,sizeof(begin));
  tx.receive(tag,sizeof(tag));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && !tx.pending);
  tx.receive(begin,sizeof(begin));
  tx.receive(tag,sizeof(tag)-1);
  tx.receive(logo,sizeof(logo));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && !tx.pending);
  const uint8_t empty[]={0,0x78,0x56,0x34,0x12,0};
  tx.receive(empty,sizeof(empty));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && tx.pending && tx.staged.count==0);
  TEST_ASSERT_TRUE(tx.staged.idleLogo==MatrixR4Value::circle);
  tx.finish();
  // An empty roster can still set a custom idle image.
  tx.receive(empty,sizeof(empty));
  tx.receive(customIdle,sizeof(customIdle));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && tx.pending && tx.staged.count==0);
  TEST_ASSERT_TRUE(tx.staged.idleLogo==registry.idleLogo);
  tx.finish();
  // Duplicate, malformed, and early idle packets must not commit.
  tx.receive(empty,sizeof(empty));
  tx.receive(idle,sizeof(idle));
  tx.receive(idle,sizeof(idle));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && !tx.pending);
  tx.receive(empty,sizeof(empty));
  tx.receive(idle,sizeof(idle)-1);
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && !tx.pending);
  tx.receive(begin,sizeof(begin));
  tx.receive(idle,sizeof(idle));
  tx.receive(tag,sizeof(tag));
  tx.receive(logo,sizeof(logo));
  TEST_ASSERT_TRUE(tx.receive(commit,sizeof(commit)) && !tx.pending);
  auto duplicates=registry;
  duplicates.count=2;
  duplicates.tags[1]=duplicates.tags[0];
  TEST_ASSERT_TRUE(!duplicates.valid());
  auto bad=registry;
  bad.tags[0].length=11;
  TEST_ASSERT_TRUE(!bad.valid());
  bad=registry; bad.tags[0].uid[9]=1;
  TEST_ASSERT_TRUE(!bad.valid());
  bad.count=33;
  TEST_ASSERT_TRUE(!bad.valid());
}

// The station's autonomous selection path uses the exact original train
// identities and their logical (not physically flipped) frames.
static void stationDisplayTests() {
  using Kind=StationRegistry::DisplayKind;
  const MatrixR4Value::Value unknown={0x0f01f811,0x80180700,0x60000060};
  const StationTag first{4,{0xc0,0x05,0x1f,0x3b},{0xE07F0FD9,0xBCF3CF3C,0x63C63C63}};
  const StationTag second{4,{0xf0,0xbe,0x1f,0x3b},{0x20440280,0x1801A658,0x6149230C}};
  StationRegistry projected;
  projected.count=2;
  projected.tags[0]=first;
  projected.tags[1]=second;
  projected.idleLogo={0x10000000,0,0x100};
  StationRegistry::Bytes bytes{};
  auto size=projected.encode(bytes,1);
  StationRegistry local;
  uint32_t generation=0;
  TEST_ASSERT_TRUE(StationRegistry::decode(bytes,size,local,generation));
  TEST_ASSERT_TRUE(local.displayFor({},unknown).kind==Kind::idle);
  TEST_ASSERT_TRUE(local.displayFor({},unknown).logo==projected.idleLogo);
  // Simulate scans after the persisted table is restored, with no BLE/app.
  StationTag scan=first;
  scan.logo={};
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).kind==Kind::registered);
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).logo==first.logo);
  TrainPresenceTimeout timer;
  TEST_ASSERT_TRUE(timer.setSeconds(5));
  timer.detected(1000);
  TEST_ASSERT_TRUE(!timer.expire(5999));
  scan=second;
  scan.logo={};
  timer.detected(5999);
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).logo==second.logo);
  timer.setPhysicalPresence(true, 6000);
  if (timer.expire(21000)) scan={};
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).logo==second.logo);
  timer.setPhysicalPresence(false, 21000);
  TEST_ASSERT_TRUE(!timer.expire(25999));
  if (timer.expire(26000)) scan={};
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).kind==Kind::idle);
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).logo==projected.idleLogo);
  scan=first;
  scan.uid[3]^=1;
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).kind==Kind::unknown);
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).logo==unknown);
  scan=first;
  scan.length=7; // The same prefix is not the same UID.
  TEST_ASSERT_TRUE(local.displayFor(scan,unknown).kind==Kind::unknown);
  // A newly published logo is selected for the current tag without a rescan.
  local.tags[0].logo=MatrixR4Value::allOn;
  TEST_ASSERT_TRUE(local.displayFor(first,unknown).logo==MatrixR4Value::allOn);
  projected.count=0;
  TEST_ASSERT_TRUE(projected.displayFor(first,unknown).logo==unknown);
}

static void rfidTimeoutTests() {
  TrainPresenceTimeout clock;
  TEST_ASSERT_TRUE(clock.seconds()==60);
  TEST_ASSERT_TRUE(!clock.expire(60000));
  clock.detected(1000);
  TEST_ASSERT_TRUE(!clock.expire(60999));
  TEST_ASSERT_TRUE(clock.expire(61000));
  TEST_ASSERT_TRUE(!clock.expire(61001)); // One clear, not an ongoing BLE stream.

  TEST_ASSERT_TRUE(clock.setSeconds(5));
  clock.detected(200000);
  TEST_ASSERT_TRUE(!clock.expire(204000));
  clock.detected(204000); // A repeat sighting restarts the silence clock.
  TEST_ASSERT_TRUE(!clock.expire(208999));
  TEST_ASSERT_TRUE(clock.expire(209000));
  TEST_ASSERT_TRUE(!clock.expire(209001));

  // Shortening or extending a running deadline uses the last scan, not
  // the time at which the setting was written.
  clock.detected(220000);
  TEST_ASSERT_TRUE(!clock.expire(224000));
  TEST_ASSERT_TRUE(clock.setSeconds(10));
  TEST_ASSERT_TRUE(!clock.expire(228000));
  TEST_ASSERT_TRUE(clock.setSeconds(3));
  TEST_ASSERT_TRUE(clock.expire(228001));

  // Disabled means that a tag remains selected, including across rollover.
  TEST_ASSERT_TRUE(clock.setSeconds(0));
  clock.detected(0xffffff00u);
  TEST_ASSERT_TRUE(!clock.expire(0x000002e8u)); // 1000 ms since scan.
  TEST_ASSERT_TRUE(!clock.expire(0xffffff00u)); // almost a full wrap of age.
  TEST_ASSERT_TRUE(!clock.expire(0x000002e8u)); // age saturates, never wraps.
  TEST_ASSERT_TRUE(clock.setSeconds(5));
  TEST_ASSERT_TRUE(clock.expire(0x000002e9u));

  TEST_ASSERT_TRUE(clock.setSeconds(1));
  clock.detected(0xffffff00u);
  TEST_ASSERT_TRUE(!clock.expire(0x000002e7u));
  TEST_ASSERT_TRUE(clock.expire(0x000002e8u)); // millis() rollover.
  TEST_ASSERT_TRUE(!clock.setSeconds(TrainPresenceTimeout::maxSeconds+1));
  TEST_ASSERT_TRUE(clock.seconds()==1);
  TEST_ASSERT_TRUE(clock.setSeconds(TrainPresenceTimeout::maxSeconds));
  clock.detected(0);
  TEST_ASSERT_TRUE(!clock.expire(TrainPresenceTimeout::maxSeconds*1000u-1));
  TEST_ASSERT_TRUE(clock.expire(TrainPresenceTimeout::maxSeconds*1000u));

  const auto encoded=TrainPresenceTimeout::encode(180);
  TEST_ASSERT_TRUE((encoded==TrainPresenceTimeout::WireValue{0xb4,0,0,0}));
  uint32_t value=0;
  TEST_ASSERT_TRUE(TrainPresenceTimeout::decode(encoded.data(),encoded.size(),value) && value==180);
  TEST_ASSERT_TRUE(!TrainPresenceTimeout::decode(encoded.data(),3,value) && value==180);
  const auto invalid=TrainPresenceTimeout::encode(TrainPresenceTimeout::maxSeconds+1);
  TEST_ASSERT_TRUE(!TrainPresenceTimeout::decode(invalid.data(),invalid.size(),value) && value==180);
  const auto disabled=TrainPresenceTimeout::encode(0);
  TEST_ASSERT_TRUE(TrainPresenceTimeout::decode(disabled.data(),disabled.size(),value) && value==0);

  // A saved disabled setting is distinct from erased or damaged EEPROM.
  const auto previousDefault=TrainPresenceTimeout::stored(180);
  TEST_ASSERT_TRUE(TrainPresenceTimeout::restore(previousDefault,value) && value==180);
  const auto saved=TrainPresenceTimeout::stored(0);
  TEST_ASSERT_TRUE(TrainPresenceTimeout::restore(saved,value) && value==0);
  value=TrainPresenceTimeout::defaultSeconds;
  TrainPresenceTimeout::StoredValue erased{0xffffffffu,0xffffffffu,0xffffffffu};
  TEST_ASSERT_TRUE(!TrainPresenceTimeout::restore(erased,value) && value==60);
  auto damaged=saved;
  damaged[2]^=1;
  TEST_ASSERT_TRUE(!TrainPresenceTimeout::restore(damaged,value) && value==60);
  TEST_ASSERT_TRUE(!TrainPresenceTimeout::restore(TrainPresenceTimeout::stored(TrainPresenceTimeout::maxSeconds+1),value));
}

static void dockingPresenceTests() {
  TrainPresenceTimeout clock;
  // Physical presence without a scan never creates an RFID identity.
  clock.setPhysicalPresence(true, 100);
  TEST_ASSERT_TRUE(!clock.expire(1000000));
  clock.setPhysicalPresence(false, 1000001);
  TEST_ASSERT_TRUE(!clock.expire(1060001));

  // Docking just at the deadline wins. Both passive and charging supply
  // true; changing between them must not start an absence timeout.
  clock.detected(2000000);
  clock.setPhysicalPresence(true, 2060000);
  TEST_ASSERT_TRUE(!clock.expire(2060000));
  clock.setPhysicalPresence(true, 2200000);
  TEST_ASSERT_TRUE(!clock.expire(2300000));
  TEST_ASSERT_TRUE(clock.setSeconds(5));
  TEST_ASSERT_TRUE(!clock.expire(2400000)); // shorter setting while present
  clock.detected(2400001); // another tag still updates while docked
  TEST_ASSERT_TRUE(!clock.expire(2500000));
  clock.setPhysicalPresence(false, 2500000);
  TEST_ASSERT_TRUE(!clock.expire(2504999));
  // Redocking cancels accumulated absence; the next departure starts fresh.
  clock.setPhysicalPresence(true, 2504999);
  TEST_ASSERT_TRUE(!clock.expire(2600000));
  clock.setPhysicalPresence(false, 2600000);
  clock.setPhysicalPresence(false, 2604000); // unchanged sensor poll
  TEST_ASSERT_TRUE(!clock.expire(2604999));
  TEST_ASSERT_TRUE(clock.expire(2605000));
  TEST_ASSERT_TRUE(!clock.expire(2605001));

  // Late docking cannot resurrect a tag that was already cleared.
  clock.setPhysicalPresence(true, 2605002);
  clock.setPhysicalPresence(false, 2700000);
  TEST_ASSERT_TRUE(!clock.expire(2800000));

  // Docked through millis wrap, then a complete timeout across wrap.
  TEST_ASSERT_TRUE(clock.setSeconds(1));
  clock.setPhysicalPresence(true, 0xffff0000u);
  clock.detected(0xffffff00u);
  TEST_ASSERT_TRUE(!clock.expire(0x00000010u));
  clock.setPhysicalPresence(false, 0x00000010u);
  TEST_ASSERT_TRUE(!clock.expire(0x000003f7u));
  TEST_ASSERT_TRUE(clock.expire(0x000003f8u));
  clock.setPhysicalPresence(true, 0xffff0000u);
  clock.detected(0xffff0100u);
  clock.setPhysicalPresence(false, 0xffffff00u);
  TEST_ASSERT_TRUE(!clock.expire(0x000002e7u));
  TEST_ASSERT_TRUE(clock.expire(0x000002e8u));

  // Off remains off after departure, but re-enabling uses the undocked age.
  TEST_ASSERT_TRUE(clock.setSeconds(0));
  clock.detected(1000);
  clock.setPhysicalPresence(true, 2000);
  TEST_ASSERT_TRUE(!clock.expire(100000));
  clock.setPhysicalPresence(false, 100001);
  TEST_ASSERT_TRUE(!clock.expire(160001));
  TEST_ASSERT_TRUE(clock.setSeconds(60));
  TEST_ASSERT_TRUE(clock.expire(160002));
}

static void fusedPresenceTests()
{
  using E = PresenceEvidence;
  using S = TrainPresence::State;
  TrainPresence p(3000);

  // Never-seen sensors cannot cancel a definitive entrance event.
  TEST_ASSERT_TRUE(!p.update(1000, E::Clear, E::Unknown, true));
  TEST_ASSERT_TRUE(p.state() == S::Detected);
  TEST_ASSERT_TRUE(!p.update(60999, E::Clear, E::Clear, false));
  TEST_ASSERT_TRUE(p.update(61000, E::Clear, E::Clear, false));
  TEST_ASSERT_TRUE(p.state() == S::NoDetection);
  TEST_ASSERT_TRUE(!p.update(61001, E::Clear, E::Clear, false));

  // Optical detection is tentative. Charging promotes it; light noise and
  // loss cannot cancel observed charging. Asynchronous positive wins.
  TEST_ASSERT_TRUE(!p.update(70000, E::Clear, E::Occupied, false));
  TEST_ASSERT_TRUE(p.state() == S::Suspected);
  TEST_ASSERT_TRUE(!p.update(71000, E::Occupied, E::Clear, false));
  TEST_ASSERT_TRUE(p.state() == S::Detected);
  TEST_ASSERT_TRUE(!p.update(150000, E::Occupied, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(151000, E::Clear, E::Clear, false));
  TEST_ASSERT_TRUE(!p.update(153999, E::Clear, E::Clear, false));
  TEST_ASSERT_TRUE(!p.update(154000, E::Clear, E::Occupied, false));
  TEST_ASSERT_TRUE(!p.update(160000, E::Clear, E::Clear, false));
  TEST_ASSERT_TRUE(!p.update(163000, E::Clear, E::Clear, true));
  TEST_ASSERT_TRUE(!p.update(222999, E::Clear, E::Clear, false));
  TEST_ASSERT_TRUE(p.update(223000, E::Clear, E::Clear, false));

  // A sensor becoming unavailable does not assert departure. Start the
  // ordinary silence clock when the last holding sensor becomes unknown.
  TEST_ASSERT_TRUE(!p.update(230000, E::Occupied, E::Unknown, true));
  TEST_ASSERT_TRUE(!p.update(231000, E::Unknown, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(234000, E::Unknown, E::Unknown, false));
  TEST_ASSERT_TRUE(p.update(291000, E::Unknown, E::Unknown, false));

  // Zero suppresses the fallback, but not an observed departure.
  TEST_ASSERT_TRUE(p.setSeconds(0));
  TEST_ASSERT_TRUE(!p.update(300000, E::Unknown, E::Occupied, true));
  TEST_ASSERT_TRUE(!p.update(301000, E::Unknown, E::Clear, false));
  TEST_ASSERT_TRUE(p.update(304000, E::Unknown, E::Clear, false));
  TEST_ASSERT_TRUE(!p.update(310000, E::Unknown, E::Unknown, true));
  TEST_ASSERT_TRUE(!p.update(610000, E::Unknown, E::Unknown, false));
  TEST_ASSERT_TRUE(p.state() == S::Detected);

  // Departure grace and new-arrival precedence survive millis rollover.
  TEST_ASSERT_TRUE(!p.update(0xfffff000u, E::Occupied, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(0xffffff00u, E::Clear, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(2743u, E::Clear, E::Unknown, false));
  TEST_ASSERT_TRUE(p.update(2744u, E::Clear, E::Unknown, false));

  // A short fallback must not undermine the independently configured
  // grace period for a measured departure.
  TEST_ASSERT_TRUE(p.setSeconds(1));
  TEST_ASSERT_TRUE(!p.update(10000, E::Occupied, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(11000, E::Clear, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(12000, E::Clear, E::Unknown, false));
  TEST_ASSERT_TRUE(p.update(14000, E::Clear, E::Unknown, false));

  // Losing the sensor that reported clear during the grace period
  // invalidates that candidate, rather than inventing a departure.
  TEST_ASSERT_TRUE(p.setSeconds(60));
  TEST_ASSERT_TRUE(!p.update(20000, E::Occupied, E::Unknown, true));
  TEST_ASSERT_TRUE(!p.update(21000, E::Clear, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(23000, E::Unknown, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(24000, E::Unknown, E::Unknown, false));
  TEST_ASSERT_TRUE(!p.update(82999, E::Unknown, E::Unknown, false));
  TEST_ASSERT_TRUE(p.update(83000, E::Unknown, E::Unknown, false));
}

// Native EEPROM double: bounded writes may be deliberately interrupted.
struct FakeEEPROM {
  std::array<uint8_t,8192> bytes;
  int reportedLength=8192;
  size_t writeLimit=bytes.size();
  size_t puts=0;
  FakeEEPROM() { bytes.fill(0xff); }
  int length() const { return reportedLength; }
  template<typename T> void get(int address,T& out) const {
    std::memcpy(&out,bytes.data()+address,sizeof(T));
  }
  template<typename T> void put(int address,const T& value) {
    ++puts;
    std::memcpy(bytes.data()+address,&value,std::min(sizeof(T),writeLimit));
  }
};
using TestRegistryStore=RegistryEEPROM<FakeEEPROM,1024,1024>;

static void eepromRegistryTests() {
  FakeEEPROM memory;
  // Reader settings remain in block 0, independent of both registry copies.
  const auto timeout=TrainPresenceTimeout::stored(5);
  memory.put(0,timeout);
  const auto originalTimeout=memory.bytes;
  TestRegistryStore storage(memory);
  StationRegistry current;
  TEST_ASSERT_TRUE(storage.begin(current) && !storage.hasSavedRegistry());
  TEST_ASSERT_TRUE(current.count==0);
  StationRegistry first;
  first.count=2;
  first.tags[0]={4,{0xc0,0x05,0x1f,0x3b},{0xE07F0FD9,0xBCF3CF3C,0x63C63C63}};
  first.tags[1]={4,{0xf0,0xbe,0x1f,0x3b},{0x20440280,0x1801A658,0x6149230C}};
  TEST_ASSERT_TRUE(storage.save(first,current));
  TEST_ASSERT_TRUE(storage.hasSavedRegistry() && storage.savedGeneration()==1);
  current=first;
  const auto previousPuts=memory.puts;
  TEST_ASSERT_TRUE(storage.save(first,current) && memory.puts==previousPuts);
  TEST_ASSERT_TRUE(std::equal(memory.bytes.begin(),memory.bytes.begin()+1024,originalTimeout.begin()));
  TestRegistryStore reboot(memory);
  StationRegistry loaded;
  TEST_ASSERT_TRUE(reboot.begin(loaded) && loaded==first);
  auto newer=first;
  newer.tags[0].logo=MatrixR4Value::allOn;
  memory.writeLimit=15; // interrupted inactive block write; CRC not written.
  TEST_ASSERT_TRUE(!reboot.save(newer,loaded));
  TEST_ASSERT_TRUE(reboot.failureReason()!=nullptr && reboot.savedGeneration()==1);
  TestRegistryStore afterTornWrite(memory);
  StationRegistry old;
  TEST_ASSERT_TRUE(afterTornWrite.begin(old) && old==first);
  memory.writeLimit=memory.bytes.size();
  TEST_ASSERT_TRUE(afterTornWrite.save(newer,old) && afterTornWrite.savedGeneration()==2);
  TestRegistryStore afterSave(memory);
  StationRegistry newLoaded;
  TEST_ASSERT_TRUE(afterSave.begin(newLoaded) && newLoaded==newer);
  // Even a corrupted newest block leaves the other verified copy usable.
  memory.bytes[2048+10]^=1;
  TestRegistryStore afterCorruption(memory);
  StationRegistry recovered;
  TEST_ASSERT_TRUE(afterCorruption.begin(recovered) && recovered==first);
  // An explicit empty table is durable rather than a missing snapshot.
  StationRegistry empty;
  empty.idleLogo=MatrixR4Value::allOn;
  TEST_ASSERT_TRUE(afterCorruption.save(empty,recovered));
  TestRegistryStore emptyReboot(memory);
  StationRegistry emptyLoaded;
  TEST_ASSERT_TRUE(emptyReboot.begin(emptyLoaded) && emptyReboot.hasSavedRegistry() && emptyLoaded==empty);
  TEST_ASSERT_TRUE(std::equal(memory.bytes.begin(),memory.bytes.begin()+1024,originalTimeout.begin()));
  // Generation arithmetic is wrap-safe.
  FakeEEPROM wrap;
  StationRegistry::Bytes encoded{};
  TEST_ASSERT_TRUE(first.encode(encoded,0xffffffffu)>0);
  wrap.put(1024,encoded);
  TestRegistryStore rollover(wrap);
  StationRegistry beforeWrap;
  TEST_ASSERT_TRUE(rollover.begin(beforeWrap) && beforeWrap==first);
  TEST_ASSERT_TRUE(rollover.save(newer,beforeWrap) && rollover.savedGeneration()==0);
  TestRegistryStore wrapped(wrap);
  StationRegistry afterWrap;
  TEST_ASSERT_TRUE(wrapped.begin(afterWrap) && afterWrap==newer);
  // Capacity includes whole reserved blocks; never write off the end.
  FakeEEPROM shortMemory;
  shortMemory.reportedLength=2048;
  TestRegistryStore unavailable(shortMemory);
  StationRegistry none;
  TEST_ASSERT_TRUE(!unavailable.begin(none) && !unavailable.isReady());
  TEST_ASSERT_TRUE(!unavailable.save(first,none) && shortMemory.puts==0);
}

static void uuidTests() {
  TEST_ASSERT_TRUE(std::string(makeUuidWithService("Train Station").data())=="00000000-5472-6169-6E20-53746174696F");
  TEST_ASSERT_TRUE(std::string(makeUuidWithService("A").data())=="00000000-4100-0000-0000-000000000000");
}

void setUp() {}
void tearDown() {}

int main() {
  UNITY_BEGIN();
  RUN_TEST(uuidTests);
  RUN_TEST(matrixTests);
  RUN_TEST(registrationTests);
  RUN_TEST(rfidTimeoutTests);
  RUN_TEST(dockingPresenceTests);
  RUN_TEST(fusedPresenceTests);
  RUN_TEST(stationDisplayTests);
  RUN_TEST(eepromRegistryTests);
  return UNITY_END();
}
