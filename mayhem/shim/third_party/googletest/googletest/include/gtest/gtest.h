// Upstream tests include googletest from third_party/googletest, which
// `tools/hab sync` fetches (gitignored). mayhem/build.sh uses Debian's
// libgtest-dev instead; this forwards to it.
#include <gtest/gtest.h>
