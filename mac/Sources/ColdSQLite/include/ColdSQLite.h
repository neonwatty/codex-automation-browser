#pragma once
#include <sqlite3.h>

// Opens only a read-only main file. The caller closes even a failed handle.
int bonsai_open_threads(const char *path, sqlite3 **db);
