#include "screenshot.hpp"
#include "profile.hpp"
#include "settings.hpp"
#include "text_render.hpp"
#include <raylib.h>
#include <rlgl.h>
#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>
#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <ctime>
#include <fstream>

bool copyImageToClipboard(const unsigned char* rgba, int width, int height);

namespace fs = std::filesystem;
namespace {
GLFWkeyfun raylibKeys = nullptr;
bool requested = false;

struct Notice {
    std::string title, file;
    double until = 0;
    bool failed = false;
} notice;

void filterKeys(GLFWwindow* window, int key, int scancode, int action, int mods) {
    if (key == GLFW_KEY_F12) {
        // raylib would save its own screenshot000.png on F12, silently and over the last one.
        if (action == GLFW_PRESS) requested = true;
        return;
    }
    if (key == GLFW_KEY_PRINT_SCREEN && action == GLFW_PRESS) requested = true;
    if (raylibKeys) raylibKeys(window, key, scancode, action, mods);
}

std::string timeStamp() {
    std::time_t now = std::time(nullptr);
    std::tm local{};
#ifdef _WIN32
    localtime_s(&local, &now);
#else
    localtime_r(&now, &local);
#endif
    char text[32];
    std::strftime(text, sizeof text, "%Y-%m-%d %H-%M-%S", &local);
    return text;
}

bool writeFile(const fs::path& file, const unsigned char* data, int size) {
    std::error_code ec;
    fs::create_directories(file.parent_path(), ec);
    std::ofstream out(file, std::ios::binary);
    if (!out) return false;
    out.write(reinterpret_cast<const char*>(data), size);
    out.close();
    return bool(out);
}

void capture(bool clipboard) {
    // raylib batches draw calls until EndDrawing; draw them now so fades are in the picture.
    rlDrawRenderBatchActive();
    Image shot = LoadImageFromScreen();
    if (!shot.data) { notice = {uiText("Couldn't take a screenshot", "Не удалось сделать скриншот"), "", GetTime() + 3, true}; return; }
    // Keep the 4:3 game picture and drop the black bars around it in fullscreen.
    const float scale = std::min(shot.width / 640.f, shot.height / 480.f);
    if (scale > 0) {
        const float w = std::round(640 * scale), h = std::round(480 * scale);
        ImageCrop(&shot, {std::floor((shot.width - w) / 2), std::floor((shot.height - h) / 2), w, h});
    }
    ImageFormat(&shot, PIXELFORMAT_UNCOMPRESSED_R8G8B8A8);
    const bool copied = clipboard && copyImageToClipboard(static_cast<const unsigned char*>(shot.data), shot.width, shot.height);
    int size = 0;
    unsigned char* png = ExportImageToMemory(shot, ".png", &size);
    UnloadImage(shot);
    fs::path file;
    bool saved = false;
    if (png && size > 0) {
        const std::string stamp = timeStamp();
        file = freeScreenshotPath(screenshotFolder(), stamp);
        saved = writeFile(file, png, size);
        if (!saved) {
            // The game folder may be read-only; the profile always takes files.
            file = freeScreenshotPath(profileDirectory() / "Screenshots", stamp);
            saved = writeFile(file, png, size);
        }
    }
    if (png) MemFree(png);
    if (saved) {
        notice.title = copied ? uiText("Screenshot saved and copied", "Скриншот сохранён и скопирован")
                              : uiText("Screenshot saved", "Скриншот сохранён");
        notice.file = file.make_preferred().u8string();
        notice.failed = false;
    } else {
        notice.title = copied ? uiText("Screenshot copied, but not saved", "Скриншот скопирован, но не сохранён")
                              : uiText("Couldn't save the screenshot", "Не удалось сохранить скриншот");
        notice.file.clear();
        notice.failed = !copied;
    }
    notice.until = GetTime() + 3;
}

void drawNotice(lua_State* L) {
    if (notice.title.empty() || GetTime() > notice.until) return;
    const float zoom = std::max(1.f, std::min(GetScreenWidth() / 640.f, GetScreenHeight() / 480.f));
    const int pad = int(std::lround(6 * zoom));
    auto measure = [&](const std::string& text, int px) {
        return L ? measureCaptionFont(L, text.c_str(), px, "uidialog") : MeasureText(text.c_str(), px);
    };
    // A long path shrinks to fit across the window instead of running off its edge.
    const int room = GetScreenWidth() - 4 * pad;
    auto fit = [&](const std::string& text, int px) {
        const int width = text.empty() ? 0 : measure(text, px);
        return width > room ? std::max(8, px * room / width) : px;
    };
    const int size = fit(notice.title, int(std::lround(16 * zoom)));
    const int small = fit(notice.file, int(std::lround(14 * zoom)));
    auto draw = [&](const std::string& text, int x, int y, int px, Color color) {
        if (L) drawCaptionFont(L, text.c_str(), x, y, px, "uidialog", color);
        else DrawText(text.c_str(), x, y, px, color);
    };
    const int width = std::max(measure(notice.title, size), notice.file.empty() ? 0 : measure(notice.file, small)) + 2 * pad;
    const int height = size + (notice.file.empty() ? 0 : small + pad / 2) + 2 * pad;
    const int x = pad, y = GetScreenHeight() - height - pad;
    const float left = float(notice.until - GetTime());
    const float alpha = std::clamp(left / 0.4f, 0.f, 1.f);
    DrawRectangle(x, y, width, height, Fade(BLACK, 0.75f * alpha));
    draw(notice.title, x + pad, y + pad, size, Fade(notice.failed ? Color{255, 90, 90, 255} : Color{255, 209, 57, 255}, alpha));
    if (!notice.file.empty()) draw(notice.file, x + pad, y + pad + size + pad / 2, small, Fade(Color{200, 196, 190, 255}, alpha));
}
}

fs::path screenshotFolder() {
    if (const char* dir = std::getenv("UTPR_SCREENSHOT_DIR"); dir && *dir) return fs::u8path(dir);
    return fs::u8path(GetApplicationDirectory()) / "Screenshots";
}

fs::path freeScreenshotPath(const fs::path& folder, const std::string& stamp) {
    std::error_code ec;
    fs::path file = folder / ("Overwork " + stamp + ".png");
    for (int copy = 2; fs::exists(file, ec); ++copy)
        file = folder / ("Overwork " + stamp + " (" + std::to_string(copy) + ").png");
    return file;
}

void installScreenshotKeys() {
    if (!IsWindowReady()) return;
    // GetWindowHandle() is the native HWND on Windows; raylib's window owns the current context.
    GLFWwindow* window = glfwGetCurrentContext();
    if (!window) return;
    GLFWkeyfun previous = glfwSetKeyCallback(window, filterKeys);
    if (previous != filterKeys) raylibKeys = previous;
}

void screenshotOverlay(lua_State* L) {
    if (!IsWindowReady()) return;
    // Developer aid: UTPR_SCREENSHOT_FRAME=N takes a screenshot on the Nth drawn frame, as F12 would.
    static const int forcedFrame = [] {
        const char* value = std::getenv("UTPR_SCREENSHOT_FRAME");
        return value && *value ? std::atoi(value) : -1;
    }();
    static int frame = 0;
    const bool forced = forcedFrame >= 0 && frame++ == forcedFrame;
    if (requested || forced) {
        // The developer shot leaves the player's clipboard alone.
        capture(requested);
        requested = false;
    }
    drawNotice(L);
}
