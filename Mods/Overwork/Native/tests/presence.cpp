#include "../src/presence.hpp"
#include <discord_rpc.h>
#include <lua.hpp>
#include <ctime>
#include <iostream>
#include <stdexcept>
#include <string>

namespace {
int sessions=0,updates=0,clears=0,callbacks=0;
std::string top,bottom;
int64_t startTime=0,endTime=0;
void require(bool value,const char* reason) {
    if(!value) throw std::runtime_error(reason);
}
}

void Discord_Initialize(const char* id,DiscordEventHandlers*,int autoRegister,const char*) {
    require(std::string(id)=="123" && autoRegister==0,"unexpected client registration");
    ++sessions;
}
void Discord_RunCallbacks() {++callbacks;}
void Discord_ClearPresence() {++clears;}
void Discord_Shutdown() {--sessions;}
void Discord_UpdatePresence(const DiscordRichPresence* p) {
    ++updates;
    top=p->details?p->details:"";
    bottom=p->state?p->state:"";
    startTime=p->startTimestamp;
    endTime=p->endTimestamp;
}

int main() {
    lua_State* L=luaL_newstate();
    luaL_openlibs(L);
    registerDiscord(L);
    auto run=[&](const char* code) {
        if(luaL_dostring(L,code)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    };
    try {
        openDiscord(nullptr);
        openDiscord("bad-id");
        run("Discord.SetName('offline')");
        tickDiscord(0);
        require(sessions==0 && updates==0 && callbacks==0,"offline transport");
        openDiscord("123");
        setPresenceScene("Playing Mod: Example","Encounter",true);
        tickDiscord(0);
        require(sessions==1 && updates==1 && top=="Playing Mod: Example" && bottom=="Encounter" && startTime>0,"scene defaults");
        const auto sceneStart=startTime;
        const auto before=std::time(nullptr);
        run("Discord.SetName('A'); Discord.SetDetails('details'); Discord.SetTime(20,true)");
        tickDiscord(0);
        require(updates==2 && top=="A " && bottom=="details" && startTime==0
                && endTime>=before+20 && endTime<=std::time(nullptr)+20,"custom activity");
        run("Discord.ClearName(true); Discord.ClearDetails(true); Discord.ClearTime(true)");
        tickDiscord(0);
        require(top=="Playing Mod: Example" && bottom=="Encounter" && startTime==sceneStart && endTime==0,"restore defaults");
        tickDiscord(1);
        require(top.empty() && bottom.empty() && startTime==0,"game-only mode");
        tickDiscord(2);
        const auto hiddenUpdates=updates;
        run("Discord.SetName('private'); Discord.SetDetails('private'); Discord.SetTime(12)");
        tickDiscord(2);
        require(clears==1 && updates==hiddenUpdates,"hidden update leaked");
        tickDiscord(0);
        require(top=="private" && startTime>0 && endTime==0,"restore visible activity");
        run("Discord.ClearName(); Discord.ClearDetails(); Discord.ClearTime(); assert(not pcall(Discord.SetName,nil))");
        tickDiscord(0);
        require(top.empty() && bottom.empty() && startTime==0 && endTime==0,"clear fields");
        closeDiscord();
        require(sessions==0 && clears==2,"closing transport");
    } catch(const std::exception& error) {
        std::cerr<<error.what()<<'\n';
        lua_close(L);
        return 1;
    }
    lua_close(L);
}
