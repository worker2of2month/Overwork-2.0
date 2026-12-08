// Copies a picture to the Windows clipboard. Kept apart from raylib.h, whose names clash with windows.h.
#include <cstdint>
#include <cstring>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

bool copyImageToClipboard(const unsigned char* rgba, int width, int height) {
    if (!rgba || width <= 0 || height <= 0) return false;
    const size_t row = size_t(width) * 4, pixels = row * size_t(height);
    HGLOBAL memory = GlobalAlloc(GMEM_MOVEABLE, sizeof(BITMAPINFOHEADER) + pixels);
    if (!memory) return false;
    auto* header = static_cast<BITMAPINFOHEADER*>(GlobalLock(memory));
    if (!header) { GlobalFree(memory); return false; }
    std::memset(header, 0, sizeof *header);
    header->biSize = sizeof *header;
    header->biWidth = width;
    header->biHeight = height;  // bottom-up rows
    header->biPlanes = 1;
    header->biBitCount = 32;
    header->biCompression = BI_RGB;
    header->biSizeImage = DWORD(pixels);
    auto* out = reinterpret_cast<unsigned char*>(header + 1);
    for (int y = 0; y < height; ++y) {
        const unsigned char* src = rgba + row * size_t(height - 1 - y);
        unsigned char* dst = out + row * size_t(y);
        for (int x = 0; x < width; ++x, src += 4, dst += 4) {
            dst[0] = src[2]; dst[1] = src[1]; dst[2] = src[0]; dst[3] = 0;
        }
    }
    GlobalUnlock(memory);
    if (!OpenClipboard(nullptr)) { GlobalFree(memory); return false; }
    EmptyClipboard();
    const bool copied = SetClipboardData(CF_DIB, memory) != nullptr;
    CloseClipboard();
    if (!copied) GlobalFree(memory);
    return copied;
}
#else
bool copyImageToClipboard(const unsigned char*, int, int) { return false; }
#endif
