#pragma once
#include "StationRegistry.h"

// The backend has the Arduino EEPROM length/get/put interface. Each encoded
// snapshot fits within a separate R4 data-flash erase block. The configured
// first address leaves the reader's timeout in its own block. CRC and generation
// make a torn write detectable while the previously valid block is untouched.
template <typename Memory, int FirstAddress, int SlotStride>
class RegistryEEPROM {
public:
  static_assert(FirstAddress>=0 && SlotStride>=int(StationRegistry::maxBytes),
                "Registry slots must fit the complete encoded snapshot");
  static constexpr int requiredBytes=FirstAddress+2*SlotStride;

  explicit RegistryEEPROM(Memory& memory): memory(memory) {}

  bool begin(StationRegistry& registry) {
    active=-1;
    generation=0;
    lastError=nullptr;
    ready=memory.length()>=requiredBytes;
    if (!ready) return fail("not enough EEPROM for two registry slots");
    StationRegistry a,b;
    uint32_t ga=0,gb=0;
    const bool va=readSlot(0,a,ga), vb=readSlot(1,b,gb);
    if (va || vb) {
      if (vb && (!va || (gb!=ga && uint32_t(gb-ga)<0x80000000u))) {
        active=1; generation=gb; registry=b;
      } else {
        active=0; generation=ga; registry=a;
      }
    }
    return true;
  }

  bool hasSavedRegistry() const { return active>=0; }
  bool isReady() const { return ready; }
  uint32_t savedGeneration() const { return generation; }
  const char* failureReason() const { return lastError; }

  bool save(const StationRegistry& candidate, const StationRegistry& current) {
    lastError=nullptr;
    if (!ready) return fail("EEPROM storage unavailable");
    if (!candidate.valid()) return fail("candidate invalid");
    if (active>=0 && candidate==current) {
      StationRegistry checked; uint32_t version=0;
      if (readSlot(active,checked,version) && checked==candidate && version==generation) return true;
    }
    const int slot=active==0 ? 1:0;
    const uint32_t next=generation+1;
    StationRegistry::Bytes bytes{};
    if (!candidate.encode(bytes,next)) return fail("registry encoding failed");
    // One bounded put, wholly inside the inactive flash block. Do not write
    // per tag or per detection. The Arduino API handles the block update.
    memory.put(address(slot),bytes);
    StationRegistry verified; uint32_t actual=0;
    if (!readSlot(slot,verified,actual)) return fail("EEPROM read-back failed header/CRC validation");
    if (actual!=next) return fail("EEPROM read-back generation mismatch");
    if (!(verified==candidate)) return fail("EEPROM read-back registry content mismatch");
    active=slot;
    generation=next;
    return true;
  }

private:
  Memory& memory;
  bool ready=false;
  int active=-1;
  uint32_t generation=0;
  const char* lastError=nullptr;

  static constexpr int address(int slot) { return FirstAddress+slot*SlotStride; }

  bool fail(const char* reason) { lastError=reason; return false; }

  bool readSlot(int slot, StationRegistry& registry, uint32_t& version) {
    StationRegistry::Bytes bytes{};
    memory.get(address(slot),bytes);
    // The slot is fixed size; the encoded header identifies the actual
    // payload length, and decode validates magic, version, UID and CRC.
    if ((bytes[3]!=1 && bytes[3]!=2) || bytes[8]>StationRegistry::capacity) return false;
    const size_t size=(bytes[3]==2 ? 25u : 13u)+23u*bytes[8];
    return StationRegistry::decode(bytes,size,registry,version);
  }
};
