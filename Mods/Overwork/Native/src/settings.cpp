#include "settings.hpp"
#include "profile.hpp"
#include <raylib.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <charconv>
#include <fstream>
#include <sstream>
#include <string>

namespace {
Settings current;
std::atomic<float> categoryGains[3]{{1.f}, {1.f}, {1.f}};
constexpr std::string_view signature = "UTPRmaster settings 1";

struct Field {
    std::string_view name;
    int min, max;
    bool required;
    int (*get)(const Settings&);
    void (*set)(Settings&, int);
};
constexpr std::array<Field, 11> fields{{
    {"volume", 0, 100, true, [](const Settings& s) { return s.volume; }, [](Settings& s, int v) { s.volume = v; }},
    {"musicVolume", 0, 100, false, [](const Settings& s) { return s.musicVolume; }, [](Settings& s, int v) { s.musicVolume = v; }},
    {"soundVolume", 0, 100, false, [](const Settings& s) { return s.soundVolume; }, [](Settings& s, int v) { s.soundVolume = v; }},
    {"voiceVolume", 0, 100, false, [](const Settings& s) { return s.voiceVolume; }, [](Settings& s, int v) { s.voiceVolume = v; }},
    {"fullscreen", 0, 1, true, [](const Settings& s) { return int(s.fullscreen); }, [](Settings& s, int v) { s.fullscreen = v; }},
    {"wasd", 0, 1, true, [](const Settings& s) { return int(s.wasd); }, [](Settings& s, int v) { s.wasd = v; }},
    {"scale", 1, 3, true, [](const Settings& s) { return s.scale; }, [](Settings& s, int v) { s.scale = v; }},
    {"screenShake", 0, 1, false, [](const Settings& s) { return int(s.screenShake); }, [](Settings& s, int v) { s.screenShake = v; }},
    {"showFps", 0, 1, false, [](const Settings& s) { return int(s.showFps); }, [](Settings& s, int v) { s.showFps = v; }},
    {"muteUnfocused", 0, 1, false, [](const Settings& s) { return int(s.muteUnfocused); }, [](Settings& s, int v) { s.muteUnfocused = v; }},
    {"language", 0, 1, false, [](const Settings& s) { return int(s.language); }, [](Settings& s, int v) { s.language = static_cast<Language>(v); }},
}};
// Options removed from the menu; older profiles still contain them.
struct Retired { std::string_view name; int min, max; };
constexpr std::array<Retired, 2> retired{{{"safeMode", 0, 1}, {"discordVisibility", 0, 2}}};

Settings normalized(Settings value) {
    for (const auto& field : fields) field.set(value, std::clamp(field.get(value), field.min, field.max));
    return value;
}

bool nextLine(std::istream& input, std::string& line) {
    if (!std::getline(input, line)) return false;
    if (!line.empty() && line.back() == '\r') line.pop_back();
    return true;
}

bool parseValue(const std::string& line, size_t sep, int min, int max, int& value) {
    const char* end = line.data() + line.size();
    auto parsed = std::from_chars(line.data() + sep + 1, end, value);
    return parsed.ec == std::errc{} && parsed.ptr == end && value >= min && value <= max;
}
}

Settings loadSettings() {
    std::ifstream file(profileDirectory()/"settings.ini", std::ios::binary | std::ios::ate);
    if (!file) return {};
    const auto size = file.tellg();
    if (size < 0 || size > 4096) return {};
    file.seekg(0);
    std::string line;
    if (!nextLine(file, line) || line != signature) return {};
    Settings result;
    std::array<bool, fields.size()> seen{};
    std::array<bool, retired.size()> seenRetired{};
    while (nextLine(file, line)) {
        auto sep = line.find('=');
        if (sep == std::string::npos) return {};
        auto key = std::string_view(line).substr(0, sep);
        int value = 0;
        auto it = std::find_if(fields.begin(), fields.end(), [&](const Field& f) { return f.name == key; });
        if (it != fields.end()) {
            size_t index = static_cast<size_t>(it - fields.begin());
            if (seen[index] || !parseValue(line, sep, it->min, it->max, value)) return {};
            it->set(result, value);
            seen[index] = true;
            continue;
        }
        auto old = std::find_if(retired.begin(), retired.end(), [&](const Retired& r) { return r.name == key; });
        if (old == retired.end()) return {};
        size_t index = static_cast<size_t>(old - retired.begin());
        if (seenRetired[index] || !parseValue(line, sep, old->min, old->max, value)) return {};
        seenRetired[index] = true;
    }
    if (file.bad()) return {};
    for (size_t i = 0; i < fields.size(); ++i)
        if (fields[i].required && !seen[i]) return {};
    return result;
}

void saveSettings(const Settings& settings) {
    const Settings s = normalized(settings);
    std::ostringstream data;
    data << signature << '\n';
    for (const auto& field : fields) data << field.name << '=' << field.get(s) << '\n';
    writeProfileFile(profileDirectory()/"settings.ini", data.str());
}

bool gameFullscreen() {
    return IsWindowReady() && IsWindowState(FLAG_BORDERLESS_WINDOWED_MODE);
}

void setGameFullscreen(bool enabled) {
    if (!IsWindowReady() || gameFullscreen() == enabled) return;
    ToggleBorderlessWindowed();
    if (!enabled) return;
    // raylib raises borderless windows above ordinary desktop windows by default.
    ClearWindowState(FLAG_WINDOW_TOPMOST);
    // Windows graphics drivers treat a borderless OpenGL window that exactly covers the
    // monitor as exclusive fullscreen: Alt+Tab blinks black, notifications and the
    // snipping overlay can't appear over the game, and screenshots come out black.
    // One extra row below the screen keeps it an ordinary window; the taskbar still hides.
    const int monitor = GetCurrentMonitor();
    SetWindowSize(GetMonitorWidth(monitor), GetMonitorHeight(monitor) + 1);
}

void updateMasterVolume() {
    if (!IsAudioDeviceReady()) return;
    const bool muted = current.muteUnfocused && IsWindowReady() && !IsWindowFocused();
    SetMasterVolume(muted ? 0.f : current.volume / 100.f);
}

void applySettings(const Settings& settings) {
    current = normalized(settings);
    categoryGains[size_t(AudioCategory::music)] = current.musicVolume / 100.f;
    categoryGains[size_t(AudioCategory::sound)] = current.soundVolume / 100.f;
    categoryGains[size_t(AudioCategory::voice)] = current.voiceVolume / 100.f;
    updateMasterVolume();
    if (!IsWindowReady()) return;
    setGameFullscreen(current.fullscreen);
    if (!current.fullscreen) {
        int width = 640 * current.scale, height = 480 * current.scale;
        if (GetScreenWidth() != width || GetScreenHeight() != height) SetWindowSize(width, height);
    }
}

float categoryVolume(AudioCategory category) {
    return categoryGains[size_t(category)];
}

void drawSettingsOverlay() {
    if (!current.showFps || !IsWindowReady()) return;
    const std::string text = std::to_string(GetFPS()) + " FPS";
    const int width = MeasureText(text.c_str(), 20);
    DrawRectangle(4, 4, width + 12, 26, Color{0, 0, 0, 160});
    DrawText(text.c_str(), 10, 7, 20, Color{255, 209, 57, 255});
}

const char* uiText(const char* english, const char* russian) {
    return current.language == Language::Russian ? russian : english;
}

const Settings& activeSettings() { return current; }
