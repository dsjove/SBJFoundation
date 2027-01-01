#pragma once
#include <array>
#include <string>
#include <algorithm>
#include <cstdint>

using BLEUUID = std::array<char, 37>;

inline BLEUUID makeUuidWithService(const std::string& name, const std::string& overrideId = "")
{
  BLEUUID result{};
  if (overrideId.size() == 36) {
    std::copy_n(overrideId.begin(), 36, result.begin());
    return result;
  }
  result.fill('0');
  result[8] = result[13] = result[18] = result[23] = '-';
  result[36] = '\0';
  constexpr char hex[] = "0123456789ABCDEF";
  size_t pos = 9;
  for (size_t i = 0; i < 12 && i < name.size(); ++i) {
    if (result[pos] == '-') ++pos;
    auto byte = static_cast<uint8_t>(name[i]);
    result[pos++] = hex[byte >> 4];
    result[pos++] = hex[byte & 15];
  }
  return result;
}
