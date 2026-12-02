/* Keep the Lua 5.3 tokenizer and allow UTF-8 bytes in script identifiers.
 * Using the original bytes preserves keys seen by _G, load() and mod libraries. */
#define LUA_CORE
#include "lprefix.h"
#include "lctype.h"

static int identifier_start(int c) { return c >= 128 || lislalpha(c); }
static int identifier_continue(int c) { return c >= 128 || lislalnum(c); }
#undef lislalpha
#undef lislalnum
#define lislalpha(c) identifier_start(c)
#define lislalnum(c) identifier_continue(c)
#include "llex.c"
