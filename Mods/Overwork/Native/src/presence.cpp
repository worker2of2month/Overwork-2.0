#include "presence.hpp"
#include <discord_rpc.h>
#include <lua.hpp>
#include <ctime>
#include <cstdint>
#include <cstring>
#include <utility>

namespace {
struct Activity {
    std::string name,details;
    std::int64_t start=0,end=0;
};
Activity current,initial;
bool connected=false,dirty=true;
int lastVisibility=-1;
std::int64_t now() {
    return std::time(nullptr);
}
std::string rpcText(const char* value) {
    std::string text=value;
    if(text.size()==1) text+=' ';
    if(text.size()>128) {
        size_t end=128;
        while(end && (static_cast<unsigned char>(text[end])&0xc0)==0x80) --end;
        text.resize(end);
    }
    return text;
}
bool optionalFlag(lua_State* L,int index) {
    if(lua_isnoneornil(L,index)) return false;
    luaL_checktype(L,index,LUA_TBOOLEAN);
    return lua_toboolean(L,index)!=0;
}
int text(lua_State* L) {
    bool name=lua_toboolean(L,lua_upvalueindex(1))!=0;
    bool clear=lua_toboolean(L,lua_upvalueindex(2))!=0;
    std::string& field=name?current.name:current.details;
    const std::string& original=name?initial.name:initial.details;
    std::string value=clear?(optionalFlag(L,1)?original:""):rpcText(luaL_checkstring(L,1));
    if(value!=field) {field=std::move(value);dirty=true;}
    return 0;
}
int timer(lua_State* L) {
    std::int64_t start=0,end=0;
    if(lua_toboolean(L,lua_upvalueindex(1))) {
        if(optionalFlag(L,1)) start=initial.start;
    } else {
        auto seconds=luaL_checkinteger(L,1);
        luaL_argcheck(L,seconds>=INT32_MIN && seconds<=INT32_MAX,1,"seconds outside integer range");
        if(optionalFlag(L,2)) end=now()+seconds;
        else start=now()-seconds;
    }
    if(start!=current.start || end!=current.end) {current.start=start;current.end=end;dirty=true;}
    return 0;
}
}
void openDiscord(const char* applicationId) {
    if(connected || !applicationId || !*applicationId || std::strspn(applicationId,"0123456789")!=std::strlen(applicationId))return;
    DiscordEventHandlers events{};
    Discord_Initialize(applicationId,&events,0,nullptr);
    connected=true;lastVisibility=-1;dirty=true;
}
void closeDiscord() {
    if(connected) {Discord_ClearPresence();Discord_Shutdown();connected=false;}
}
void setPresenceScene(std::string name,std::string details,bool timed) {
    initial={rpcText(name.c_str()),rpcText(details.c_str()),timed?now():0,0};
    current=initial;dirty=true;
}
void tickDiscord(int visibility) {
    if(!connected)return;
    if(visibility!=lastVisibility || (dirty && visibility==0)) {
        if(visibility==2) Discord_ClearPresence();
        else {
            DiscordRichPresence presence{};
            if(visibility==0) {
                presence.details=current.name.c_str();presence.state=current.details.c_str();
                presence.startTimestamp=current.start;presence.endTimestamp=current.end;
            }
            Discord_UpdatePresence(&presence);
        }
        lastVisibility=visibility;
    }
    dirty=false;
    Discord_RunCallbacks();
}
void registerDiscord(lua_State* L) {
    lua_newtable(L);
    for(bool name:{true,false}) for(bool clear:{false,true}) {
        lua_pushboolean(L,name);lua_pushboolean(L,clear);
        lua_pushcclosure(L,text,2);
        lua_setfield(L,-2,name?(clear?"ClearName":"SetName"):(clear?"ClearDetails":"SetDetails"));
    }
    for(bool clear:{false,true}) {
        lua_pushboolean(L,clear);lua_pushcclosure(L,timer,1);lua_setfield(L,-2,clear?"ClearTime":"SetTime");
    }
    lua_setglobal(L,"Discord");
}
