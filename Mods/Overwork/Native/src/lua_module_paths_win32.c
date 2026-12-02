/* Lua 5.3's package.searchpath probes each candidate with fopen(name, "r").
 * The engine supplies UTF-8 paths, including when require runs inside a wave. */
#include <stdio.h>
#include <stdlib.h>
#include <windows.h>

static FILE *open_module_for_read(const char *filename) {
    int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, filename, -1, NULL, 0);
    if (!count) return NULL;
    wchar_t *path = malloc((size_t)count * sizeof(*path));
    if (!path) return NULL;
    FILE *file = NULL;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, filename, -1, path, count))
        file = _wfopen(path, L"r");
    free(path);
    return file;
}

#define fopen(filename, mode) open_module_for_read(filename)
#include "loadlib.c"
