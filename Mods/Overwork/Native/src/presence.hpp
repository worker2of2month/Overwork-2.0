#pragma once
#include <string>

struct lua_State;
void registerDiscord(lua_State*);
void openDiscord(const char* applicationId);
void closeDiscord();
void setPresenceScene(std::string name,std::string details,bool timed);
void tickDiscord(int visibility=0);
