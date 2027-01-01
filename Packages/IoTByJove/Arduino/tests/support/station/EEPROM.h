#pragma once
#include <cstring>
#include <array>
struct EEPROMClass{
	std::array<unsigned char,8192> bytes;
	EEPROMClass(){bytes.fill(255);}
	int length(){return bytes.size();}
	template<class T> void get(int a,T& v){std::memcpy(&v,bytes.data()+a,sizeof(v));}
	template<class T> void put(int a,const T& v){std::memcpy(bytes.data()+a,&v,sizeof(v));}
};
inline EEPROMClass EEPROM;
#define FLASH_BLOCK_SIZE 1024
