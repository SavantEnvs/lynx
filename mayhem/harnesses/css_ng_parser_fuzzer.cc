// Fuzzes lynx's CSS-ng front end (core/renderer/css/ng): the CSS tokenizer plus
// the selector-list, media-query, @supports-condition and @font-face
// descriptor parsers that read stylesheet text from template bundles and
// LynxML sources. The first byte selects the parser; the rest is the CSS text.
// Mirrors the upstream tests (selector/css_selector_parser_test.cc,
// parser/*_parser_test.cc): tokenize, parse, serialize.
#include <cstddef>
#include <cstdint>
#include <string>
#include <unordered_map>

#include "core/renderer/css/ng/parser/css_parser_token_range.h"
#include "core/renderer/css/ng/parser/css_tokenizer.h"
#include "core/renderer/css/ng/parser/font_face_parser.h"
#include "core/renderer/css/ng/parser/media_query_parser.h"
#include "core/renderer/css/ng/parser/supports_condition_parser.h"
#include "core/renderer/css/ng/selector/css_parser_context.h"
#include "core/renderer/css/ng/selector/css_selector_parser.h"
#include "core/renderer/css/ng/selector/lynx_css_selector_list.h"

using namespace lynx::css;  // NOLINT

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
  if (size < 1) return -1;
  const uint8_t mode = data[0];
  const std::string text(reinterpret_cast<const char*>(data + 1), size - 1);
  switch (mode % 5) {
    case 0: {
      CSSParserContext context;
      CSSTokenizer tokenizer(text);
      const auto tokens = tokenizer.TokenizeToEOF();
      CSSParserTokenRange range(tokens);
      LynxCSSSelectorVector vector =
          CSSSelectorParser::ParseSelector(range, &context);
      auto list = CSSSelectorParser::AdoptSelectorVector(vector);
      (void)list.SelectorsText();
      break;
    }
    case 1:
      (void)MediaQueryParser::ParseMediaQuerySet(text);
      break;
    case 2:
      (void)MediaQueryParser::ParseMediaCondition(text);
      break;
    case 3:
      (void)SupportsConditionParser::Parse(text);
      break;
    case 4: {
      // "name:value;name:value" -> descriptor map, as a @font-face block body.
      std::unordered_map<std::string, std::string> descriptors;
      size_t pos = 0;
      while (pos < text.size()) {
        size_t end = text.find(';', pos);
        if (end == std::string::npos) end = text.size();
        std::string decl = text.substr(pos, end - pos);
        size_t colon = decl.find(':');
        if (colon != std::string::npos) {
          descriptors[decl.substr(0, colon)] = decl.substr(colon + 1);
        }
        pos = end + 1;
      }
      (void)FontFaceParser::Parse(descriptors);
      break;
    }
  }
  return 0;
}
