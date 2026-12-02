#pragma once
#include "battle.hpp"

void updateSpriteMask(const BattleSpriteView&,SpriteMask,bool entering,
                      void (*drawShape)(const BattleSpriteView&));
void releaseSpriteMasks();
void maskTextParent(lua_State*,int parentIndex,bool entering);
