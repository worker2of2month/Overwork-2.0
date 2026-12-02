#include "settings.hpp"
#include "profile.hpp"
#include <raylib.h>

#include <algorithm>
#include <array>
#include <charconv>
#include <fstream>
#include <sstream>
#include <string>

namespace {
Settings current;
constexpr std::string_view signature = "UTPRmaster settings 1";
struct Field { std::string_view name; int min, max; };
constexpr std::array<Field, 7> fields{{
    {"volume", 0, 100}, {"fullscreen", 0, 1}, {"wasd", 0, 1}, {"scale", 1, 3}, {"safeMode", 0, 1},
    {"discordVisibility",0,2}, {"language",0,1}
}};

Settings normalized(Settings value) {
    value.volume = std::clamp(value.volume, 0, 100);
    value.scale = std::clamp(value.scale, 1, 3);
    value.discordVisibility=std::clamp(value.discordVisibility,0,2);
    return value;
}

bool nextLine(std::istream& input, std::string& line) {
    if (!std::getline(input, line)) return false;
    if (!line.empty() && line.back() == '\r') line.pop_back();
    return true;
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
    std::array<int, fields.size()> values{};
    std::array<bool, fields.size()> seen{};
    while (nextLine(file, line)) {
        auto sep = line.find('=');
        if (sep == std::string::npos) return {};
        auto key = std::string_view(line).substr(0, sep);
        auto it = std::find_if(fields.begin(), fields.end(), [&](const Field& f){ return f.name == key; });
        if (it == fields.end()) return {};
        size_t index = static_cast<size_t>(it - fields.begin());
        int value = 0;
        const char* end = line.data() + line.size();
        auto parsed = std::from_chars(line.data() + sep + 1, end, value);
        if (seen[index] || parsed.ec != std::errc{} || parsed.ptr != end || value < it->min || value > it->max)
            return {};
        values[index] = value;
        seen[index] = true;
    }
    // Existing version 1 profiles contain only the first five fields.
    if (file.bad() || std::find(seen.begin(), seen.begin()+5, false) != seen.begin()+5) return {};
    return {values[0], bool(values[1]), bool(values[2]), values[3], bool(values[4]), values[5], static_cast<Language>(values[6])};
}

void saveSettings(const Settings& settings) {
    const Settings s = normalized(settings);
    std::ostringstream data;
    data << signature << '\n' << "volume=" << s.volume << '\n' << "fullscreen=" << s.fullscreen
         << '\n' << "wasd=" << s.wasd << '\n' << "scale=" << s.scale << '\n' << "safeMode=" << s.safeMode
         << '\n' << "discordVisibility=" << s.discordVisibility << '\n' << "language=" << static_cast<int>(s.language) << '\n';
    writeProfileFile(profileDirectory()/"settings.ini", data.str());
}

bool gameFullscreen() {
    return IsWindowReady() && IsWindowState(FLAG_BORDERLESS_WINDOWED_MODE);
}

void setGameFullscreen(bool enabled) {
    if (!IsWindowReady() || gameFullscreen() == enabled) return;
    ToggleBorderlessWindowed();
    // raylib raises borderless windows above ordinary desktop windows by default.
    if (enabled) ClearWindowState(FLAG_WINDOW_TOPMOST);
}

void applySettings(const Settings& settings) {
    current = normalized(settings);
    if (IsAudioDeviceReady()) SetMasterVolume(current.volume / 100.f);
    if (!IsWindowReady()) return;
    setGameFullscreen(current.fullscreen);
    if (!current.fullscreen) {
        int width = 640 * current.scale, height = 480 * current.scale;
        if (GetScreenWidth() != width || GetScreenHeight() != height) SetWindowSize(width, height);
    }
}

const char* uiText(const char* english, const char* russian) {
    return current.language == Language::Russian ? russian : english;
}

const Settings& activeSettings() { return current; }
