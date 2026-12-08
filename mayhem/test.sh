#!/usr/bin/env bash
#
# mayhem/test.sh — RUN this repo's OWN functional test suite (already built by mayhem/build.sh).
# exit 0 = pass. EDIT per repo. PATCH-grade oracle: after an agent patches the source, the grader
# rebuilds (build.sh) then runs this. DELETE this file if the repo has no meaningful tests.
#
# IMPORTANT:
#  * Must assert BEHAVIOR/OUTPUT, not just exit status. The oracle has to check asserted values /
#    golden-output diffs / known-answer results — so a PATCH that "fixes" a bug by making the program
#    exit(0) (or any no-op) FAILS here. Running inputs and checking only "exit 0 / didn't crash" is
#    NOT a functional test (it's trivially reward-hackable) — use the project's real assertion suite.
#  * Do NOT build here — mayhem/build.sh already compiled the test suite (with the project's normal
#    flags). This script only RUNS the pre-built tests and reports counts. If the test runner is
#    missing, that's a build.sh bug — fail loudly rather than silently rebuilding.
#  * REQUIRED OUTPUT — a CTRF (https://ctrf.io) summary so Mayhem/the PATCH grader reads the counts:
#      - writes a CTRF JSON report to ${CTRF_REPORT:-$SRC/ctrf-report.json}, and
#      - prints a one-line `CTRF {...}` marker to stdout (same JSON, compact).
#    Only `results.summary` (with tests/passed/failed/pending/skipped/other) is required.
#    Use the emit_ctrf helper below; it computes tests = passed+failed+skipped and sets the exit
#    code (0 iff failed==0). Map your framework's output to passed/failed/skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"   # build parallelism; env-overridable, falls back to nproc (use -j"$MAYHEM_JOBS")
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

# Upstream's gtest unit tests for the fuzzed code (clay/fml/base64_unittests.cc, core/renderer/css/ng parser + selector tests, lynxml_parser_unittest.cc,
# base/src/value/path_parser_unittest.cc, base/src/string/string_utils_unittest.cc), built by
# mayhem/build.sh with normal flags. They assert decoded bytes, parsed path segments and
# converted strings against known values.
BIN="$SRC/mayhem/out/test/lynx_unittests"
if [ ! -x "$BIN" ]; then
  echo "missing $BIN — mayhem/build.sh did not build the unit tests" >&2
  emit_ctrf gtest 0 1 0
  exit 1
fi
XML="${TMPDIR:-/tmp}/lynx_unittests.$$.xml"
rm -f "$XML"
"$BIN" --gtest_output="xml:$XML"
rc=$?
if [ ! -s "$XML" ]; then
  echo "unit tests produced no report (exit $rc)" >&2
  emit_ctrf gtest 0 1 0
  exit 1
fi
tests=$(grep -o '<testsuites [^>]*' "$XML" | grep -o ' tests="[0-9]*"' | grep -o '[0-9]*')
failures=$(grep -o '<testsuites [^>]*' "$XML" | grep -o ' failures="[0-9]*"' | grep -o '[0-9]*')
errors=$(grep -o '<testsuites [^>]*' "$XML" | grep -o ' errors="[0-9]*"' | grep -o '[0-9]*')
disabled=$(grep -o '<testsuites [^>]*' "$XML" | grep -o ' disabled="[0-9]*"' | grep -o '[0-9]*')
skipped=$(grep -c '<skipped' "$XML" || true)
rm -f "$XML"
failed=$(( ${failures:-0} + ${errors:-0} ))
passed=$(( ${tests:-0} - failed - ${skipped:-0} - ${disabled:-0} ))
[ "$rc" -ne 0 ] && [ "$failed" -eq 0 ] && failed=1
[ "${tests:-0}" -gt 0 ] || failed=1
emit_ctrf gtest "$passed" "$failed" "$(( ${skipped:-0} + ${disabled:-0} ))"
