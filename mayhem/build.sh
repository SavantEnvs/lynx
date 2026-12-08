#!/usr/bin/env bash
#
# mayhem/build.sh — build lynx's fuzz harnesses and the matching upstream unit tests.
#
# Upstream builds with GN/ninja and a toolchain + dependency tree (`tools/hab sync`, ~4.3 GB:
# bundled clang 18, Chromium //build, googletest, v8, primjs, ...) fetched at sync time. The code
# fuzzed here — clay's fml::Base64 codec, lynx::base's value-path parser and string helpers, and
# the CSS-ng tokenizer/selector/media-query/@supports/@font-face parsers and the LynxML reader —
# has no third-party dependencies, so its upstream sources are compiled directly with the base
# image's clang. Two stand-in headers live in mayhem/shim: Chromium's build/build_config.h (Linux
# macros only) and a forwarder from upstream's third_party/googletest path to Debian's libgtest-dev.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"
OUT="$SRC/mayhem/out"          # gitignored by mayhem/.gitignore
mkdir -p "$OUT/fuzz" "$OUT/test"

# Upstream headers rely on libc++'s transitive <cstdint>; libstdc++ needs it explicit.
COMMON=(-std=c++17 -include cstdint -I"$SRC" -I"$SRC/mayhem/shim"
        -DOS_LINUX=1 -DOS_POSIX=1 -DNDEBUG -DLYNX_MIN_LOG_LEVEL=5 -DBASE_NO_EXPORT)

LIB_SRCS=(
  clay/fml/base64.cc
  base/src/value/path_parser.cc
  base/src/value/base_string.cc
  base/src/value/base_value.cc
  base/src/value/byte_array.cc
  base/src/value/table.cc
  base/src/value/lynx_value_extended_empty.cc
  base/src/vector.cc
  base/src/string/string_utils.cc
  base/src/string/string_number_convert.cc
  base/src/string/unicode_decode_utils.cc
  base/src/log/logging.cc
  base/src/log/log_stream.cc
  base/src/log/alog_wrapper.cc
  base/src/log/logging_base.cc
  base/src/log/logging_platform_default.cc
  base/src/fml/time/time_point.cc
  base/src/debug/lynx_error.cc
  core/renderer/css/ng/css_ng_utils.cc
  core/renderer/css/ng/font_face/font_face_rule.cc
  core/renderer/css/ng/supports/supports_condition.cc
  core/renderer/css/ng/selector/css_selector_parser.cc
  core/renderer/css/ng/selector/lynx_css_selector.cc
  core/renderer/css/ng/selector/lynx_css_selector_extra_data.cc
  core/renderer/css/ng/selector/lynx_css_selector_impl.cc
  core/renderer/css/ng/selector/lynx_css_selector_list.cc
  core/template_bundle/lynxml/lynxml_parser.cc
  core/template_bundle/lynxml/lynxml_source_observer.cc
)
# Every non-test source of the CSS-ng parser and media-query directories, and the in-tree
# double-conversion (upstream's third_party/double-conversion, used by string_to_number.cc).
while IFS= read -r f; do LIB_SRCS+=("$f"); done < <(
  ls core/renderer/css/ng/parser/*.cc core/renderer/css/ng/media_query/*.cc \
     third_party/double-conversion/double-conversion/*.cc | grep -v '_test\.cc$' | LC_ALL=C sort)

# compile_lib <objdir> <flags...> — object per source, in parallel.
compile_lib() {
  local dir="$1"; shift
  mkdir -p "$dir"
  printf '%s\n' "${LIB_SRCS[@]}" | xargs -P "$MAYHEM_JOBS" -I{} sh -c '
    d="$1"; shift; src="$1"; shift
    o="$d/$(echo "$src" | tr / _).o"
    exec '"$CXX"' "$@" -c "$src" -o "$o"' _ "$dir" {} "$@"
}

# 1) The project sources, instrumented (ASan+UBSan halting, SanCov, DWARF 3).
# shellcheck disable=SC2086
compile_lib "$OUT/fuzz/obj" "${COMMON[@]}" $SANITIZER_FLAGS $DEBUG_FLAGS -fsanitize=fuzzer-no-link
# shellcheck disable=SC2086
$CXX "${COMMON[@]}" $SANITIZER_FLAGS $DEBUG_FLAGS -c mayhem/lsan_off.cc -o "$OUT/fuzz/lsan_off.o"
# shellcheck disable=SC2086
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$OUT/fuzz/standalone_main.o"

# 2) Each harness twice: libFuzzer binary and run-once standalone reproducer.
for h in fml_base64 value_path_parser string_utils css_ng_parser lynxml_parser; do
  # shellcheck disable=SC2086
  $CXX "${COMMON[@]}" $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE \
    "mayhem/harnesses/${h}_fuzzer.cc" "$OUT/fuzz/obj"/*.o "$OUT/fuzz/lsan_off.o" \
    -o "/mayhem/${h}_fuzzer"
  # shellcheck disable=SC2086
  $CXX "${COMMON[@]}" $SANITIZER_FLAGS $DEBUG_FLAGS \
    "mayhem/harnesses/${h}_fuzzer.cc" "$OUT/fuzz/obj"/*.o "$OUT/fuzz/lsan_off.o" \
    "$OUT/fuzz/standalone_main.o" -o "/mayhem/${h}_fuzzer-standalone"
done

# 3) Upstream's own gtest unit tests for the same code, normal flags (no sanitizers).
# shellcheck disable=SC2086
compile_lib "$OUT/test/obj" "${COMMON[@]}" -O1 $COVERAGE_FLAGS
# shellcheck disable=SC2086
$CXX "${COMMON[@]}" -O1 $COVERAGE_FLAGS \
  clay/fml/base64_unittests.cc \
  base/src/value/path_parser_unittest.cc \
  base/src/string/string_utils_unittest.cc \
  core/renderer/css/ng/parser/css_tokenizer_test.cc \
  core/renderer/css/ng/parser/css_parser_token_stream_test.cc \
  core/renderer/css/ng/parser/media_query_parser_test.cc \
  core/renderer/css/ng/parser/supports_condition_parser_test.cc \
  core/renderer/css/ng/parser/font_face_parser_test.cc \
  core/renderer/css/ng/selector/css_selector_parser_test.cc \
  core/template_bundle/lynxml/lynxml_parser_unittest.cc \
  "$OUT/test/obj"/*.o -lgtest -lgtest_main -pthread -o "$OUT/test/lynx_unittests"
