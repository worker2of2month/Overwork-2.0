#include "script.hpp"
#include "encounter.hpp"
#include "inventory.hpp"
#include "travel.hpp"
#include "items.hpp"
#include "ui.hpp"
#include "platform.hpp"
#include "profile.hpp"
#include "settings.hpp"
#include "battle.hpp"
#include "battle_message.hpp"
#include "text_render.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <limits>
#include <random>
#include <stdexcept>
#include <string>
#include <unordered_set>
#include <vector>

bool dialogueActive(lua_State*);
void closeBattleDialogue(lua_State*);
void closeMonsterDialogue(lua_State*);
void startMonsterDialogue(lua_State*,const std::vector<std::string>&,const std::vector<int>&);

namespace {
char encounterKey;
constexpr int automaticDamage=-478294;
struct AttackTarget {
    int index;
    int damage=automaticDamage;
};
struct Strike {
    int monster=LUA_NOREF, slash=LUA_NOREF, label=LUA_NOREF, bar=LUA_NOREF;
    int damage=0, shakeStep=-1;
    double elapsed=0, sliceSeconds=0;
    bool applied=false, bound=false, missed=false, shakeReady=false;
    size_t targetSlot=0;
    unsigned targetRevision=0;
};
struct Runner {
    std::string current="NONE", pending;
    std::vector<int> monsters,waves;
    std::unordered_set<std::string> states{"NONE","ACTIONSELECT","ENEMYSELECT","ACTMENU","ITEMMENU","MERCYMENU",
        "ATTACKING","ENEMYDIALOGUE","DEFENDING","DIALOGRESULT","DONE"};
    int proxy=LUA_NOREF,base=LUA_NOREF;
    std::filesystem::path root,defaults;
    int action=0,forcedAction=-1,selection=0,target=0,lastTarget=-1;
    unsigned targetRevision=0;
    std::vector<AttackTarget> nextAttack, meterTargets;
    std::mt19937 rng{std::random_device{}()};
    double lastMultiplier=-1;
    bool deathPending=false,dead=false,victory=false;
    bool wrapBeforeDeath=false;
    int experience=0,gold=0,turnCount=0,fleeSprite=LUA_NOREF;
    size_t mercySpeech=0;
    bool fleeing=false, canFlee=true;
    std::vector<Strike> strikes;
    int targetSprite=LUA_NOREF, aimSprite=LUA_NOREF;
    int caption=LUA_NOREF;
    std::string captionSource;
    double meterWidth=547, aimX=0;
    bool aimStopped=false, fadingMeter=false, checkDeaths=false;
    double waveDeadline=0, wavePausedAt=0;
    bool endWave=false,paused=false,changingState=false,pendingAfterHook=false;
};
Runner& runner(lua_State* L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&encounterKey);
    auto* s=static_cast<Runner*>(lua_touserdata(L,-1)); lua_pop(L,1); return *s;
}
void call(lua_State* L,int args,int results=0) {
    if(lua_pcall(L,args,results,0)!=LUA_OK) {
        const char* message=lua_tostring(L,-1);
        std::string err=message?message:"encounter callback failed";
        lua_pop(L,1); throw std::runtime_error(err);
    }
}
struct Stack {
    lua_State* L; int top;
    explicit Stack(lua_State* l):L(l),top(lua_gettop(l)) {}
    ~Stack(){lua_settop(L,top);}
};
void env(lua_State* L,int ref) {
    if(ref==LUA_NOREF) lua_pushglobaltable(L);
    else lua_rawgeti(L,LUA_REGISTRYINDEX,ref);
}
void field(lua_State* L,int ref,const char* name) {
    env(L,ref); lua_pushstring(L,name); lua_rawget(L,-2); lua_remove(L,-2);
}
void event(lua_State* L,int ref,const char* name,int args=0) {
    int first=lua_gettop(L)-args+1;
    field(L,ref,name);
    if(lua_isnil(L,-1)) {lua_pop(L,args+1);return;}
    lua_insert(L,first); call(L,args);
}
std::string textField(lua_State* L,int ref,const char* name,const char* fallback="") {
    Stack stack(L); field(L,ref,name);
    auto p=lua_tostring(L,-1); return p?p:fallback;
}
double numField(lua_State* L,int ref,const char* name,double fallback) {
    Stack stack(L); field(L,ref,name); return lua_isnumber(L,-1)?lua_tonumber(L,-1):fallback;
}
std::vector<std::string> strings(lua_State* L,int ref,const char* key) {
    Stack stack(L); field(L,ref,key); std::vector<std::string> result;
    if(lua_isstring(L,-1)) { result.emplace_back(lua_tostring(L,-1)); return result; }
    if(lua_isnil(L,-1)) return result;
    if(!lua_istable(L,-1)) throw std::runtime_error(std::string(key)+" must be a table");
    for(size_t i=1;i<=lua_rawlen(L,-1);i++) {
        lua_rawgeti(L,-1,i);
        if(!lua_isstring(L,-1)) throw std::runtime_error(std::string(key)+" must contain strings");
        result.emplace_back(lua_tostring(L,-1)); lua_pop(L,1);
    }
    return result;
}
void runChunk(lua_State* L,const std::filesystem::path& path,int environment) {
    std::ifstream file(path,std::ios::binary);
    if(!file) throw std::runtime_error("missing script: "+path.u8string());
    std::string code{std::istreambuf_iterator<char>(file),{}};
    if(code.compare(0,3,"\xef\xbb\xbf")==0) code.erase(0,3);
    normalizeNotEqual(code);
    if(luaL_loadbufferx(L,code.data(),code.size(),("@"+path.u8string()).c_str(),"t")!=LUA_OK) {
        std::string err=lua_tostring(L,-1); lua_pop(L,1); throw std::runtime_error(err);
    }
    env(L,environment); lua_setupvalue(L,-2,1); call(L,0);
}
const char* bindingSource=R"LUA(
local unpack=table.unpack
local function makeProxy(environment, name)
    local methods = {}
    local function check()
        if rawget(environment,"__utprRemoved") then error("monster script has been removed",3) end
    end
    function methods.GetVar(key) check();return environment[key] end
    function methods.SetVar(key, value) check();environment[key]=value end
    function methods.Call(key, args)
        check()
        local fn = environment[key]
        if type(fn) ~= "function" then error("undefined script function "..tostring(key),2) end
        if type(args)=="table" then return fn(unpack(args)) end
        if args~=nil then return fn(args) end
        return fn()
    end
    return setmetatable({},{
        __index=function(_,k)
            check()
            if k=="scriptname" then return name end
            return methods[k] or environment[k]
        end,
        __newindex=function(_,k,v) check();environment[k]=v end
    })
