#include "../src/settings.hpp"
#include "../src/profile.hpp"
#include "../src/travel.hpp"
#include <lua.hpp>

#include <fstream>
#include <cstdlib>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>

void registerPersistentGlobals(lua_State*);

namespace {
void require(bool condition, const char* reason) {
    if (!condition) throw std::runtime_error(reason);
}
bool equal(const Settings& a, const Settings& b) {
    return a.volume == b.volume && a.musicVolume == b.musicVolume && a.soundVolume == b.soundVolume
        && a.voiceVolume == b.voiceVolume && a.scale == b.scale && a.fullscreen == b.fullscreen && a.wasd == b.wasd
        && a.screenShake == b.screenShake && a.showFps == b.showFps && a.muteUnfocused == b.muteUnfocused
        && a.language == b.language;
}
}

int main(int argc, char** argv) {
    try {
        require(argc == 2, "expected test phase");
        const char* profile=std::getenv("UTPR_SAVE_DIR");
        require(profile && *profile, "settings test requires an isolated profile");
        Settings chosen;
        chosen.volume = 37; chosen.musicVolume = 41; chosen.soundVolume = 0; chosen.voiceVolume = 99;
        chosen.fullscreen = true; chosen.wasd = false; chosen.scale = 2;
        chosen.screenShake = false; chosen.showFps = true; chosen.muteUnfocused = true;
        chosen.language = Language::Russian;
        std::unique_ptr<lua_State, decltype(&lua_close)> vm(luaL_newstate(), lua_close);
        registerPersistentGlobals(vm.get());
        auto save = [&](const char* payload) {
            lua_getglobal(vm.get(), "SetAlMightyGlobal");
            lua_pushstring(vm.get(), overworldSaveKey);
            lua_pushstring(vm.get(), payload);
            require(lua_pcall(vm.get(), 2, 0, 0) == LUA_OK, "writing save");
        };
        std::string phase = argv[1];
        if (phase == "write") {
            require(equal(loadSettings(), Settings{}) && loadSettings().language == Language::English && !hasOverworldSave(), "new profile");
            require(!readSpellingOption().has_value() && !sceneSpellingMode(vm.get()), "locked spelling option");
            lua_getglobal(vm.get(),"SetAlMightyGlobal");
            lua_pushliteral(vm.get(),"CrateYourFrisk");lua_pushboolean(vm.get(),1);
            require(lua_pcall(vm.get(),2,0,0)==LUA_OK, "unlock spelling option");
            require(refreshSpellingMode(vm.get()) && sceneSpellingMode(vm.get()), "load unlocked mode");
            lua_getglobal(vm.get(),"SetRealGlobal");
            lua_pushliteral(vm.get(),"CharacterSelected");lua_pushboolean(vm.get(),1);
            require(lua_pcall(vm.get(),2,0,0)==LUA_OK,"store current game's selection");
            clearRealGlobals();
            lua_getglobal(vm.get(),"GetRealGlobal");lua_pushliteral(vm.get(),"CharacterSelected");
            require(lua_pcall(vm.get(),1,1,0)==LUA_OK && lua_isnil(vm.get(),-1),"a new game retained the previous selection");
            lua_pop(vm.get(),1);
            require(readSpellingOption()==true,"a new game lost the profile unlock");
            writeSpellingOption(false);
            require(refreshSpellingMode(vm.get()) && !sceneSpellingMode(vm.get()), "turn off unlocked mode");
            saveSettings(Settings{});
            saveSettings(chosen);
            save("UTPR1\n\"example\" 0 0 2 \"\"\n1 0 0 20 20 \"Frisk\" \"Stick\" \"Bandage\"\n0\n0\nend\n");
        } else if (phase == "read") {
            require(equal(loadSettings(), chosen), "settings lost on restart");
            require(readSpellingOption()==false && !sceneSpellingMode(vm.get()), "disabled option stays unlocked after restart");
            applySettings(loadSettings());
            require(equal(activeSettings(), chosen), "headless application");
            require(hasOverworldSave(), "missing stored save");
            auto L=vm.get();
            luaL_openlibs(L);
            auto run=[&](const char* script) {
                if(luaL_dostring(L,script)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
            };
            run("SetRealGlobal('session',42); SetAlMightyGlobal('persistent', 'abc'); "
                "SetAlMightyGlobal(string.rep('a',125),true)");
            clearRealGlobals();
            run("assert(GetRealGlobal('session')==nil and GetAlMightyGlobal('persistent')=='abc'); "
                "SetRealGlobal('session',8)");
            const auto unrelated=profileDirectory()/"globals"/"notes.value";
            writeProfileFile(unrelated,"keep");
            clearAlMightyGlobals(chosen);
            run("assert(GetAlMightyGlobal('persistent')==nil and GetAlMightyGlobal(string.rep('a',125))==nil); "
                "assert(GetRealGlobal('session')==8 and GetAlMightyGlobal('CYFSafeMode')==false); "
                "assert(GetAlMightyGlobal('CYFWindowScale')==2 and GetAlMightyGlobal('CYFRetroMode')==false)");
            require(hasOverworldSave() && std::filesystem::exists(unrelated), "global reset removed other files");
            eraseOverworldSave();
            eraseOverworldSave();
            require(!hasOverworldSave() && readSpellingOption()==false && equal(loadSettings(),chosen),
                    "save deletion damaged settings");
            run("assert(GetAlMightyGlobal('CYFWindowScale')==2 and GetRealGlobal('session')==8)");
            save("UTPR1\ntruncated");
            require(!hasOverworldSave(), "truncated save");
            writeProfileFile(profileDirectory()/"settings.ini",
                "UTPRmaster settings 1\nvolume=37\nfullscreen=1\nwasd=0\nscale=2\nsafeMode=1\ndiscordVisibility=2\n");
            chosen.musicVolume = chosen.soundVolume = chosen.voiceVolume = 100;
            chosen.screenShake = true; chosen.showFps = false; chosen.muteUnfocused = false;
            chosen.language = Language::English;
            require(equal(loadSettings(), chosen), "previous settings version lost during migration");
            for (const auto& invalid : {"", "UTPRmaster settings 1\nvolume=91\n",
                 "UTPRmaster settings 1\nvolume=bad\nfullscreen=1\nwasd=0\nscale=2\nsafeMode=0\n",
                 "UTPRmaster settings 1\nvolume=90\nfullscreen=1\nwasd=0\nscale=99\nsafeMode=0\n",
                 "UTPRmaster settings 1\nvolume=90\nfullscreen=1\nwasd=0\nscale=2\nmusicVolume=101\n",
                 "UTPRmaster settings 1\nvolume=90\nfullscreen=1\nwasd=0\nscale=2\nsafeMode=3\n"}) {
                writeProfileFile(profileDirectory()/"settings.ini", invalid);
                require(equal(loadSettings(), Settings{}), "malformed settings accepted");
            }
        } else throw std::runtime_error("unexpected test phase");
    } catch (const std::exception& e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
