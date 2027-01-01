#pragma once
#include <array>
#include <algorithm>
#include <cstdint>
#include <cstddef>
#include "src/display/MatrixR4Value.h"

// App-owned table. UID length is part of identity; the station idle frame is separate.
struct StationTag {
  uint8_t length = 0;
  std::array<uint8_t, 10> uid{};
  MatrixR4Value::Value logo{};
  bool sameTag(const StationTag& other) const {
    return length == other.length && uid == other.uid;
  }
  bool operator==(const StationTag& other) const {
    return sameTag(other) && logo == other.logo;
  }
  bool valid() const {
    return (length == 4 || length == 7 || length == 10) &&
      std::any_of(uid.begin(), uid.begin() + length, [](uint8_t b){ return b != 0; }) &&
      std::all_of(uid.begin() + length, uid.end(), [](uint8_t b){ return b == 0; });
  }
};

struct StationRegistry {
  static constexpr size_t capacity = 32;
  uint8_t count = 0;
  MatrixR4Value::Value idleLogo = MatrixR4Value::circle;
  std::array<StationTag, capacity> tags{};
  bool valid() const {
    if (count > capacity) return false;
    for (size_t i = 0; i < count; ++i) {
      if (!tags[i].valid()) return false;
      for (size_t j = 0; j < i; ++j) if (tags[i].sameTag(tags[j])) return false;
    }
    return true;
  }
  bool operator==(const StationRegistry& other) const {
    return count <= capacity && count == other.count && idleLogo == other.idleLogo && std::equal(tags.begin(), tags.begin() + count, other.tags.begin());
  }
  const MatrixR4Value::Value* find(const StationTag& tag) const {
    for (size_t i = 0; i < count; ++i) if (tags[i].sameTag(tag)) return &tags[i].logo;
    return nullptr;
  }

  // Local presentation policy, independent of BLE and app connectivity.
  enum class DisplayKind { idle, registered, unknown };
  struct Display {
    DisplayKind kind;
    MatrixR4Value::Value logo;
  };
  Display displayFor(const StationTag& tag, const MatrixR4Value::Value& unknownLogo) const {
    if (!tag.length) return {DisplayKind::idle, idleLogo};
    if (tag.valid()) {
      if (auto* logo=find(tag)) return {DisplayKind::registered, *logo};
    }
    return {DisplayKind::unknown, unknownLogo};
  }

  // Portable disk encoding v2: magic/version, generation LE, count, idle logo,
  // 23 bytes/entry, CRC32 LE. Version 1 lacks the idle logo and remains readable.
  static constexpr size_t maxBytes = 25 + capacity * 23;
  using Bytes = std::array<uint8_t, maxBytes>;
  static uint32_t read32(const uint8_t* p) {
    return uint32_t(p[0]) | (uint32_t(p[1]) << 8) | (uint32_t(p[2]) << 16) | (uint32_t(p[3]) << 24);
  }
  static void write32(uint8_t* p, uint32_t value) {
    for (int i = 0; i < 4; ++i) p[i] = uint8_t(value >> (8 * i));
  }
  static uint32_t crc(const uint8_t* p, size_t size) {
    uint32_t value = 0xffffffffu;
    for (size_t i = 0; i < size; ++i) {
      value ^= p[i];
      for (int bit = 0; bit < 8; ++bit)
        value = (value >> 1) ^ ((value & 1) ? 0xedb88320u : 0u);
    }
    return ~value;
  }
  size_t encode(Bytes& bytes, uint32_t generation) const {
    if (!valid()) return 0;
    bytes[0]='J'; bytes[1]='R'; bytes[2]='F'; bytes[3]=2;
    write32(bytes.data()+4, generation);
    bytes[8]=count;
    size_t pos=9;
    for (auto word:idleLogo) { write32(bytes.data()+pos,word); pos+=4; }
    for (size_t i=0; i<count; ++i) {
      const auto& tag=tags[i];
      bytes[pos++]=tag.length;
      for (auto b:tag.uid) bytes[pos++]=b;
      for (auto word:tag.logo) { write32(bytes.data()+pos,word); pos+=4; }
    }
    write32(bytes.data()+pos,crc(bytes.data(),pos));
    return pos+4;
  }
  static bool decode(const Bytes& bytes, size_t size, StationRegistry& out, uint32_t& generation) {
    if (size < 13 || size > bytes.size() || bytes[0]!='J' || bytes[1]!='R' ||
        bytes[2]!='F' || (bytes[3]!=1 && bytes[3]!=2) || bytes[8]>capacity ||
        size != size_t((bytes[3]==2 ? 25 : 13)+23*bytes[8]) ||
        read32(bytes.data()+size-4)!=crc(bytes.data(),size-4)) return false;
    StationRegistry candidate;
    candidate.count=bytes[8];
    size_t pos=9;
    if (bytes[3]==2) for (auto& word:candidate.idleLogo) { word=read32(bytes.data()+pos); pos+=4; }
    for (size_t i=0; i<candidate.count; ++i) {
      auto& tag=candidate.tags[i];
      tag.length=bytes[pos++];
      for (auto& b:tag.uid) b=bytes[pos++];
      for (auto& word:tag.logo) { word=read32(bytes.data()+pos); pos+=4; }
    }
    if (!candidate.valid()) return false;
    out=candidate;
    generation=read32(bytes.data()+4);
    return true;
  }
};

