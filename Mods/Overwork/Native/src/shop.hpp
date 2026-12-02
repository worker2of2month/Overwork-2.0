#pragma once
#include <string>
struct lua_State;
struct ShopReturn { std::string map; double x=0,y=0; int direction=2; };
void prepareShop(lua_State*);
void startShop(lua_State*);
void stepShop(lua_State*,double);
void drawShop(lua_State*);
bool shopDone(lua_State*);
const ShopReturn& shopDestination(lua_State*);
