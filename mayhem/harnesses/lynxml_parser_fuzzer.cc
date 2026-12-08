// Fuzzes lynx's LynxML document reader (core/template_bundle/lynxml):
// lynx::lynxml::ParseLynxMLSources() runs LynxMLParser over a LynxML source
// (doctype, root element and its attributes, comments, raw-text <script>/
// <style> blocks) and collects the source blocks and page config through
// LynxMLSourceObserver. The extracted <style> text is then tokenized with the
// CSS-ng tokenizer, as the bundle builder's style parser does.
#include <cstddef>
#include <cstdint>
#include <string_view>

#include "core/renderer/css/ng/parser/css_tokenizer.h"
#include "core/template_bundle/lynxml/lynxml_source_observer.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
  std::string_view source(reinterpret_cast<const char*>(data), size);
  auto result = lynx::lynxml::ParseLynxMLSources(source);
  if (result.error.empty() && !result.sources.style.empty()) {
    lynx::css::CSSTokenizer tokenizer(result.sources.style);
    (void)tokenizer.TokenizeToEOF();
  }
  return 0;
}
