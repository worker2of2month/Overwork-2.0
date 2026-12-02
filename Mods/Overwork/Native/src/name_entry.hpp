#pragma once
#include "launcher.hpp"
#include <raylib.h>
struct lua_State;

void drawPlayerName(lua_State*,const std::string&,float x,int y,float scale,const Vector2* offsets=nullptr);
LaunchChoice enterPlayerName(lua_State*,Music menuMusic,const std::filesystem::path& defaults,bool alternate,
                             const std::string* previousName=nullptr);
