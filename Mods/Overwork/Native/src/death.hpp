#pragma once
#include <optional>
#include <string>
#include <vector>
struct lua_State;

void startDeathScreen(lua_State*, double soulX, double soulY);
void startOverworldDeathScreen(lua_State*, double soulX, double soulY, const std::string& playerName,
                              std::optional<std::vector<std::string>> pages, const std::string& music);
bool deathScreenActive(lua_State*);
bool finishBattleRevival(lua_State*);
bool stepDeathScreen(lua_State*, double dt);
void advanceRevivalFade(lua_State*,double dt);
float revivalFadeOpacity(lua_State*);
struct BattleSpriteView;
void drawDeathScreen(lua_State*,void (*drawSprite)(const BattleSpriteView&));
