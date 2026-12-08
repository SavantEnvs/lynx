// Stand-in for Chromium's //build/build_config.h, which upstream's `tools/hab sync`
// fetches into the gitignored /build directory. mayhem/build.sh compiles the
// harnessed sources directly (no hab/GN), so only the Linux x86_64 macros
// these sources test are defined here.
#ifndef MAYHEM_SHIM_BUILD_BUILD_CONFIG_H_
#define MAYHEM_SHIM_BUILD_BUILD_CONFIG_H_
#if !defined(OS_LINUX)
#define OS_LINUX 1
#endif
#if !defined(OS_POSIX)
#define OS_POSIX 1
#endif
#define COMPILER_GCC 1
#define ARCH_CPU_X86_FAMILY 1
#define ARCH_CPU_X86_64 1
#define ARCH_CPU_64_BITS 1
#define ARCH_CPU_LITTLE_ENDIAN 1
#endif
