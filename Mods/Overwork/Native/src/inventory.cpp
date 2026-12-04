#include "battle.hpp"
#include "inventory.hpp"
#include "items.hpp"
#include "script.hpp"
#include "settings.hpp"
#include <lua.hpp>
#include <algorithm>
#include <cstring>
#include <map>
#include <new>
#include <raylib.h>

bool dialogueActive(lua_State*);

namespace {
struct Entry { int id; std::string name; int category; };
struct Bag {
    int serial=0,amount=0;
    std::vector<Entry> slots;
    std::map<std::string,int> custom;
    bool keep=false;
    std::string weapon="Stick",armor="Bandage";
    int atk=0,def=0;
};
char bagKey;
Bag& bag(lua_State* L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&bagKey);
    auto* b=static_cast<Bag*>(lua_touserdata(L,-1));lua_pop(L,1);return *b;
}
int type(const Bag& b,const char* name) {
    auto it=b.custom.find(name);
    if(it!=b.custom.end()) return it->second;
    auto item=utpr::item(name);
    if(!item) return -1;
    if(item->weapon) return 1;
    if(item->armor) return 2;
    return !std::strcmp(name,"Testing Dog") || !std::strcmp(name,"Stick") ? 3 : 0;
}
Entry makeEntry(Bag& b,const std::string& name) {
    return {++b.serial,name,type(b,name.c_str())};
}
int index(lua_State* L,const Bag& b) {
    auto slot=luaL_checkinteger(L,1);
    luaL_argcheck(L,slot>=1 && slot<=static_cast<lua_Integer>(b.slots.size()),1,"slot is empty or out of range");
    return static_cast<int>(slot-1);
}
const char* nameArg(lua_State* L,Bag& b,int i) {
    const char* name=luaL_checkstring(L,i);
    if(type(b,name)<0) luaL_error(L,"unknown inventory item '%s'",name);
    return name;
}
int add(lua_State* L) {
    auto& b=bag(L);luaL_checkstring(L,1);
    auto slot=luaL_optinteger(L,2,-1);
    if(slot==-1) slot=b.slots.size()+1;
    if(slot<1 || b.slots.size()>=8) {lua_pushboolean(L,false);return 1;}
    auto name=nameArg(L,b,1);
    size_t pos=std::min<size_t>(slot-1,b.slots.size());
    b.slots.insert(b.slots.begin()+pos,makeEntry(b,name));
    lua_pushboolean(L,true);return 1;
}
int remove(lua_State* L) {auto& b=bag(L);b.slots.erase(b.slots.begin()+index(L,b));return 0;}
int setItem(lua_State* L) {
    auto& b=bag(L);auto slot=luaL_checkinteger(L,1);
    luaL_argcheck(L,slot>=1 && slot<=8,1,"slot outside the eight-slot inventory");
    const char* name=nameArg(L,b,2);
    Entry entry=makeEntry(b,name);
    if(size_t(slot)>b.slots.size()) b.slots.push_back(std::move(entry));
    else b.slots[slot-1]=std::move(entry);
    return 0;
}
int get(lua_State* L){auto& b=bag(L);lua_pushstring(L,b.slots[index(L,b)].name.c_str());return 1;}
int getType(lua_State* L){auto& b=bag(L);lua_pushinteger(L,b.slots[index(L,b)].category);return 1;}
int getItemRecovery(lua_State* L) {
    const auto* entry = utpr::item(luaL_checkstring(L,1));
    luaL_argcheck(L,entry!=nullptr,1,"unknown item");
    lua_pushinteger(L,entry->recovery);
    return 1;
}
int equipAsgoreStartingGear(lua_State* L) {
    auto& b=bag(L);
    if(auto gear=utpr::asgoreStartingGear(b.weapon)) {
        b.weapon=gear->name;
        b.atk=gear->weapon;
    }
    if(auto gear=utpr::asgoreStartingGear(b.armor)) {
        b.armor=gear->name;
        b.def=gear->armor;
    }
    return 0;
}
int setInventory(lua_State* L) {
    auto& b=bag(L);luaL_checktype(L,1,LUA_TTABLE);auto size=lua_rawlen(L,1);
    for(size_t i=1;i<=size;i++){lua_rawgeti(L,1,i);nameArg(L,b,-1);lua_pop(L,1);}
    b.slots.clear();
    for(size_t i=1;i<=std::min<size_t>(8,size);i++){
        lua_rawgeti(L,1,i);
        b.slots.push_back(makeEntry(b,lua_tostring(L,-1)));
        lua_pop(L,1);
    }
    return 0;
}
int custom(lua_State* L) {
    auto& b=bag(L);luaL_checktype(L,1,LUA_TTABLE);luaL_checktype(L,2,LUA_TTABLE);
    size_t size=lua_rawlen(L,1);luaL_argcheck(L,size==lua_rawlen(L,2),2,"types and names must have equal length");
    for(size_t i=1;i<=size;i++) {
        lua_rawgeti(L,1,i);luaL_checkstring(L,-1);lua_rawgeti(L,2,i);auto t=luaL_checkinteger(L,-1);
        luaL_argcheck(L,t>=0 && t<=3,2,"unknown item type");lua_pop(L,2);
    }
    for(size_t i=1;i<=size;i++) {
        lua_rawgeti(L,1,i);lua_rawgeti(L,2,i);b.custom[lua_tostring(L,-2)]=static_cast<int>(lua_tointeger(L,-1));lua_pop(L,2);
    }
    return 0;
}
int setAmount(lua_State* L) {
    auto& b=bag(L);
    b.amount=static_cast<int>(luaL_checkinteger(L,1));return 0;
}
int getProperty(lua_State* L) {
    auto& b=bag(L);const char* k=luaL_checkstring(L,2);
    if(!std::strcmp(k,"ItemCount")) lua_pushinteger(L,b.slots.size());
    else if(!std::strcmp(k,"NoDelete")) lua_pushboolean(L,b.keep);
    else lua_pushnil(L);
    return 1;
}
int setProperty(lua_State* L) {
    auto& b=bag(L);const char* k=luaL_checkstring(L,2);
    if(std::strcmp(k,"NoDelete")) return luaL_error(L,"unknown or read-only inventory property");
    luaL_checktype(L,3,LUA_TBOOLEAN);b.keep=lua_toboolean(L,3);return 0;
}
utpr::ItemUse nativeItemUse(lua_State* L,const utpr::Item& entry) {
    pushBattlePlayer(L);
    lua_getfield(L,-1,"hp");
    lua_getfield(L,-2,"maxhp");
    double hp=lua_tonumber(L,-2);
    int maxHP=static_cast<int>(lua_tonumber(L,-1));
    lua_pop(L,3);
    int choices=utpr::itemRollCount(entry.name);
    return utpr::useItem(entry,hp,maxHP,false,choices>1 ? GetRandomValue(0,choices-1) : 0,
                         activeSettings().language==Language::Russian);
}
int use(lua_State* L) {
    auto& b=bag(L);int pos=index(L,b);
    int id=b.slots[pos].id;
    // Root the selected name on the Lua stack across a handler that may replace the entire inventory.
    lua_pushstring(L,b.slots[pos].name.c_str());const char* name=lua_tostring(L,-1);
    int category=b.slots[pos].category;
    b.keep=false;b.amount=0;
    lua_getglobal(L,"HandleItem");
    if(!lua_isnil(L,-1)) {
        {
            std::string upper=uppercase(name);
            lua_pushstring(L,upper.c_str());
        }
        lua_pushinteger(L,pos+1);
        lua_call(L,2,0);
    } else lua_pop(L,1);
    auto it=std::find_if(b.slots.begin(),b.slots.end(),[id](const Entry& e){return e.id==id;});
    if(it==b.slots.end()) return 0;
    // Registration and lookup use exact names, but HandleItem overrides the
    // stock effect even when the registered name differs only in case.
    bool isCustom=false;
    if(!b.custom.empty()) {
        const auto folded=uppercase(name);
        isCustom=std::any_of(b.custom.begin(),b.custom.end(),[&](const auto& entry){
            return uppercase(entry.first)==folded;
        });
    }
    utpr::ItemUse result;
    const auto* entry=utpr::item(name);
    if(!isCustom && entry) result=nativeItemUse(L,*entry);
    if(category==1 || category==2) {
        auto& equipped=category==1 ? b.weapon : b.armor;
        (category==1 ? b.atk : b.def)=isCustom ? b.amount : (category==1 ? entry->weapon : entry->armor);
        b.slots.erase(it);
        b.slots.push_back(makeEntry(b,equipped));
        equipped=name;
        if(isCustom) result.pages.push_back(uiText("You equipped the ","Теперь надето: ")+equipped+".");
    } else if(category==0) {
        if(result.replacement) *it=makeEntry(b,result.replacement->name);
        else if(!isCustom || !b.keep) b.slots.erase(it);
    }
    if(result.newMaxHP) {
        pushBattlePlayer(L);
        lua_pushinteger(L,result.newMaxHP);
        lua_setfield(L,-2,"maxhp");
        lua_pop(L,1);
    }
    if(result.immediateHP) {
        pushBattlePlayer(L);lua_getfield(L,-1,"Heal");lua_remove(L,-2);
        lua_pushinteger(L,result.immediateHP);lua_call(L,1,0);
    }
    if(!result.pages.empty() && !dialogueActive(L)) {
        lua_getglobal(L,"BattleDialog");
        lua_createtable(L,static_cast<int>(result.pages.size()),0);
        for(size_t i=0;i<result.pages.size();++i) {
            lua_pushstring(L,result.pages[i].c_str());lua_rawseti(L,-2,i+1);
        }
        lua_call(L,1,0);
    }
    return 0;
}
}
void registerBattleInventory(lua_State* L) {
    lua_register(L,"EquipAsgoreStartingGear",equipAsgoreStartingGear);
    new(lua_newuserdata(L,sizeof(Bag))) Bag;
    luaL_newmetatable(L,"utpr.bag");
    lua_pushcfunction(L,[](lua_State* l){static_cast<Bag*>(lua_touserdata(l,1))->~Bag();return 0;});lua_setfield(L,-2,"__gc");
    lua_setmetatable(L,-2);lua_rawsetp(L,LUA_REGISTRYINDEX,&bagKey);
    const luaL_Reg methods[]={{"AddItem",add},{"RemoveItem",remove},{"GetItem",get},{"GetType",getType},{"SetItem",setItem},
        {"SetInventory",setInventory},{"UseItem",use},{"AddCustomItems",custom},{"SetAmount",setAmount},
        {"GetItemRecovery",getItemRecovery},{nullptr,nullptr}};
    luaL_newlib(L,methods);lua_newtable(L);lua_pushcfunction(L,getProperty);lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,setProperty);lua_setfield(L,-2,"__newindex");lua_setmetatable(L,-2);lua_setglobal(L,"Inventory");
}
const std::string& battleEquipped(lua_State* L,bool weapon) {auto& b=bag(L);return weapon?b.weapon:b.armor;}
int battleEquipmentStat(lua_State* L,bool weapon){auto& b=bag(L);return weapon?b.atk:b.def;}
std::vector<std::string> battleItemNames(lua_State* L){
    std::vector<std::string> names; for(const auto& entry:bag(L).slots) names.push_back(entry.name);return names;
}

