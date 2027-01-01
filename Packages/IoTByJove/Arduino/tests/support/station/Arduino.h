#pragma once
#include <cstdint>
#include <cstddef>
#include <cstdio>
#include <algorithm>
#include <array>
inline uint32_t fakeNow = 0;
inline int fakeDock = 0;
inline unsigned fakeAnalogReads = 0;
inline unsigned fakeDigitalReads = 0;
inline int fakeLightA = 800;
inline int fakeLightB = 800;
inline int fakeButton = 1;
inline uint32_t millis() { return fakeNow; }
inline void delay(unsigned long ms) { fakeNow += ms; }
constexpr int INPUT = 0, OUTPUT = 1, INPUT_PULLUP = 2, HIGH = 1, LOW = 0, HEX = 16;
constexpr int A0 = 14, A1 = 15, A2 = 16;
inline std::array<int, 256> fakePinModes = [] {
  std::array<int, 256> modes{};
  modes.fill(-1);
  return modes;
}();
inline void pinMode(int pin, int mode) { fakePinModes.at(pin) = mode; }
inline void digitalWrite(int, int) {}
inline void analogWrite(int, int) {}
inline int digitalRead(int pin)
{
  ++fakeDigitalReads;
  return pin == 45 ? fakeButton : 0;
}
inline int analogRead(int pin)
{
  ++fakeAnalogReads;
  return pin == 43 ? fakeLightA : pin == 44 ? fakeLightB : fakeDock;
}
struct SerialPort
{
  void begin(int) {}
  template<class T> void print(T) {}
  template<class T> void print(T, int) {}
  template<class T> void println(T) {}
  void println() {}
  int available() { return 0; }
  int read() { return -1; }
};
inline SerialPort Serial;
