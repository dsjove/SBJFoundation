#pragma once
#include "Arduino.h"
#include <vector>
inline bool haveCard = false;
inline bool fakeReadSuccess = true;
inline std::array<uint8_t, 10> fakeUID{0xc0, 0x05, 0x1f, 0x3b};
inline uint8_t fakeUIDLength = 4;
inline std::vector<uint32_t> readerPolls;
inline std::vector<uint32_t> readerResets;
inline unsigned readerReadAttempts = 0;
struct MFRC522
{
  struct Uid
  {
    uint8_t size = 4;
    uint8_t uidByte[10]{};
  };
  Uid uid;
  constexpr static int RxGain_max = 1;
  MFRC522(int, int) {}
  void PCD_Init() { readerResets.push_back(millis()); }
  bool PICC_IsNewCardPresent()
  {
    readerPolls.push_back(millis());
    return haveCard;
  }
  bool PICC_ReadCardSerial()
  {
    ++readerReadAttempts;
    haveCard = false;
    uid.size = fakeUIDLength;
    std::copy(fakeUID.begin(), fakeUID.end(), uid.uidByte);
    return fakeReadSuccess;
  }
  void PICC_HaltA() {}
  void PCD_StopCrypto1() {}
  void PCD_SetAntennaGain(int) {}
};