void clearCustomBattleItems(lua_State* L) {
    auto& b=bag(L);
    if(b.custom.empty()) return;
    b.slots.erase(std::remove_if(b.slots.begin(),b.slots.end(),
        [&](const Entry& e){return b.custom.count(e.name)!=0;}),b.slots.end());
    auto restoreSlot=[&](std::string& equipped,int& bonus,const char* fallback) {
        if(equipped==fallback || !b.custom.count(equipped)) return;
        auto original=std::find_if(b.slots.begin(),b.slots.end(),
            [&](const Entry& e){return e.name==fallback;});
        if(original!=b.slots.end()) b.slots.erase(original);
        equipped=fallback;
        bonus=0;
    };
    restoreSlot(b.weapon,b.atk,"Stick");
    restoreSlot(b.armor,b.def,"Bandage");
    b.custom.clear();
}

#include "travel.hpp"
void restoreBattleBag(lua_State* L,const Traveler& t) {
    auto& b=bag(L);b.weapon=t.weapon.empty()?"Stick":t.weapon;b.armor=t.armor.empty()?"Bandage":t.armor;
    if(auto item=utpr::item(b.weapon.c_str())) b.atk=item->weapon;
    if(auto item=utpr::item(b.armor.c_str())) b.def=item->armor;
    b.slots.clear();
    for(auto& name:t.items) {
        if(b.slots.size()==8) break;
        if(type(b,name.c_str())<0) b.custom[name]=3;
        b.slots.push_back(makeEntry(b,name));
    }
}

