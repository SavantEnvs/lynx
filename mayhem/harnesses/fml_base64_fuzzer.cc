// Fuzzes clay's fml::Base64 decoder/encoder (clay/fml/base64.cc), used for
// data-URI images and persistent shader-cache keys. Upstream fix 1102d4a5c6
// hardened its size arithmetic. Follows the documented two-pass contract in
// clay/fml/base64.h: Decode(src, len, nullptr, &n) to size, then decode into n
// bytes; the decoded bytes are re-encoded and decoded again, which must
// round-trip exactly.
//
// Every in-tree caller hands Decode a NUL-terminated buffer
// (clay/net/loader/data_image_loader.cc: strlen() of a C string;
// clay/ui/resource/font_resource_manager.cc: std::string::c_str()), and the
// decoder peeks one byte past the last character looking for that NUL, so the
// input is passed the same way: as a std::string's c_str()/size().
#include <cstddef>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "clay/fml/base64.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
  const std::string input(reinterpret_cast<const char*>(data), size);
  const char* src = input.c_str();
  size_t n = 0;
  if (fml::Base64::Decode(src, size, nullptr, &n) != fml::Base64::kNoError) {
    return 0;
  }
  std::vector<uint8_t> decoded(n + 1);
  size_t m = n;
  if (fml::Base64::Decode(src, size, decoded.data(), &m) !=
      fml::Base64::kNoError) {
    abort();  // sizing pass accepted the input, decode pass must too
  }
  if (m > n) abort();  // wrote more than the sizing pass promised
  size_t elen = fml::Base64::Encode(decoded.data(), m, nullptr);
  std::vector<char> encoded(elen + 1);
  fml::Base64::Encode(decoded.data(), m, encoded.data());
  size_t r = 0;
  if (fml::Base64::Decode(encoded.data(), elen, nullptr, &r) !=
      fml::Base64::kNoError) {
    abort();
  }
  std::vector<uint8_t> again(r + 1);
  fml::Base64::Decode(encoded.data(), elen, again.data(), &r);
  if (r != m || memcmp(again.data(), decoded.data(), m) != 0) abort();
  return 0;
}
