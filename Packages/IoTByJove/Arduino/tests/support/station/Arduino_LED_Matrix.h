#pragma once
#include "Arduino.h"
inline std::array<uint32_t,3> physicalFrame;
struct ArduinoLEDMatrix{
	void begin(){}
	void loadFrame(const uint32_t* p){std::copy_n(p,3,physicalFrame.begin());}
};
