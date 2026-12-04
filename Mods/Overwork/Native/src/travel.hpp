#pragma once
#include <filesystem>
#include <functional>
#include <optional>
#include <string>
#include <vector>
struct lua_State;
struct Traveler {
    int level=1, exp=0, gold=0, defense=10;
    double hp=20, maxhp=20, playSeconds=0;
    std::string name,weapon,armor;
    std::vector<std::string> items;
    std::optional<std::vector<std::string>> box;
};
Traveler readWorldPlayer(lua_State*);
void writeWorldPlayer(lua_State*,const Traveler&);
void restoreLegacyWorldBox(lua_State*);
void advanceOverworldTime(lua_State*,double);
void enterWithPlayer(lua_State*,const Traveler&);
void leaveWithPlayer(lua_State*,Traveler&);
int stopOverworldEvent(lua_State*);
bool isParallelOverworldPage(lua_State*);
void returnToOverworld(lua_State*);
void returnFromShop(lua_State*,const char*,double,double,int);
void beginShopEntry(lua_State*);
bool advanceSceneFade(lua_State*,bool toBlack,double elapsed);
void beginSceneFade(lua_State*,bool toBlack);
float sceneFadeOpacity(lua_State*);
std::string overworldMapMod(const char*);
std::filesystem::path overworldModRoot(const std::filesystem::path& defaults,const std::string& mod);
void pushRealGlobals(lua_State*);
void clearRealGlobals();
std::function<void()> suspendRealGlobals();
bool consumeRealGlobal(const char* key);
void setRealGlobal(const char* key,bool);
void setRealGlobal(const char* key,double);
void setRealGlobal(const char* key,const std::string&);
void recordBattleOrigin(lua_State*,const std::string& mod);
void restoreRealGlobals(lua_State*,int index);
void loadOverworldSave(lua_State*);
void finishOverworldDeath(lua_State*);
void startAsgoreEpilogue(lua_State*,bool storeProgress);
void loadAsgoreEpilogue(lua_State*,bool storeProgress);
void saveAsgoreEpilogueOnExit(lua_State*);
void setWorldTextHealth(lua_State*,double);

bool takeRandomOverworldBattle(lua_State*);
enum class BattleEntry { normal, fast, instant };
bool advanceBattleEntry(lua_State*,BattleEntry,double elapsed);
