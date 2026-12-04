#pragma once
#include <filesystem>
#include <functional>
#include <iomanip>
#include <optional>
#include <sstream>
#include <string>
#include <string_view>
struct lua_State;
struct Settings;

inline constexpr char overworldSaveKey[] = "UTPRmaster.Internal.OverworldSave.1";
inline constexpr char asgoreEpilogueSaveKey[] = "UTPRmaster.Internal.AsgoreEpilogue.1";
inline constexpr char practiceEpilogueSaveKey[] = "UTPRmaster.Internal.PracticeEpilogue.1";
std::optional<std::filesystem::file_time_type> savedWorldTime(const char* key);

struct SavePreview {
    std::string name="EMPTY", location="--";
    int level=0;
    double seconds=0;
    const char* russianLocation=nullptr;
    std::string timeLabel() const {
        const auto elapsed=static_cast<long long>(seconds);
        std::ostringstream clock;
        clock<<std::setfill('0');
        if(elapsed>=3600) clock<<elapsed/3600<<':'<<std::setw(2);
        clock<<elapsed/60%60<<':'<<std::setw(2)<<elapsed%60;
        return clock.str();
    }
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
std::optional<double> readPersistentNumber(const char* key);
void writeSpellingOption(bool enabled);
bool sceneSpellingMode(lua_State*);
bool refreshSpellingMode(lua_State*);