end
return makeProxy
)LUA";
void pushProxy(lua_State* L,Runner& s,int ref,const std::string& name) {
    lua_rawgeti(L,LUA_REGISTRYINDEX,s.proxy); env(L,ref);
    lua_pushstring(L,name.c_str()); call(L,2,1);
}
void setNumber(lua_State* L,int ref,const char* key,double value) {
    env(L,ref);lua_pushnumber(L,value);lua_setfield(L,-2,key);lua_pop(L,1);
}
void spriteMethod(lua_State* L,int sprite,const char* method,int nargs=0) {
    lua_getfield(L,sprite,method);lua_insert(L,lua_gettop(L)-nargs);call(L,nargs);
}
int bindEnemy(lua_State* L) {
    bool bound=lua_toboolean(L,1)!=0,under=lua_toboolean(L,2)!=0;
    lua_getfield(L,lua_upvalueindex(1),"monstersprite");
    bindMonsterSprite(L,-1,bound,under);
    return 0;
}
int recordMonsterResult(lua_State* L);
int setMonsterDamage(lua_State* L) {
    double value=std::trunc(luaL_checknumber(L,1));
    luaL_argcheck(L,std::isfinite(value) && value>=std::numeric_limits<int>::min() &&
                    value<=std::numeric_limits<int>::max(),1,"expected damage in the integer range");
    if(value!=automaticDamage) {
        lua_pushinteger(L,static_cast<int>(value));
        lua_setfield(L,lua_upvalueindex(1),"__utprDamage");
    }
    return 0;
}
int createEnv(lua_State* L,Runner& s,const char* folder,const std::string& name,double x=0,double y=0) {
    Stack stack(L);
    auto path=std::filesystem::u8path(name+".lua");
    if(path.has_root_path() || std::find(path.begin(),path.end(),"..")!=path.end())
        throw std::runtime_error("invalid script name: "+name);
    lua_newtable(L); lua_pushvalue(L,-1); lua_setfield(L,-2,"_G");
    lua_newtable(L); env(L,s.base); lua_setfield(L,-2,"__index"); lua_setmetatable(L,-2);
    bindScriptFileLoaders(L,-1);
    bindProjectileFactories(L,-1);
    lua_getglobal(L,"UTPREncounterName");
    const char* title=lua_tostring(L,-1); pushProxy(L,s,LUA_NOREF,title?title:"Encounter"); lua_remove(L,-2);
    lua_setfield(L,-2,"Encounter");
    int ref=luaL_ref(L,LUA_REGISTRYINDEX);
    try {
        if(!std::strcmp(folder,"Monsters")) {
            env(L,ref);int owner=lua_gettop(L);
            lua_getglobal(L,"CreateSprite");lua_pushliteral(L,"empty");lua_pushliteral(L,"BelowArena");call(L,2,1);
            int sprite=lua_gettop(L);
            lua_pushnumber(L,.5);lua_pushnumber(L,0);spriteMethod(L,sprite,"SetPivot",2);
            lua_pushnumber(L,x);lua_pushnumber(L,y);spriteMethod(L,sprite,"MoveToAbs",2);
            bindMonsterSprite(L,sprite,true,true);
            lua_setfield(L,owner,"monstersprite");
            lua_pushvalue(L,owner);lua_pushcclosure(L,bindEnemy,1);lua_setfield(L,owner,"BindToArena");
            lua_pushvalue(L,owner);lua_pushcclosure(L,setMonsterDamage,1);lua_setfield(L,owner,"SetDamage");
            lua_pushcfunction(L,recordMonsterResult);lua_setfield(L,owner,"__utprResult");
            lua_pop(L,1);
            const char* helpers=R"LUA(
isactive=true
canmove=true
function SetActive(on)
    isactive=not not on
    __utprInactive=on and 0 or 1
end
local function finish(killed, sound)
    if not isactive then return end
    SetActive(false)
    __utprResult(killed and xp or 0,gold,sound~=false,monstersprite,killed)
end
function Kill(sound) finish(true,sound) end
function Spare(sound) finish(false,sound) end
function Remove()
    SetActive(false)
    monstersprite.Remove()
    monstersprite=nil
    __utprRemoved=true
end
function SetSprite(image) sprite=image; if monstersprite then monstersprite.Set(image) end end
function Move(x,y) monstersprite.Move(x,y) end
function MoveTo(x,y) monstersprite.MoveToAbs(x,y) end
function SetBubbleOffset(x,y) __utprBubbleX,__utprBubbleY=x,y end
function SetDamageUIOffset(x,y) __utprDamageX,__utprDamageY=x,y end
function SetSliceAnimOffset(x,y) __utprSliceX,__utprSliceY=x,y end
posx,posy=monstersprite.absx,monstersprite.absy
)LUA";
            if(luaL_loadstring(L,helpers)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
            env(L,ref);lua_setupvalue(L,-2,1);call(L,0);
        }
        if(!std::strcmp(folder,"Waves")) {env(L,ref);lua_pushstring(L,name.c_str());lua_setfield(L,-2,"wavename");lua_pop(L,1);}
        runChunk(L,s.root/"Lua"/folder/path,ref);
        if(!std::strcmp(folder,"Monsters")) {
            auto img=textField(L,ref,"sprite");
            if(img.empty()) throw std::runtime_error("monster "+name+" needs a sprite name");
            field(L,ref,"monstersprite");int spr=lua_gettop(L);
            lua_pushstring(L,img.c_str());spriteMethod(L,spr,"Set",1);lua_pop(L,1);
            if(numField(L,ref,"maxhp",0)==0) setNumber(L,ref,"maxhp",numField(L,ref,"hp",1));
        }
    } catch(...) {
        field(L,ref,"monstersprite");
        if(lua_isuserdata(L,-1)) {lua_getfield(L,-1,"Remove");lua_pcall(L,0,0,0);}
        lua_pop(L,1); luaL_unref(L,LUA_REGISTRYINDEX,ref); throw;
    }
    return ref;
}
void transitions(lua_State*,Runner&,bool pauseRequest=false);
int requestState(lua_State* L) {
    auto& s=runner(L); const char* name=luaL_checkstring(L,1);
    std::string upper=name;
    for(char& c:upper) if(c>='a' && c<='z') c-=32;
    if(s.fleeing && upper!="DONE") return 0;
    if(upper=="ITEMMENU" && battleItemNames(L).empty())
        return luaL_error(L,"cannot enter ITEMMENU with an empty inventory");
    if(s.states.count(upper) || upper=="PAUSE") {
        s.pending=upper;
        s.pendingAfterHook=false;
        if(!s.changingState && (upper=="PAUSE" || (s.paused && upper==s.current))) {
            try { transitions(L,s,true); }
            catch(const std::exception& e) {lua_pushstring(L,e.what());return lua_error(L);}
        }
        return 0;
    }
    lua_pushfstring(L,"unknown encounter state '%s'",name);
    upper.clear();
    return lua_error(L);
}
bool pressed(lua_State* L,const char* name) {
    Stack stack(L); lua_getglobal(L,"Input"); lua_getfield(L,-1,name); return lua_tointeger(L,-1)==1;
}
int encounterDialog(lua_State* L) {
    auto& s=runner(L);
    std::string previous=s.pending;
    const bool afterHook=s.pendingAfterHook;
    s.pending="DIALOGRESULT";
    s.pendingAfterHook=false;
    int args=lua_gettop(L);
    lua_pushvalue(L,lua_upvalueindex(1));lua_insert(L,1);
    if(lua_pcall(L,args,0,0)==LUA_OK) return 0;
    s.pending=std::move(previous);
    s.pendingAfterHook=afterHook;
    return lua_error(L);
}
void dialog(lua_State* L,const std::vector<std::string>& lines) {
    if(lines.empty()) return;
    Stack stack(L); lua_getglobal(L,"BattleDialog");
    lua_createtable(L,static_cast<int>(lines.size()),0); int i=0;
    for(const auto& line:lines) { lua_pushstring(L,line.c_str()); lua_rawseti(L,-2,++i); }
    call(L,1);
}
void populate(lua_State* L,Runner& s,const char* key,const char* folder,
              const std::vector<std::string>& names,std::vector<int>& refs) {
    Stack stack(L); lua_createtable(L,static_cast<int>(names.size()),0);
    lua_pushvalue(L,-1); lua_setglobal(L,key);
    for(const auto& name:names) {
        int ref=createEnv(L,s,folder,name); refs.push_back(ref); pushProxy(L,s,ref,name);
        lua_rawseti(L,-2,static_cast<int>(refs.size()));
    }
}
int addMonster(lua_State* L,Runner& s,const std::string& name,double x,double y) {
    Stack stack(L);
    lua_getglobal(L,"Arena");lua_getfield(L,-1,"currentx");x+=lua_tonumber(L,-1);lua_pop(L,1);
    lua_getfield(L,-1,"currenty");y+=lua_tonumber(L,-1);lua_pop(L,1);
    lua_getfield(L,-1,"currentheight");y+=lua_tonumber(L,-1)+6;lua_pop(L,2);
    int ref=createEnv(L,s,"Monsters",name,x,y);
    s.monsters.push_back(ref);return ref;
}
int createEnemy(lua_State* L) {
    const char* name=luaL_checkstring(L,1);
    double x=luaL_checknumber(L,2),y=luaL_checknumber(L,3);
    try {
        auto& s=runner(L);
        int ref=addMonster(L,s,name,x,y);
        pushProxy(L,s,ref,name);return 1;
    } catch(const std::exception& e) {lua_pushstring(L,e.what());}
    return lua_error(L);
}
void initialMonsters(lua_State* L,Runner& s) {
    Stack stack(L);
    auto names=strings(L,LUA_NOREF,"enemies");
    lua_getglobal(L,"enemypositions");int positions=lua_gettop(L);
    lua_createtable(L,static_cast<int>(names.size()),0);int proxies=lua_gettop(L);
    lua_pushvalue(L,proxies);lua_setglobal(L,"enemies");
    for(size_t i=0;i<names.size();++i) {
        if(!lua_istable(L,positions)) throw std::runtime_error("missing enemypositions");
        lua_rawgeti(L,positions,i+1);
        if(!lua_istable(L,-1)) throw std::runtime_error("no position for monster "+names[i]);
        lua_rawgeti(L,-1,1);lua_rawgeti(L,-2,2);
        double x=lua_tonumber(L,-2),y=lua_tonumber(L,-1);lua_pop(L,3);
        int ref=addMonster(L,s,names[i],x,y);
        pushProxy(L,s,ref,names[i]);lua_rawseti(L,proxies,i+1);
    }
    lua_newtable(L);lua_setglobal(L,"Wave");
}
void releaseWaveScripts(lua_State* L,Runner& s) {
    for(int ref:s.waves) luaL_unref(L,LUA_REGISTRYINDEX,ref);
    s.waves.clear();
}
void encounterOrMonsters(lua_State* L,const Runner& s,const char* name);
void finishWave(lua_State* L,Runner& s) {
    for(int ref:s.waves) {
        event(L,ref,"EndingWave");
        if(s.deathPending) return;
    }
    removeWaveProjectiles(L); resetWaveClock(false);
    encounterOrMonsters(L,s,"DefenseEnding");
    releaseWaveScripts(L,s);
    lua_newtable(L);lua_setglobal(L,"Wave");
}
void resizeForDefense(lua_State* L,bool defending) {
    Stack stack(L); lua_getglobal(L,"arenasize");
    double size[]{155,130};
    if(lua_istable(L,-1)) for(int i=0;i<2;i++) {
        lua_rawgeti(L,-1,i+1);
        if(lua_isnumber(L,-1) && lua_tonumber(L,-1)>0) size[i]=lua_tonumber(L,-1);
        lua_pop(L,1);
    }
    enterEncounterArena(L,size[0],size[1],defending);
}
void startWave(lua_State* L,Runner& s) {
    s.endWave=false;++s.turnCount;
    resizeForDefense(L,true);resetWaveClock(true);
    populate(L,s,"Wave","Waves",strings(L,LUA_NOREF,"nextwaves"),s.waves);
    s.waveDeadline=numField(L,LUA_NOREF,"wavetimer",4);
}
std::vector<int> activeMonsters(lua_State* L,const Runner& s) {
    std::vector<int> active;
    for(size_t i=0;i<s.monsters.size();i++) if(!numField(L,s.monsters[i],"__utprInactive",0)) active.push_back(static_cast<int>(i));
    return active;
}
int randomEncounterText(lua_State* L) {
    try {
        auto& s=runner(L);auto active=activeMonsters(L,s);
        if(active.empty()){lua_pushliteral(L,"");return 1;}
        auto pick=[&](size_t n){return std::uniform_int_distribution<size_t>(0,n-1)(s.rng);};
        int owner=s.monsters[active[pick(active.size())]];
        field(L,owner,"comments");bool valid=lua_istable(L,-1);lua_pop(L,1);
        if(!valid) throw std::runtime_error("RandomEncounterText needs a monster comments table");
        auto lines=strings(L,owner,"comments");
        lua_pushstring(L,lines.empty()?"":lines[pick(lines.size())].c_str());return 1;
    } catch(const std::exception& e) {lua_pushstring(L,e.what());}
    return lua_error(L);
}
bool hasEvent(lua_State* L,int ref,const char* name) {
    Stack stack(L);field(L,ref,name);return lua_isfunction(L,-1);
}
void encounterOrMonsters(lua_State* L,const Runner& s,const char* name) {
    if(hasEvent(L,LUA_NOREF,name)) event(L,LUA_NOREF,name);
    else for(int owner:std::vector<int>(s.monsters)) event(L,owner,name);
}
void finishMonsterDialogue(lua_State* L,Runner& s) {
    encounterOrMonsters(L,s,"EnemyDialogueEnding");
    if(s.pending.empty()) s.pending="DEFENDING";
}
bool truth(lua_State* L,int ref,const char* name) {
    Stack stack(L);field(L,ref,name);return lua_toboolean(L,-1);
}
bool canCheck(lua_State* L,int ref) {
    Stack stack(L);field(L,ref,"cancheck");
    return lua_isnil(L,-1) || lua_toboolean(L,-1);
}
int visualSprite(lua_State* L,const char* image) {
    lua_getglobal(L,"CreateSprite");
    lua_pushstring(L,hasBattleSprite(L,image)?image:"empty");lua_pushliteral(L,"Top");call(L,2,1);
    return luaL_ref(L,LUA_REGISTRYINDEX);
}
void removeVisual(lua_State* L,int& ref,const char* method="Remove") {
    if(ref==LUA_NOREF) return;
    Stack stack(L);env(L,ref);spriteMethod(L,lua_gettop(L),method);
    luaL_unref(L,LUA_REGISTRYINDEX,ref);ref=LUA_NOREF;
}
void clearStrike(lua_State* L,Strike& hit) {
    removeVisual(L,hit.slash);
    removeVisual(L,hit.label);
    removeVisual(L,hit.bar,"Destroy");
}
void moveVisual(lua_State* L,int ref,double x,double y) {
    if(ref==LUA_NOREF) return;
    Stack stack(L);env(L,ref);int sprite=lua_gettop(L);
    lua_pushnumber(L,x);lua_pushnumber(L,y);spriteMethod(L,sprite,"MoveToAbs",2);
}
double property(lua_State* L,int obj,const char* key) {
    lua_getfield(L,obj,key);double v=lua_tonumber(L,-1);lua_pop(L,1);return v;
}
bool selectionMenu(const Runner& s) {
    return s.current=="ENEMYSELECT" || s.current=="ACTMENU" || s.current=="ITEMMENU" || s.current=="MERCYMENU";
}
std::vector<std::string> options(lua_State*,Runner&);
int pageSize(const Runner& s,int count) {
    if(s.current=="ITEMMENU")return 4;
    return s.current=="ENEMYSELECT" && count>3?2:0;
}
std::string selectionText(lua_State* L,Runner& s) {
    auto choices=options(L,s);
    int count=static_cast<int>(choices.size()),size=pageSize(s,count);
    int first=size?s.selection/size*size:0, end=size?std::min(first+size,count):count;
    bool enemies=s.current=="ENEMYSELECT",mercy=s.current=="MERCYMENU";
    auto active=activeMonsters(L,s);
    std::string result="[instant]";
    for(int i=first;i<end;++i) {
        bool left=enemies || mercy || (i-first)%2==0;
        result+=left?(i==first?"  ":"\n  "):"\t";
        bool yellow=(enemies && truth(L,s.monsters[active[i]],"canspare")) ||
            (mercy && i==0 && std::any_of(active.begin(),active.end(),[&](int m){return truth(L,s.monsters[m],"canspare");}));
        if(yellow)result+="[color:ffff00]";
        auto label=choices[i];
        if(mercy) label=i==0?uiText("Spare","Пощадить"):uiText("Flee","Сбежать");
        if(s.current=="ACTMENU" && i==0 && label=="Check" && canCheck(L,s.monsters[s.target]))
            label=uiText("Check","Проверить");
        auto start=label.find_first_not_of("* ");
        if(start!=std::string::npos) result+="* "+label.substr(start);
        result+="[color:ffffff]";
    }
    if(size) {
        int rows=enemies?end-first:(end-first+1)/2;
        result.append(std::max(0,3-rows),'\n');
        result+=uiText("\tPAGE ","\tСТР. ")+std::to_string(1+first/size);
    }
    return result;
}
void syncEncounterText(lua_State* L,Runner& s) {
    bool list=selectionMenu(s);
    if((s.current!="ACTIONSELECT" && !list) || dialogueActive(L)) {
        removeVisual(L,s.caption);
        return;
    }
    Stack stack(L);
    bool created=s.caption==LUA_NOREF;
    if(created) {
        lua_getglobal(L,"CreateText");lua_pushliteral(L,"");
        lua_createtable(L,2,0);lua_pushinteger(L,48);lua_seti(L,-2,1);lua_pushinteger(L,224);lua_seti(L,-2,2);
        lua_pushinteger(L,536);lua_pushliteral(L,"BelowPlayer");call(L,4,1);
        int text=lua_gettop(L);
        markEncounterCaption(L,text);
        spriteMethod(L,text,"HideBubble");lua_pushliteral(L,"NONE");lua_setfield(L,text,"progressmode");
        lua_pushliteral(L,"uidialog");spriteMethod(L,text,"SetFont",1);
        lua_pushliteral(L,"twitch");spriteMethod(L,text,"SetEffect",1);
        s.caption=luaL_ref(L,LUA_REGISTRYINDEX);
    }
    env(L,s.caption);int text=lua_gettop(L);
    lua_getglobal(L,"Arena");int arena=lua_gettop(L);
    auto anchor=battleTextAnchor(L);
    lua_pushnumber(L,anchor.x);lua_pushnumber(L,anchor.y-battleFontTopInset(L,"uidialog"));spriteMethod(L,text,"MoveTo",2);
    lua_getfield(L,arena,"isResizing");lua_remove(L,arena);
    spriteMethod(L,text,"SetPause",1);
    auto source=list?selectionText(L,s):utpr::regularMessage(textField(L,LUA_NOREF,"encountertext"));
    if(created || s.captionSource!=source) {
        s.captionSource=source;
        lua_pushlstring(L,source.data(),source.size());spriteMethod(L,text,"SetText",1);
    }
}
struct MonsterRect {double x=0,y=0,w=0,h=0;};
MonsterRect monsterRect(lua_State* L,int owner) {
    Stack stack(L);field(L,owner,"monstersprite");int sprite=lua_gettop(L);
    if(!lua_isuserdata(L,sprite)) return {};
    lua_getfield(L,sprite,"isactive");bool active=lua_toboolean(L,-1);lua_pop(L,1);
    if(!active) return {};
    double w=property(L,sprite,"width")*property(L,sprite,"xscale");
    double h=property(L,sprite,"height")*property(L,sprite,"yscale");
    return {property(L,sprite,"absx")+(.5-std::abs(property(L,sprite,"xpivot")))*w,
            property(L,sprite,"absy")+(.5-std::abs(property(L,sprite,"ypivot")))*h,std::abs(w),std::abs(h)};
}
void beginMeter(lua_State* L,Runner& s) {
    auto active=activeMonsters(L,s);
    if(active.empty()) throw std::runtime_error("ATTACKING requires an active enemy");
    s.meterTargets=std::move(s.nextAttack);s.nextAttack.clear();
    if(s.meterTargets.empty()) {
        if(std::find(active.begin(),active.end(),s.target)==active.end()) s.target=active.front();
        s.meterTargets.push_back({s.target});
    }
    // A new timing meter replaces unfinished slashes. Stationary misses have
    // their own lifetime and can remain on screen during the next turn.
    s.strikes.erase(std::remove_if(s.strikes.begin(),s.strikes.end(),[&](Strike& hit) {
        if(hit.missed) return false;
        clearStrike(L,hit);
        return true;
    }),s.strikes.end());
    removeVisual(L,s.targetSprite);
    s.fadingMeter=false;
    s.targetSprite=visualSprite(L,"UI/Battle/spr_target_0");
    s.aimSprite=visualSprite(L,"UI/Battle/spr_targetchoice_0");
    Stack stack(L);env(L,s.targetSprite);
    s.meterWidth=property(L,lua_gettop(L),"width");
    if(s.meterWidth<=1) s.meterWidth=547;
    env(L,s.aimSprite);
    s.aimX=s.meterWidth*.5;s.aimStopped=false;
    attachFightMeter(L,-2,-1,s.aimX);
}
void playSound(lua_State* L,const char* sound) {
    Stack stack(L);lua_getglobal(L,"Audio");lua_getfield(L,-1,"PlaySound");lua_pushstring(L,sound);
    // Installations lacking the default audio pack can still run the battle.
    lua_pcall(L,1,0,0);
}
int recordMonsterResult(lua_State* L) {
    int experience=static_cast<int>(luaL_optinteger(L,1,0)),gold=static_cast<int>(luaL_optinteger(L,2,0));
    try {
        auto& s=runner(L);
        showMonsterDefeat(L,4,lua_toboolean(L,5)!=0);
        s.experience+=experience;s.gold+=gold;
        if(lua_toboolean(L,3)) playSound(L,"enemydust");
        if(!s.victory && activeMonsters(L,s).empty()) {
            s.victory=true;
            bool level=addBattleRewards(L,s.experience,s.gold);
            clearCustomBattleItems(L);
            std::string msg="YOU WON!\nYou earned "+std::to_string(s.experience)+" XP and "+std::to_string(s.gold)+" gold.";
            if(level && s.experience!=0) {playSound(L,"levelup");msg+="\nYour LOVE increased.";}
            lua_getglobal(L,"Audio");lua_getfield(L,-1,"Stop");call(L,0);lua_pop(L,1);
            dialog(L,{msg});s.pending="DIALOGRESULT";
        }
        return 0;
    } catch(const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
int fleeEncounter(lua_State* L) {
    try {
        auto& s=runner(L);
        if(s.fleeing) return 0;
        field(L,LUA_NOREF,"fleetexts");
        const bool custom=lua_istable(L,-1);
        lua_pop(L,1);
        std::vector<std::string> messages;
        if(custom) {
            messages=strings(L,LUA_NOREF,"fleetexts");
            if(messages.empty()) throw std::runtime_error("fleetexts must contain a flee message");
        } else if(s.experience>0 || s.gold>0) {
            bool level=addBattleRewards(L,s.experience,s.gold);
            std::string msg="Ran away with "+std::to_string(s.experience)+" EXP\rand "+std::to_string(s.gold)+" GOLD.";
            if(level && s.experience>0) msg="[sound:levelup]"+msg+"\nYour LOVE increased.";
            messages={msg};
        } else messages={"Escaped...","Don't slow me down.","I've got better to do.","I'm outta here."};
        s.fleeing=true;
        showBattleHeart(L,false);
        playSound(L,"runaway");
        lua_getglobal(L,"Audio");lua_getfield(L,-1,"Pause");call(L,0);lua_pop(L,1);
        pushBattlePlayer(L);int p=lua_gettop(L);
        double x=property(L,p,"absx"),y=property(L,p,"absy");
        s.fleeSprite=visualSprite(L,"spr_heartgtfo_0");
        moveVisual(L,s.fleeSprite,x,y);
        env(L,s.fleeSprite);int sprite=lua_gettop(L);
        lua_getfield(L,p,"sprite");lua_getfield(L,-1,"color");lua_setfield(L,sprite,"color");lua_pop(L,1);
        if(hasBattleSprite(L,"spr_heartgtfo_0") && hasBattleSprite(L,"spr_heartgtfo_1")) {
            lua_createtable(L,2,0);lua_pushliteral(L,"spr_heartgtfo_0");lua_seti(L,-2,1);
            lua_pushliteral(L,"spr_heartgtfo_1");lua_seti(L,-2,2);lua_pushnumber(L,.1);
            spriteMethod(L,sprite,"SetAnimation",2);
        }
        lua_pop(L,2);
        dialog(L,{messages[std::uniform_int_distribution<size_t>(0,messages.size()-1)(s.rng)]});
        s.pending="DIALOGRESULT";return 0;
    } catch(const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
void flashAim(lua_State* L,Runner& s) {
    if(!hasBattleSprite(L,"UI/Battle/spr_targetchoice_1")) return;
    Stack stack(L);env(L,s.aimSprite);int sprite=lua_gettop(L);
    lua_createtable(L,2,0);lua_pushliteral(L,"UI/Battle/spr_targetchoice_0");lua_rawseti(L,-2,1);
    lua_pushliteral(L,"UI/Battle/spr_targetchoice_1");lua_rawseti(L,-2,2);
    lua_pushnumber(L,1./12);spriteMethod(L,sprite,"SetAnimation",2);
}
void transitions(lua_State* L,Runner& s,bool pauseRequest) {
    if(s.pending.empty()) return;
    struct Scope {
        bool& changing;
        explicit Scope(bool& flag):changing(flag) {changing=true;}
        ~Scope() {changing=false;}
    } scope(s.changingState);
    for(int i=0;!s.deathPending && !s.pending.empty();i++) {
        if(i==32) throw std::runtime_error("encounter state transition loop");
        std::string next=std::move(s.pending);s.pending.clear();
        std::string old=s.current;
        if(!s.pendingAfterHook) {
            lua_pushstring(L,next.c_str());lua_pushstring(L,old.c_str());event(L,LUA_NOREF,"EnteringState",2);
        }
        s.pendingAfterHook=false;
        if(s.deathPending) return;
        // A State call inside EnteringState replaces this destination without
        // re-entering the same callback or starting the superseded state.
        if(!s.pending.empty()) {next=std::move(s.pending);s.pending.clear();}
        // A hook can redirect a synchronous pause to a different scene. Let
        // the calling wave or strike callback finish before releasing it.
        if(pauseRequest && next!="PAUSE" && !(s.paused && next==old)) {
            s.pending=std::move(next);s.pendingAfterHook=true;
            return;
        }
        if(next=="PAUSE" || s.paused) {
            const bool freeze=next=="PAUSE";
            if(freeze!=s.paused) {
                if(old=="DEFENDING") {
                    if(freeze) s.wavePausedAt=waveElapsedSeconds();
                    else s.waveDeadline+=waveElapsedSeconds()-s.wavePausedAt;
                }
                s.paused=freeze;
                freezeBattleControls(L,freeze);
                freezeEncounterText(L,freeze);
                if(old=="ATTACKING") {
                    auto pauseAnimation=[&](int ref) {
                        if(ref==LUA_NOREF) return;
                        Stack stack(L);env(L,ref);lua_getfield(L,-1,"animationpaused");
                        if(lua_isnil(L,-1)) return;
                        lua_pop(L,1);lua_pushboolean(L,freeze);lua_setfield(L,-2,"animationpaused");
                    };
                    pauseAnimation(s.aimSprite);
                    for(auto& hit:s.strikes) pauseAnimation(hit.slash);
                }
            }
            if(freeze || next==old) continue;
        }
        if(old=="ATTACKING" && next!=old) {
            removeVisual(L,s.aimSprite);
            s.fadingMeter=s.targetSprite!=LUA_NOREF && (next=="ENEMYDIALOGUE" || next=="DEFENDING");
            if(!s.fadingMeter)removeVisual(L,s.targetSprite);
        }
        if(old=="ENEMYDIALOGUE") closeMonsterDialogue(L);
        if((old=="ENEMYDIALOGUE" || old=="DEFENDING") && next!="DEFENDING" && next!="ENEMYDIALOGUE")
            resetEncounterArena(L);
        if(next=="ENEMYDIALOGUE") resizeForDefense(L,false);
        if(old=="DIALOGRESULT" && next!=old) closeBattleDialogue(L);
        s.current=next; s.selection=0;
        if(old=="DEFENDING" && next!="DEFENDING") {
            finishWave(L,s);
            if(s.deathPending || !s.pending.empty()) continue;
        }
        if(next=="ACTIONSELECT") s.forcedAction=-1;
        if(next=="MERCYMENU") {
            Stack stack(L);
            if(consumeRealGlobal("ForceNoFlee")) {
                lua_pushboolean(L,false);
                lua_setglobal(L,"flee");
            }
            field(L,LUA_NOREF,"flee");
            s.canFlee=lua_isnil(L,-1) || lua_toboolean(L,-1);
        }
        if(next=="ENEMYSELECT") {
            if(s.forcedAction!=0 && s.forcedAction!=1) s.forcedAction=s.action;
            auto active=activeMonsters(L,s);
            auto target=std::find(active.begin(),active.end(),s.target);
            if(active.size()<=3 && target!=active.end()) s.selection=static_cast<int>(target-active.begin());
        }
        if(next==old && next!="ENEMYDIALOGUE") continue;
        if(next=="DEFENDING") {closeBattleDialogue(L);startWave(L,s);}
        else if(next=="ENEMYDIALOGUE") {
            encounterOrMonsters(L,s,"EnemyDialogueStarting");
            if(!s.pending.empty()) continue;
            std::vector<std::string> lines;
            std::vector<int> owners;
            for(int ref:std::vector<int>(s.monsters)) {
                if(numField(L,ref,"__utprInactive",0)) continue;
                field(L,ref,"currentdialogue");int type=lua_type(L,-1);lua_pop(L,1);
                auto current=strings(L,ref,"currentdialogue");
                if(type==LUA_TNIL) {
                    auto choices=strings(L,ref,"randomdialogue");
                    if(choices.empty()) {finishMonsterDialogue(L,s);break;}
                    current={choices[std::uniform_int_distribution<size_t>(0,choices.size()-1)(s.rng)]};
                }
                lines.insert(lines.end(),current.begin(),current.end());
                owners.insert(owners.end(),current.size(),ref);
                if(type==LUA_TTABLE) {
                    env(L,ref);lua_pushnil(L);lua_setfield(L,-2,"currentdialogue");lua_pop(L,1);
                }
            }
            if(s.pending.empty() && !lines.empty()) startMonsterDialogue(L,lines,owners);
        } else if(next=="ATTACKING") beginMeter(L,s);
        else if(next=="ACTIONSELECT") closeBattleDialogue(L);
    }
}
std::vector<std::string> options(lua_State* L,Runner& s) {
    if(s.current=="ACTIONSELECT") return battleActionNames(L);
    if(s.current=="MERCYMENU") {
        return s.canFlee?std::vector<std::string>{"Spare","Flee"}:std::vector<std::string>{"Spare"};
    }
    if(s.current=="ITEMMENU") {
        auto names=battleItemNames(L);
        for(auto& name:names) if(auto* entry=utpr::item(name.c_str())) name=entry->menuLabel(activeSettings().language==Language::Russian);
        return names;
    }
    if(s.current=="ENEMYSELECT") {
        std::vector<std::string> names;
        for(int i:activeMonsters(L,s)) names.push_back(textField(L,s.monsters[i],"name","Monster"));
        return names;
    }
    if(s.current=="ACTMENU" && s.target<static_cast<int>(s.monsters.size())) {
        int ref=s.monsters[s.target];auto cmds=strings(L,ref,"commands");
        if(canCheck(L,ref)) cmds.insert(cmds.begin(),"Check");
        return cmds;
    }
    return {};
}
void spellingAction(lua_State* L,Runner& s) {
    if(s.action==1) {
        int index=std::uniform_int_distribution<int>(1,8)(s.rng);
        playSound(L,("meow"+std::to_string(index)).c_str());
    } else if(s.action==2) {
        constexpr std::string_view phrase="TEM WANT FLAKES!!!1!1";
        std::string message;
        for(size_t i=0;i<phrase.size();++i) {
            if(i+1<phrase.size()) message+="[voice:tem"+std::to_string(std::uniform_int_distribution<int>(1,6)(s.rng))+"]";
            message+=phrase[i];
        }
        dialog(L,{message});
    } else {
        static const std::vector<std::vector<std::string>> speeches={
            {"You know...\rSeeing the engine like this...\rIt makes me want to cry."},
            {"All these typos...\rUTPRmaster is bad.\nWe must destroy it."},
            {"We have two solutions here:\nDestroy the engine's data..."},
            {"...Or another way. Though, I'll\rneed some time to find out\rhow to do this..."},
            {"*sniffles* I can barely stand\rthe view... This is so\rdisgusting..."},
            {"I feel like I'm getting there,\rkeep up the good work!"},
            {"Here, just a bit more..."},
            {"...No, I don't have it.\nStupid dog!\nPlease give me more time!"},
            {"I want to puke...\nEven the engine is a\rplace of shitposts and memes."},
            {"Will there one day be a place\rwhere shitposts and memes\rwill not appear?"},
            {"I hope so...\rMy eyes are bleeding."}, {"Hm? Oh! Look! I have it!"}, {"Let me read:"},
            {"\"To remove the big engine\rtypo bug...\""},
            {"\"...click the BAD SPELING button\rin UTPRmaster's options menu.\"",
             "Is that all? Come on, all\rthis time lost for such\ran easy response...",
             "...Sorry for the wait.\nDo whatever you want now! :D","But please...",
             "For the love of all that\ris good...", "Remove BAD SPELING.",
             "Now I'll wash my eyes with\rsome bleach.","Cya!"},
            {"But the dev is long gone\r(and blind)."}
        };
        dialog(L,speeches[s.mercySpeech]);
        if(s.mercySpeech+1<speeches.size()) ++s.mercySpeech;
    }
}
void menu(lua_State* L,Runner& s) {
    auto choices=options(L,s);
    int& selector=s.current=="ACTIONSELECT"?s.action:s.selection;
    int count=static_cast<int>(choices.size());
    selector=std::clamp(selector,0,std::max(0,count-1));
    bool confirm=pressed(L,"Confirm"), cancel=pressed(L,"Cancel");
    const int click=s.current=="ACTIONSELECT"?clickedBattleButton(L):-1;
    const bool navigate=!confirm && !cancel && click<0;
    const int horizontal=navigate?(pressed(L,"Left")?-1:pressed(L,"Right")?1:0):0;
    const int vertical=navigate?(pressed(L,"Up")?-1:pressed(L,"Down")?1:0):0;
    auto wrap=[](int n,int size){return (n+size)%size;};
    if(s.current=="ITEMMENU" && count) {
        int page=selector/4, row=selector%4/2, column=selector%2;
        if(horizontal) column+=horizontal;
        else if(vertical) row=1-row;
        if(column<0) { column=1; --page; }
        if(column>1) { column=0; ++page; }
        int slot=4*page+2*row+column;
        if(slot<0) slot=(count/4)*4+2*row+column;
        else if(slot>count) slot%=4;
        if(slot<count) selector=slot;
    } else if(s.current=="ENEMYSELECT" && count>3) {
        int row=selector%2;
        if(horizontal) {
            int pages=(count+1-row)/2;
            selector=2*wrap(selector/2+horizontal,pages)+row;
        } else if(vertical && (selector^1)<count) selector^=1;
    } else if(s.current=="ACTMENU" && count) {
        int column=selector%2;
        if(horizontal && (selector^1)<count) selector^=1;
        else if(!horizontal && vertical) {
            int rows=(count+1-column)/2;
            selector=2*wrap(selector/2+vertical,rows)+column;
        }
    } else if(s.current=="ACTIONSELECT" && horizontal) {
        selector=wrap(selector+horizontal,count);
        playSound(L,"menumove");
    } else if(count && vertical && (s.current=="ENEMYSELECT" || s.current=="MERCYMENU")) {
        selector=wrap(selector+vertical,count);
    }
    if(cancel && !confirm && s.current!="ACTIONSELECT") {
        s.pending=s.current=="ACTMENU"?"ENEMYSELECT":"ACTIONSELECT";return;
    }
    if(click>=0) s.action=click;
    if(s.current=="ACTIONSELECT" && !battleButtonEnabled(L,s.action)) {
        int direction=horizontal<0?-1:1;
        for(int i=0;i<count && !battleButtonEnabled(L,s.action);i++) s.action=wrap(s.action+direction,count);
        if(!battleButtonEnabled(L,s.action)) return;
    }
    if((click<0 && !confirm) || choices.empty()) return;
    playSound(L,"menuconfirm");
    if(s.current=="ACTIONSELECT") {
        const char* next[]{"ENEMYSELECT","ENEMYSELECT","ITEMMENU","MERCYMENU"};
        if(activateCustomBattleButton(L,s.action)) return;
        if(s.action!=0 && sceneSpellingMode(L)) {spellingAction(L,s);return;}
        if(s.action==2 && battleItemNames(L).empty()) {
            if(s.caption!=LUA_NOREF) {
                Stack stack(L);env(L,s.caption);spriteMethod(L,lua_gettop(L),"SkipLine");
            }
            return;
        }
        s.pending=next[s.action];
    } else if(s.current=="ENEMYSELECT") {
        s.target=activeMonsters(L,s).at(selector);
        if(s.forcedAction==1) {
            int owner=s.monsters.at(s.target);
            if(canCheck(L,owner) || !strings(L,owner,"commands").empty()) s.pending="ACTMENU";
        } else if(s.forcedAction==0) {
            s.lastTarget=selector+1;s.pending="ATTACKING";
        }
    }
    else if(s.current=="MERCYMENU") {
        if(choices[selector]=="Flee") {
            field(L,LUA_NOREF,"fleesuccess");
            bool success=lua_isboolean(L,-1)?lua_toboolean(L,-1)!=0:
                         std::uniform_int_distribution<int>(0,8)(s.rng)+s.turnCount>4;
            lua_pop(L,1);
            if(hasEvent(L,LUA_NOREF,"HandleFlee")) {lua_pushboolean(L,success);event(L,LUA_NOREF,"HandleFlee",1);}
            else if(success) {lua_getglobal(L,"Flee");call(L,0);}
            else s.pending="ENEMYDIALOGUE";
            return;
        }
        for(int i:activeMonsters(L,s)) {
            int m=s.monsters[i];
            if(!truth(L,m,"canspare")) continue;
            event(L,m,hasEvent(L,m,"OnSpare")?"OnSpare":"Spare");
        }
        if(!activeMonsters(L,s).empty()) event(L,LUA_NOREF,"HandleSpare");
        if(s.pending.empty()) s.pending=activeMonsters(L,s).empty()?"DONE":"ENEMYDIALOGUE";
    } else if(s.current=="ITEMMENU") {
        lua_getglobal(L,"Inventory");lua_getfield(L,-1,"UseItem");lua_remove(L,-2);
        lua_pushinteger(L,selector+1);call(L,1);
        if(s.pending.empty() && dialogueActive(L)) s.pending="DIALOGRESULT";
    } else if(s.current=="ACTMENU") {
        int m=s.monsters.at(s.target);
        auto active=activeMonsters(L,s);
        s.lastTarget=static_cast<int>(std::find(active.begin(),active.end(),s.target)-active.begin())+1;
        auto cmd=uppercase(choices[selector]);
        auto first=cmd.find_first_not_of(" \t\r\n");
        cmd=first==std::string::npos?"":cmd.substr(first,cmd.find_last_not_of(" \t\r\n")-first+1);
        if(cmd=="CHECK" && canCheck(L,m)) {
            auto stat=[&](const char* key){return std::to_string(static_cast<int>(numField(L,m,key,0)));};
            dialog(L,{uppercase(textField(L,m,"name"))+" "+stat("atk")+" ATK "+stat("def")+" DEF\n"+textField(L,m,"check")});
        }
        else {
            lua_pushstring(L,cmd.c_str());event(L,m,"HandleCustomCommand",1);
        }
        if(s.pending.empty()) s.pending=dialogueActive(L)?"DIALOGRESULT":"ENEMYDIALOGUE";
    }
}
constexpr int shakePattern[]={12,-12,7,-7,3,-3,1,-1,0};
constexpr double shakeSeconds=9.*1.5/8.;
int damageFor(lua_State* L,Runner& s,int owner,double precision) {
    Stack stack(L);
    env(L,owner);lua_getfield(L,-1,"__utprDamage");
    if(lua_isnumber(L,-1)) {
        int damage=static_cast<int>(lua_tointeger(L,-1));
        lua_pop(L,1);lua_pushnil(L);lua_setfield(L,-2,"__utprDamage");
        if(damage!=automaticDamage) return damage;
    }
    if(precision<0) return -1;
    pushBattlePlayer(L);double atk=property(L,lua_gettop(L),"atk");
    double roll=std::uniform_real_distribution<double>(0,2)(s.rng);
    double value=(atk+battleEquipmentStat(L,true)-numField(L,owner,"def",0)+roll)*precision;
    int damage=static_cast<int>(std::max(0.,std::nearbyint(value)));
    return sceneSpellingMode(L)?-damage:damage;
}
int damageLabel(lua_State* L,const std::string& message,const char* color,double x,double y) {
    Stack stack(L);
    lua_getglobal(L,"CreateText");
    auto markup=std::string("[instant][font:uidamagetext][color:")+color+"]"+message;
    lua_pushlstring(L,markup.data(),markup.size());
    lua_createtable(L,2,0);lua_pushnumber(L,x);lua_seti(L,-2,1);
    lua_pushnumber(L,y-battleFontTopInset(L,"uidamagetext"));lua_seti(L,-2,2);
    lua_pushinteger(L,640);lua_pushliteral(L,"Top");call(L,4,1);
    int label=lua_gettop(L);
    useCaptionOrigin(L,label);
    spriteMethod(L,label,"HideBubble");
    lua_pushliteral(L,"NONE");lua_setfield(L,label,"progressmode");
    return luaL_ref(L,LUA_REGISTRYINDEX);
}
void startStrike(lua_State* L,Runner& s,int target,double precision,int forced,bool bound,size_t slot=0) {
    int owner=s.monsters.at(target);Strike hit;
    hit.monster=owner;hit.bound=bound;
    hit.targetSlot=slot;hit.targetRevision=s.targetRevision;
    if(precision<0) {
        double labelX=monsterRect(L,owner).x-55;
        hit.missed=hit.applied=true;hit.damage=-1;
        lua_pushinteger(L,-1);event(L,owner,"HandleAttack",1);
        Stack stack(L);
        field(L,owner,"noattackmisstext");
        std::string message="MISS";
        if(lua_isstring(L,-1)) {
            message=lua_tostring(L,-1);
            int units=0;
            for(const char* c=message.c_str();*c;) {
                int bytes;
                units+=GetCodepointNext(c,&bytes)>0xffff?2:1;
                c+=bytes;
            }
            labelX+=20-10*units;
        }
        lua_pop(L,1);
        hit.label=damageLabel(L,message,"c0c0c0",labelX,430);
        hit.bound=false;
    } else {
        event(L,owner,"BeforeDamageCalculation");
        if(bound && hit.targetRevision!=s.targetRevision) {
            if(slot>=s.meterTargets.size()) return;
            const auto& redirected=s.meterTargets[slot];
            owner=hit.monster=s.monsters.at(redirected.index);
            if(forced!=automaticDamage) forced=redirected.damage;
            hit.targetRevision=s.targetRevision;
        }
        hit.damage=forced==automaticDamage?damageFor(L,s,owner,precision):forced;
        auto bounds=monsterRect(L,owner);
        hit.sliceSeconds=pushBattleSlash(L,bounds.x+numField(L,owner,"__utprSliceX",0),
                                         bounds.y+numField(L,owner,"__utprSliceY",0));
        hit.slash=luaL_ref(L,LUA_REGISTRYINDEX);
    }
    s.strikes.push_back(hit);
}
void checkDeath(lua_State* L,Runner& s,int owner) {
    if(numField(L,owner,"hp",1)<=0 && !truth(L,owner,"unkillable") && !numField(L,owner,"__utprInactive",0))
        event(L,owner,hasEvent(L,owner,"OnDeath")?"OnDeath":"Kill");
    if(!s.monsters.empty() && activeMonsters(L,s).empty() && s.pending.empty()) s.pending="DONE";
}
bool syncStrikeTarget(lua_State* L,const Runner& s,Strike& hit) {
    if(!hit.bound || hit.targetRevision==s.targetRevision) return true;
    if(hit.targetSlot>=s.meterTargets.size()) {
        clearStrike(L,hit);
        return false;
    }
    const auto& target=s.meterTargets[hit.targetSlot];
    const int next=s.monsters.at(target.index);
    if(next!=hit.monster && hit.applied) {
        Stack stack(L);field(L,next,"monstersprite");int parent=lua_gettop(L);
        env(L,hit.label);int label=lua_gettop(L);
        lua_pushvalue(L,parent);spriteMethod(L,label,"SetParent",1);
        if(hit.bar!=LUA_NOREF) {
            field(L,hit.bar,"outline");int outline=lua_gettop(L);
            lua_pushvalue(L,parent);spriteMethod(L,outline,"SetParent",1);
        }
    }
    hit.monster=next;
    hit.damage=target.damage;
    hit.targetRevision=s.targetRevision;
    return true;
}
void tickStrikes(lua_State* L,Runner& s,double dt) {
    auto live=std::move(s.strikes);s.strikes.clear();
    for(auto& hit:live) {
        if(!syncStrikeTarget(L,s,hit)) continue;
        int owner=hit.monster;
        if(!hit.applied || hit.missed) hit.elapsed+=dt;
        if(hit.missed) {
            if(hit.elapsed+1e-8>=1.5) removeVisual(L,hit.label);
            else s.strikes.push_back(hit);
            continue;
        }
        if(numField(L,owner,"__utprInactive",0)) {clearStrike(L,hit);continue;}
        if(!hit.applied) {
            auto pos=monsterRect(L,owner);
            moveVisual(L,hit.slash,pos.x+numField(L,owner,"__utprSliceX",0),pos.y+numField(L,owner,"__utprSliceY",0));
            if(hit.elapsed+1e-8>=hit.sliceSeconds) {
                removeVisual(L,hit.slash);
                lua_pushinteger(L,hit.damage);event(L,owner,"BeforeDamageValues",1);
                if(!syncStrikeTarget(L,s,hit)) continue;
                owner=hit.monster;
                auto message=hit.damage==0?textField(L,owner,"defensemisstext","MISS"):std::to_string(hit.damage);
                auto color=hit.damage==0?"c0c0c0":hit.damage<0?"00ff00":"ff0000";
                pos=monsterRect(L,owner);
                const double x=pos.x+numField(L,owner,"__utprDamageX",0);
                const double bottom=pos.y-pos.h*.5+numField(L,owner,"__utprDamageY",0);
                hit.label=damageLabel(L,message,color,x,bottom+40);
                {
                    Stack stack(L);env(L,hit.label);int label=lua_gettop(L);
                    field(L,owner,"monstersprite");spriteMethod(L,label,"SetParent",1);
                    lua_getfield(L,label,"GetTextWidth");call(L,0,1);
                    lua_pushnumber(L,x-lua_tonumber(L,-1)*.5);lua_setfield(L,label,"absx");
                }
                if(hit.damage!=0) {
                    double hp=numField(L,owner,"hp",1),maxHP=std::max(1.,numField(L,owner,"maxhp",1));
                    Stack stack(L);field(L,owner,"monstersprite");
                    hit.bar=createStrikeBar(L,lua_gettop(L),x,bottom,pos.w,hp/maxHP,(hp-hit.damage)/maxHP);
                    setNumber(L,owner,"hp",hp-hit.damage);
                }
                if(hit.damage>0) playSound(L,"hitsound");
                lua_pushinteger(L,hit.damage);event(L,owner,"HandleAttack",1);
                hit.applied=true;hit.elapsed=0;
                if(numField(L,owner,"__utprInactive",0)) {clearStrike(L,hit);continue;}
            }
            s.strikes.push_back(hit);
            continue;
        }
        if(!hit.shakeReady) {
            hit.shakeReady=true;
            s.strikes.push_back(hit);
            continue;
        }
        if(hit.damage>0) {
            int step=std::clamp(static_cast<int>(hit.elapsed*9/shakeSeconds),0,8);
            if(step!=hit.shakeStep) {
                field(L,owner,"monstersprite");int sprite=lua_gettop(L);
                if(lua_isuserdata(L,sprite)) {
                    lua_pushnumber(L,shakePattern[step]);lua_pushnumber(L,0);spriteMethod(L,sprite,"Move",2);
                }
                lua_pop(L,1);hit.shakeStep=step;
            }
        }
        if(hit.elapsed<1.5) {
            auto b=monsterRect(L,owner);
            double rise=40*(2+std::sin(hit.elapsed*3.141592653589793*.75));
            setNumber(L,hit.label,"absy",b.y-b.h*.5+numField(L,owner,"__utprDamageY",0)
                      +rise-battleFontTopInset(L,"uidamagetext"));
        }
        hit.elapsed+=dt;
        if(hit.elapsed>=shakeSeconds) {
            clearStrike(L,hit);
            if(hit.bound) checkDeath(L,s,owner);
        } else {
            s.strikes.push_back(hit);
        }
    }
    if(s.checkDeaths && std::none_of(s.strikes.begin(),s.strikes.end(),[](const Strike& h){return !h.applied;})) {
        s.checkDeaths=false;
        for(int i:activeMonsters(L,s)) checkDeath(L,s,s.monsters[i]);
    }
}
} // namespace

bool beforeBattleDeath(lua_State* L,bool& escaped) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&encounterKey);
    auto* encounter=static_cast<Runner*>(lua_touserdata(L,-1));
    lua_pop(L,1);
    if(!encounter || encounter->deathPending || encounter->dead)return false;
    field(L,LUA_NOREF,"BeforeDeath");
    if(lua_isnil(L,-1))lua_pop(L,1);
    else if(lua_pcall(L,0,0,0)!=LUA_OK) {
        escaped=true;
        lua_error(L);
    }
    if(escaped) return false;
    encounter->deathPending=true;
    removeWaveProjectiles(L);
    lua_newtable(L);lua_setglobal(L,"Wave");
    encounter->wrapBeforeDeath=truth(L,LUA_NOREF,"autolinebreak");
    lua_pushboolean(L,true);lua_setglobal(L,"autolinebreak");
    return true;
}
void prepareEncounter(lua_State* L) {
    Stack stack(L);
    auto& s=*new(lua_newuserdata(L,sizeof(Runner))) Runner;
    luaL_newmetatable(L,"utpr.encounter");
    lua_pushcfunction(L,[](lua_State* l){static_cast<Runner*>(lua_touserdata(l,1))->~Runner();return 0;});
    lua_setfield(L,-2,"__gc");lua_setmetatable(L,-2);lua_rawsetp(L,LUA_REGISTRYINDEX,&encounterKey);
    s.root=std::filesystem::u8path(textField(L,LUA_NOREF,"UTPRModRoot"));
    s.defaults=std::filesystem::u8path(textField(L,LUA_NOREF,"UTPRDefaultRoot"));
    if(luaL_loadstring(L,bindingSource)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    call(L,0,1);s.proxy=luaL_ref(L,LUA_REGISTRYINDEX);
    lua_register(L,"State",requestState);
    for(const char* name:{"BattleDialog","BattleDialogue"}) {
        lua_getglobal(L,name);lua_pushcclosure(L,encounterDialog,1);lua_setglobal(L,name);
    }
    lua_register(L,"Flee",fleeEncounter);
    lua_pushcfunction(L,([](lua_State* l){
        const char* name=luaL_checkstring(l,1);
        {
            auto action=uppercase(name);
            auto& s=runner(l);
            auto actions=battleActionNames(l);
            const int count=static_cast<int>(actions.size());
            for(int i=0;i<count;i++) if(action==actions[i]) {
                s.forcedAction=s.action=i;
                for(int offset=0;offset<count;++offset) {
                    int button=(i+offset)%count;
                    if(battleButtonEnabled(l,button)) {s.action=button;break;}
                }
                syncBattleSelection(l,s.action,true);return 0;
            }
            if(action=="NONE") {s.forcedAction=-1;return 0;}
        }
        return luaL_error(l,"unknown battle action");
    }));lua_setglobal(L,"SetAction");
    lua_pushcfunction(L,[](lua_State* l){lua_pushstring(l,runner(l).current.c_str());return 1;});lua_setglobal(L,"GetCurrentState");
    lua_pushcfunction(L,[](lua_State* l){runner(l).endWave=true;return 0;});lua_setglobal(L,"EndWave");
    lua_pushcfunction(L,[](lua_State* l){
        const char* name=luaL_checkstring(l,1);
        if(!runner(l).states.emplace(name).second) return luaL_error(l,"state already exists");
        return 0;
    });lua_setglobal(L,"CreateState");
    lua_newtable(L);int base=lua_gettop(L);lua_pushglobaltable(L);
    lua_pushnil(L);
    while(lua_next(L,-2)) {
        lua_pushvalue(L,-2);lua_pushvalue(L,-2);lua_rawset(L,base);lua_pop(L,1);
    }
    lua_pop(L,1);s.base=luaL_ref(L,LUA_REGISTRYINDEX);
    lua_pushglobaltable(L);bindScriptFileLoaders(L,-1);lua_pop(L,1);
    lua_register(L,"CreateEnemy",createEnemy);lua_register(L,"RandomEncounterText",randomEncounterText);
}
void syncSelection(lua_State* L,Runner& s) {
    bool action=s.current=="ACTIONSELECT";
    bool list=selectionMenu(s);
    bool enabled=action && battleButtonEnabled(L,s.action);
    syncBattleSelection(L,s.action,enabled);
    showBattleHeart(L,enabled || s.current=="DEFENDING" || s.current=="ENEMYDIALOGUE" || list);
    if(list) {
        Stack stack(L);
        lua_getglobal(L,"Arena");int arena=lua_gettop(L);
        pushBattlePlayer(L);lua_getfield(L,-1,"MoveToAbs");lua_remove(L,-2);
        bool enemies=s.current=="ENEMYSELECT";
        int index=s.selection;
        if(enemies && activeMonsters(L,s).size()>3) index%=2;
        if(s.current=="ITEMMENU") index%=4;
        bool single=enemies || s.current=="MERCYMENU";
        lua_pushnumber(L,property(L,arena,"currentx")-255+(single?0:index%2)*256);
        // The Lua rectangle starts five pixels above the outer arena anchor.
        lua_pushnumber(L,property(L,arena,"currenty")-5+100-(single?index:index/2)*fontLineSpacing(L,"uidialog"));
        lua_pushboolean(L,true);call(L,3);
    }
}
void startEncounter(lua_State* L) {
    auto& s=runner(L);
    initialMonsters(L,s);
    resetEncounterArena(L); resetWaveClock(false);
    for(int m:std::vector<int>(s.monsters)) {
        event(L,m,"EncounterStarting");
        if(s.deathPending) return;
    }
    event(L,LUA_NOREF,"EncounterStarting");
    if(s.deathPending || s.paused)return;
    if(s.pending.empty()) s.pending="ACTIONSELECT";
    transitions(L,s); syncSelection(L,s);syncEncounterText(L,s);
}
static void advanceEncounter(lua_State* L,Runner& s,double dt) {
    for(int m:s.monsters) {
        field(L,m,"monstersprite");
        if(lua_isuserdata(L,-1)) {
            lua_getfield(L,-1,"isactive");bool active=lua_toboolean(L,-1);lua_pop(L,1);
            if(active) {int sprite=lua_gettop(L);setNumber(L,m,"posx",property(L,sprite,"absx"));setNumber(L,m,"posy",property(L,sprite,"absy"));}
        }
        lua_pop(L,1);
    }
    event(L,LUA_NOREF,"Update");
    if(s.deathPending)return;
    transitions(L,s);
    if(s.deathPending || s.paused) return;
    if(s.fleeSprite!=LUA_NOREF) {
        Stack stack(L);env(L,s.fleeSprite);int sprite=lua_gettop(L);
        double x=property(L,sprite,"absx");
        if(x>-20) {lua_pushnumber(L,x-1);lua_setfield(L,sprite,"absx");}
    }
    tickStrikes(L,s,dt);
    if(s.deathPending)return;
    if(s.current=="DEFENDING") {
        if(s.endWave || waveElapsedSeconds()>=s.waveDeadline) {
            if(s.pending.empty()) s.pending="ACTIONSELECT";
        } else {
            for(int w:s.waves) {
                event(L,w,"Update");
                if(s.deathPending || s.paused)return;
            }
        }
    } else if(s.current=="ENEMYDIALOGUE") {
        if(!dialogueActive(L) && s.pending.empty()) finishMonsterDialogue(L,s);
    } else if(s.current=="DIALOGRESULT") {
        if(s.fleeing) {
            if(pressed(L,"Confirm")) s.pending="DONE";
        } else if(!dialogueActive(L)) s.pending=s.victory?"DONE":"ENEMYDIALOGUE";
    } else if(s.current=="ATTACKING") {
        if(!s.aimStopped) {
            s.aimX-=450.*dt;
            setNumber(L,s.aimSprite,"x",s.aimX);
            bool expired=s.aimX < -s.meterWidth*.5;
            bool hit=!expired && pressed(L,"Confirm");
            if(hit || expired) {
                s.aimStopped=true;
                s.lastMultiplier=hit?(std::abs(s.aimX)<=12?2.2:
                    std::max(0.,2.-4.*std::abs(s.aimX)/s.meterWidth)):-1.;
                if(hit){playSound(L,"slice");flashAim(L,s);}
                else removeVisual(L,s.aimSprite);
                for(size_t slot=0;slot<s.meterTargets.size();++slot) {
                    auto target=s.meterTargets[slot];
                    startStrike(L,s,target.index,s.lastMultiplier,target.damage,true,slot);
                }
            }
        } else if(std::none_of(s.strikes.begin(),s.strikes.end(),[](const Strike& h){return h.bound;})) {
            if(s.pending.empty()) s.pending=activeMonsters(L,s).empty()?"DONE":"ENEMYDIALOGUE";
        }
    } else if((s.current=="ACTIONSELECT" || selectionMenu(s)) && !dialogueActive(L)) menu(L,s);
    transitions(L,s); syncSelection(L,s);syncEncounterText(L,s);
    if(s.fadingMeter && s.targetSprite!=LUA_NOREF) {
        double alpha=1.-arenaResizeProgress(L);
        if(alpha<=0){removeVisual(L,s.targetSprite);s.fadingMeter=false;}
        else {
            Stack stack(L);env(L,s.targetSprite);lua_pushnumber(L,alpha);lua_setfield(L,-2,"alpha");
        }
    }
}
void stepEncounter(lua_State* L,double dt) {
    auto& s=runner(L);
    if(s.dead)return;
    if(!s.deathPending)advanceEncounter(L,s,dt);
    if(!s.deathPending)return;
    // Release script references only after the callback that took the hit returns.
    s.deathPending=false;s.dead=true;
    freezeBattleControls(L,false);
    freezeEncounterText(L,false);
    resetWaveClock(false);
    releaseWaveScripts(L,s);
    s.pending.clear();
    s.pendingAfterHook=false;
    removeVisual(L,s.aimSprite);removeVisual(L,s.targetSprite);removeVisual(L,s.caption);
    for(auto& hit:s.strikes) clearStrike(L,hit);
    s.strikes.clear();
    showBattleHeart(L,false);closeBattleDialogue(L);
}
bool encounterDone(lua_State* L) {auto& s=runner(L);return !s.deathPending && s.current=="DONE";}
void reviveBattlePlayer(lua_State* L) {
    auto& s=runner(L);
    if(!s.dead) return;
    lua_pushboolean(L,s.wrapBeforeDeath);lua_setglobal(L,"autolinebreak");
    resetEncounterArena(L,true);
    s.dead=false;s.paused=false;s.pending="ACTIONSELECT";
    transitions(L,s);syncSelection(L,s);syncEncounterText(L,s);
}
void drawEncounter(lua_State* L) {
    auto& s=runner(L);
    if(s.current!="ENEMYSELECT" || s.forcedAction!=0 || dialogueActive(L)) return;
    auto list=options(L,s);
    auto active=activeMonsters(L,s);
    int count=static_cast<int>(list.size()),size=pageSize(s,count);
    int first=size?s.selection/size*size:0,end=size?std::min(first+size,count):count;
    int offset=250;
    for(int i=first;i<end;++i)
        offset=std::max(offset,50+measureCaptionFont(L,("  * "+list[i]).c_str(),0,"uidialog"));
    auto anchor=battleTextAnchor(L);
    int x=int(anchor.x)+offset,top=int(480-anchor.y);
    for(int i=first;i<end;++i) {
        int m=s.monsters[active[i]];
        double hp=std::clamp(numField(L,m,"hp",0)/std::max(1.,numField(L,m,"maxhp",1)),0.,1.);
        int y=top+10+int((i-first)*fontLineSpacing(L,"uidialog"));
        DrawRectangle(x,y,90,20,RED);DrawRectangle(x,y,int(hp*90),20,Color{0,255,0,255});
    }
}



bool encounterPaused(lua_State* L) { return runner(L).paused; }


namespace {
int attackInteger(lua_State* L,int index) {
    int numeric=0;
    double value=std::trunc(lua_tonumberx(L,index,&numeric));
    if(!numeric || !std::isfinite(value) || value<std::numeric_limits<int>::min() || value>std::numeric_limits<int>::max())
        throw std::runtime_error("expected a number within the attack integer range");
    return static_cast<int>(value);
}
int optionalDamage(lua_State* L,int index) {
    return lua_isnoneornil(L,index)?automaticDamage:attackInteger(L,index);
}
int runPlayerCommand(lua_State* L,std::string_view op) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&encounterKey);
    bool exists=!lua_isnil(L,-1);lua_pop(L,1);
    if(!exists && (op=="lastenemychosen" || op=="lasthitmultiplier")) {lua_pushnumber(L,-1);return 1;}
    if(!exists) {lua_pushfstring(L,"Player.%s requires an encounter",op.data());return -1;}
    try {
        auto& s=runner(L);
        if(op=="lasthitmultiplier") {lua_pushnumber(L,s.lastMultiplier);return 1;}
        if(op=="lastenemychosen") {lua_pushinteger(L,s.lastTarget);return 1;}
        auto active=activeMonsters(L,s);
        auto targetAt=[&](int index) {
            if(index<1 || index>static_cast<int>(active.size())) throw std::runtime_error("attack target out of range");
            return active[index-1];
        };
        if(op=="CheckDeath") {
            s.checkDeaths=true;
            return 0;
        }
        if(op=="ChangeTarget") {
            if(s.current=="ATTACKING") {
                s.target=targetAt(attackInteger(L,1));
                // An ordinary meter keeps computing its damage when the strike
                // lands, after the new target's BeforeDamageCalculation (as in
                // CYF), so SetDamage there still applies. Only a meter that
                // was given fixed damage carries a value over.
                bool automatic=s.meterTargets.empty() || s.meterTargets.front().damage==automaticDamage;
                int damage=automatic?automaticDamage:damageFor(L,s,s.monsters.at(s.target),s.lastMultiplier);
                s.meterTargets={{s.target,damage}};
                ++s.targetRevision;
            }
            return 0;
        }
        if(op=="ForceAttack") {
            int target=targetAt(attackInteger(L,1));
            int value=optionalDamage(L,2);
            if(s.current!="ATTACKING") {playSound(L,"slice");startStrike(L,s,target,2.2,value,false);}return 0;
        }
        std::vector<int> targets;
        int val=1;
        if(lua_istable(L,1)) {
            size_t count=lua_rawlen(L,1);
            if(count<2) throw std::runtime_error("a multi attack needs at least two explicit targets");
            for(size_t i=1;i<=count;i++) {
                lua_rawgeti(L,1,i);targets.push_back(targetAt(attackInteger(L,-1)));lua_pop(L,1);
            }
            val=2;
        } else {targets=active;if(lua_isnil(L,1)) val=2;}
        bool list=lua_istable(L,val);
        size_t count=list?lua_rawlen(L,val):1;
        if(count!=1 && count!=targets.size()) throw std::runtime_error("expected one damage value or one per target");
        std::vector<AttackTarget> pending;
        for(size_t i=0;i<targets.size();i++) {
            int amount;
            if(list) {
                lua_rawgeti(L,val,count==1?1:i+1);
                amount=attackInteger(L,-1);lua_pop(L,1);
            } else amount=optionalDamage(L,val);
            pending.push_back({targets[i],amount});
        }
        if(op=="MultiTarget") {
            lua_createtable(L,static_cast<int>(pending.size()),0);
            for(size_t i=0;i<pending.size();++i) {
                lua_pushinteger(L,pending[i].damage);lua_rawseti(L,-2,i+1);
            }
            s.nextAttack=std::move(pending);
            return 1;
        }
        if(s.current!="ATTACKING") {
            playSound(L,"slice");
            for(auto [t,d]:pending) startStrike(L,s,t,2.2,d,false);
        }
        return 0;
    } catch(const std::exception& e) {lua_pushstring(L,e.what());return -1;}
}
} // namespace
int encounterPlayerCommand(lua_State* L,const char* operation) {
    int results=runPlayerCommand(L,operation);
    return results<0?lua_error(L):results;
}

