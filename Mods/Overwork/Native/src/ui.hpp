#pragma once
#include <string>
#include <vector>
struct lua_State;
void registerBattleUI(lua_State*);
void updateBattleSpelling(lua_State*);
void stepBattleUI(lua_State*,double,bool frozen);
int createStrikeBar(lua_State*,int parent,double x,double bottom,double width,double from,double to);
void syncBattleSelection(lua_State*,int button,bool onButton);
std::vector<std::string> battleActionNames(lua_State*);
bool activateCustomBattleButton(lua_State*,int button);
bool battleButtonEnabled(lua_State*,int button);
int clickedBattleButton(lua_State*);
