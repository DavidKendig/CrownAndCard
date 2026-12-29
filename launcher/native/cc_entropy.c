// SPDX-License-Identifier: AGPL-3.0-or-later
// HashLink bridge to the Windows system random number generator.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>

static int fill(unsigned char *bytes, int length)
{
    if (length <= 0 || !bytes) return 0;
    return BCRYPT_SUCCESS(BCryptGenRandom(NULL, bytes, (ULONG)length, BCRYPT_USE_SYSTEM_PREFERRED_RNG));
}

// HashLink 1.16's DEFINE_PRIM(_I32, fill, _BYTES _I32) entry point. The
// redistributable runtime has no SDK headers. No managed objects cross here.
__declspec(dllexport) void *hlp_fill(const char **signature)
{
    *signature = "PBi_i";
    return (void *)fill;
}
