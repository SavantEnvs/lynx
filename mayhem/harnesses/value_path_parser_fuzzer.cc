// Fuzzes lynx::lepus::ParseValuePath (base/src/value/path_parser.cc), which
// splits data-binding key paths such as "a.b[1].c" coming from template
// bundles and setData/updateData calls into path segments.
#include <cstddef>
#include <cstdint>
#include <string>

#include "base/include/value/path_parser.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
  std::string path(reinterpret_cast<const char*>(data), size);
  auto segments = lynx::lepus::ParseValuePath(path);
  size_t total = 0;
  for (const auto& s : segments) total += s.size();
  (void)total;
  return 0;
}
