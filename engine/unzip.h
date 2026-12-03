#pragma once
#include <stddef.h>
// Returns number of extracted files, or -1 with a message in err.
int rp_import(const char *path, const char *abi, const char *datadir, char *err, size_t errlen);
