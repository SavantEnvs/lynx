// Fuzzes lynx::base string helpers (base/src/string/string_utils.cc) that
// template/CSS/attribute strings pass through: UTF-8 <-> UTF-16/UTF-32
// conversion, UTF-8 validation, splitting (plain, bracket-aware, space out of
// brackets), trimming and case conversion. The first byte selects the
// splitting separator; the rest is the string.
#include <cstddef>
#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

#include "base/include/string/string_utils.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
  if (size < 1) return -1;
  const char sep = static_cast<char>(data[0]);
  const std::string s(reinterpret_cast<const char*>(data + 1), size - 1);
  namespace b = lynx::base;

  (void)b::IsValidUtf8(data + 1, size - 1);
  std::u16string u16 = b::U8StringToU16(s);
  std::string back8 = b::U16StringToU8(u16);
  std::u32string u32 = b::U8StringToU32(s);
  (void)b::U32StringToU8(u32);
  (void)b::U16StringToU32(u16);
  (void)b::U32StringToU16(u32);
  (void)back8;

  std::vector<std::string> parts;
  (void)b::SplitString(s, sep, parts);
  std::vector<std::string> spaced;
  (void)b::SplitStringBySpaceOutOfBrackets(s, spaced);
  (void)b::SplitStringIgnoreBracket(s, sep);
  (void)b::SplitToStringViews(s, std::string(1, sep));
  (void)b::SplitStringByCharsOrderly<':', ';'>(s);
  (void)b::TrimString(s);
  (void)b::CamelCaseToDashCase(s);
  (void)b::StringToLowerASCII(s);
  (void)b::RemoveSpaces(s);
  return 0;
}