// Full replacement transaction. All packets fit default ATT MTU (20-byte payload).
// BEGIN [0, token LE32, count], TAG [1,index,length,UID...],
// LOGO [2,index,three LE32 words], COMMIT [3,token LE32],
// IDLE [4,three LE32 words] before COMMIT. Older senders may omit IDLE.
class RegistryTransfer {
public:
  enum Status : uint8_t { idle=0, saved=1, invalid=2, storageError=3 };
  StationRegistry staged;
  uint32_t token=0;
  bool pending=false;

  // Only a matching complete commit can make a table visible to the station.
  bool receive(const uint8_t* p, size_t n) {
    if (pending) return false;
    if (!n) { active=false; return false; }
    switch (p[0]) {
    case 0:
      active=false;
      if (n!=6) return false;
      token=StationRegistry::read32(p+1);
      staged=StationRegistry{};
      staged.count=p[5];
      index=0; hasTag=false; hasIdle=false;
      active=staged.count<=StationRegistry::capacity;
      return false;
    case 1:
      if (!active || hasTag || index>=staged.count || n<3 || p[1]!=index ||
          (p[2]!=4 && p[2]!=7 && p[2]!=10) || n!=size_t(3+p[2])) { active=false; return false; }
      staged.tags[index].length=p[2];
      std::copy_n(p+3,p[2],staged.tags[index].uid.begin());
      hasTag=true;
      return false;
    case 2:
      if (!active || !hasTag || index>=staged.count || n!=14 || p[1]!=index) { active=false; return false; }
      for (int i=0;i<3;++i) staged.tags[index].logo[i]=StationRegistry::read32(p+2+4*i);
      ++index; hasTag=false;
      return false;
    case 4:
      if (!active || hasTag || hasIdle || index!=staged.count || n!=13) { active=false; return false; }
      for (int i=0;i<3;++i) staged.idleLogo[i]=StationRegistry::read32(p+1+4*i);
      hasIdle=true;
      return false;
    case 3:
      if (n!=5 || StationRegistry::read32(p+1)!=token) { active=false; return false; }
      pending=active && !hasTag && index==staged.count && staged.valid();
      active=false;
      return true; // commit observed; pending distinguishes accepted vs invalid
    default: active=false; return false;
    }
  }
  void rejectPacket() { if (!pending) active=false; }
  void finish() { pending=false; }
private:
  bool active=false;
  bool hasTag=false;
  bool hasIdle=false;
  uint8_t index=0;
};
