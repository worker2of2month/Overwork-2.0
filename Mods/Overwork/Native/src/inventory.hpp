#pragma once
#include <string>
#include <vector>
struct lua_State;
void registerBattleInventory(lua_State*);
const std::string& battleEquipped(lua_State*,bool weapon);
int battleEquipmentStat(lua_State*,bool weapon);
std::vector<std::string> battleItemNames(lua_State*);
void clearCustomBattleItems(lua_State*);
struct Traveler;
void restoreBattleBag(lua_State*,const Traveler&);
