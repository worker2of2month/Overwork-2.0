#pragma once
#include <filesystem>
#include <functional>
#include <optional>
#include <string>
#include <string_view>
struct lua_State;
struct Settings;

inline constexpr char overworldSaveKey[] = "UTPRmaster.Internal.OverworldSave.1";

struct SavePreview {
    std::string name="EMPTY", location="--";
    int level=0;
    double seconds=0;
    const char* russianLocation=nullptr;
    const char* locationLabel(bool russian) const {
        return russian && russianLocation ? russianLocation : location.c_str();
    }
};
SavePreview readTitleSlot();
void renameTitleSlot(const std::string& previousName,const std::string& name);
std::string readOverworldPayload();
void editOverworldPayload(const std::function<void(std::string&)>& edit);
void eraseOverworldSave();
void clearAlMightyGlobals(const Settings&);

std::filesystem::path profileDirectory();
void writeProfileFile(const std::filesystem::path& path, std::string_view bytes);
std::optional<bool> readSpellingOption();
void writeSpellingOption(bool enabled);
bool sceneSpellingMode(lua_State*);
bool refreshSpellingMode(lua_State*);
