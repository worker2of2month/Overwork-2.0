#pragma once
struct lua_State;
void prepareEncounter(lua_State*);
bool beforeBattleDeath(lua_State*,bool& escaped);
void startEncounter(lua_State*);
void stepEncounter(lua_State*,double);
void drawEncounter(lua_State*);
bool encounterDone(lua_State*);
void reviveBattlePlayer(lua_State*);
bool encounterPaused(lua_State*);
int encounterPlayerCommand(lua_State*,const char*);
