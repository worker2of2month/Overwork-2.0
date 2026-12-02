#include "platform.hpp"
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdexcept>
#include <vector>
#else
#include <raylib.h>
#endif

const std::filesystem::path& applicationDirectory() {
    static const auto directory=[] {
#ifdef _WIN32
        std::vector<wchar_t> path(256);
        for(;;) {
            const DWORD count=GetModuleFileNameW(nullptr,path.data(),static_cast<DWORD>(path.size()));
            if(count==0) throw std::runtime_error("cannot locate the game executable");
            if(count<path.size()) return std::filesystem::path(std::wstring(path.data(),count)).parent_path();
            path.resize(path.size()*2);
        }
#else
        return std::filesystem::u8path(GetApplicationDirectory());
#endif
    }();
    return directory;
}
