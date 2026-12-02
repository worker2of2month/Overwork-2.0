#include "input.hpp"
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
namespace utpr::input {
void pollWindowsKeys(Buttons& buttons) {
    buttons.set(12,(GetAsyncKeyState(VK_CLEAR)&0x8000)!=0);
    buttons.set(315,(GetAsyncKeyState(VK_HELP)&0x8000)!=0);
    if(GetAsyncKeyState(VK_CANCEL)&0x8000) buttons.set(318);
}
}
#endif
