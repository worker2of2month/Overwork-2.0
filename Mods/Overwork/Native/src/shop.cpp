#include <lua.hpp>
#include <raylib.h>
#include <rlgl.h>
#include "items.hpp"
#include "shop.hpp"
#include "travel.hpp"
#include "battle_message.hpp"
#include "platform.hpp"
#include "settings.hpp"
#include "text_render.hpp"

#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <limits>
#include <new>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
enum class Menu { main, buy, buyConfirm, sell, sellConfirm, talk, talking, exit, interrupt };
struct Offer { std::string name, info; int price; };
struct Shop {
    Menu menu = Menu::main, after = Menu::main;
    bool leaving = false, done = false, infoActive = false;
    ShopReturn destination;
    int row = 0, selected = 0, body = LUA_NOREF;
    int list=LUA_NOREF, info=LUA_NOREF, infoRow=-1, sellSlots=0;
    int infoTop=242;
    std::vector<Offer> offers;
    std::vector<std::string> choices;
    std::vector<std::string> topics;
    int replies=LUA_NOREF;
    std::vector<std::string> sellItems;
    int sellGold=0;
};
char registryKey;

Shop &shop(lua_State *L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&registryKey);
    auto *s=static_cast<Shop*>(lua_touserdata(L,-1));
    lua_pop(L,1); return *s;
}
void call(lua_State *L,int argc,int returns=0) {
    if(lua_pcall(L,argc,returns,0)!=LUA_OK) {
        const char *msg=lua_tostring(L,-1);
        std::string error=msg?msg:"shop callback failed";
        lua_pop(L,1); throw std::runtime_error(error);
    }
}
void callback(lua_State *L,const char *name,const std::string *arg=nullptr) {
    lua_getglobal(L,name);
    if(lua_isnil(L,-1)) {lua_pop(L,1);return;}
    if(arg) lua_pushlstring(L,arg->data(),arg->size());
    call(L,arg?1:0);
}
void notify(lua_State *L,const char *fn,const std::string &value) { callback(L,fn,&value); }
std::string stringAt(lua_State *L,int i) {
    if(lua_type(L,i)!=LUA_TSTRING) throw std::runtime_error("expected a string in shop data");
    size_t n; const char *p=lua_tolstring(L,i,&n); return {p,n};
}
void rowTable(lua_State *L,const char *name,int row) {
    lua_getglobal(L,name);
    if(!lua_istable(L,-1)) throw std::runtime_error(std::string("missing shop table ")+name);
    lua_rawgeti(L,-1,row);
    lua_remove(L,-2);
    if(!lua_istable(L,-1)) throw std::runtime_error(std::string("missing row in ")+name);
}
std::vector<std::string> strings(lua_State *L,const char *name,int row) {
    rowTable(L,name,row);
    std::vector<std::string> result;
    size_t count=lua_rawlen(L,-1);
    for(size_t i=1;i<=count;++i) {
        lua_rawgeti(L,-1,i); result.push_back(stringAt(L,-1)); lua_pop(L,1);
    }
    lua_pop(L,1); return result;
}
void offers(lua_State *L,Shop &s) {
    auto names=strings(L,"buylist",1), desc=strings(L,"buylist",2);
    rowTable(L,"buylist",3);
    s.offers.clear();
    for(size_t i=0;i<names.size();++i) {
        auto *spec=utpr::item(names[i].c_str());
        if(!spec) throw std::runtime_error("unknown shop item: "+names[i]);
        lua_rawgeti(L,-1,i+1);
        int valid=0;
        const double price=lua_isnil(L,-1)?-1:std::trunc(lua_tonumberx(L,-1,&valid));
        if ((!lua_isnil(L,-1) && !valid) || !std::isfinite(price) ||
            price<std::numeric_limits<int>::min() || price>std::numeric_limits<int>::max())
            throw std::runtime_error("invalid price for "+names[i]);
        lua_pop(L,1);
        s.offers.push_back({names[i],i<desc.size()?desc[i]:uiText(spec->description,spec->russianDescription),
                            price==-1?spec->price:static_cast<int>(price)});
    }
    lua_pop(L,1);
}

bool textActive(lua_State *L,int ref) {
    if(ref==LUA_NOREF) return false;
    lua_rawgeti(L,LUA_REGISTRYINDEX,ref);
    lua_getfield(L,-1,"isactive");
    bool b=lua_toboolean(L,-1); lua_pop(L,2); return b;
}
void clearText(lua_State *L,int &ref) {
    if(ref==LUA_NOREF) return;
    if(textActive(L,ref)) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,ref); lua_getfield(L,-1,"Remove");
        call(L,0); lua_pop(L,1);
    }
    luaL_unref(L,LUA_REGISTRYINDEX,ref); ref=LUA_NOREF;
}
void shopText(lua_State *L,int &ref,int index,int x,int top,int width,const char* font,int spacing,
              bool decorated,bool immediate,bool manual) {
    index=lua_absindex(L,index);
    clearText(L,ref);
    if(lua_isnoneornil(L,index)) return;
    pushShopTextConstructor(L,decorated);
    size_t count=lua_istable(L,index)?lua_rawlen(L,index):1;
    if(count==0) {lua_pop(L,1);return;}
    lua_createtable(L,static_cast<int>(count),0);
    for(size_t i=1;i<=count;++i) {
        if(lua_istable(L,index)) lua_rawgeti(L,index,i); else lua_pushvalue(L,index);
        std::string line=stringAt(L,-1);
        std::string txt=std::string("[font:")+font+"][linespacing:"+std::to_string(spacing)+"]";
        if(immediate) txt+="[novoice][instant]";
        else if(!manual) txt+="[noskipatall]";
        txt+=decorated?utpr::regularMessage(line):utpr::unescapeMessage(line);
        lua_pop(L,1);lua_pushlstring(L,txt.data(),txt.size());lua_rawseti(L,-2,i);
    }
    lua_createtable(L,2,0);lua_pushinteger(L,x);lua_rawseti(L,-2,1);
    lua_pushnumber(L,480-top-battleFontTopInset(L,font));lua_rawseti(L,-2,2);
    lua_pushinteger(L,width);lua_pushliteral(L,"ShopWidgets");
    call(L,4,1);
    lua_pushstring(L,manual?"manual":"none");lua_setfield(L,-2,"progressmode");
    lua_getfield(L,-1,"HideBubble");call(L,0);
    ref=luaL_ref(L,LUA_REGISTRYINDEX);
}
void body(lua_State *L,Shop &s,int index,bool side=false,bool manual=true) {
    shopText(L,s.body,index,side?448:40,257,side?164:manual?574:364,
             side?"uidialoglilspace":"uidialog",side?(s.menu==Menu::buy?0:9):11,!side,false,manual);
}
void globalBody(lua_State *L,Shop &s,const char *key,bool side,bool manual=false) {
    lua_getglobal(L,key);body(L,s,-1,side,manual);lua_pop(L,1);
}
void listText(lua_State* L,Shop& s,const std::string& text,int x,int width,int spacing) {
    lua_pushlstring(L,text.data(),text.size());
    shopText(L,s.list,-1,x,257,width,"uidialoglilspace",spacing,false,true,false);
    lua_pop(L,1);
}
constexpr int sellListWidth=590;
constexpr int sellTabOffset=356-40;
void enter(lua_State *L,Shop &s,Menu next,int row=0,bool initial=false) {
    clearText(L,s.body);
    if(next!=Menu::buyConfirm) clearText(L,s.list);
    s.menu=next; s.choices.clear();
    const char *hook=nullptr;
    switch(next) {
        case Menu::main:hook="EnterMenu";break;
        case Menu::buy:hook="EnterBuy";break;
        case Menu::sell:hook="EnterSell";break;
        case Menu::talk:hook="EnterTalk";break;
        case Menu::exit:hook="EnterExit";break;
        default:break;
    }
    if(hook && !initial) callback(L,hook);
    if(s.menu!=next) return;
    s.row=row;
    if(next==Menu::main) {
        s.choices={uiText("Buy","Купить"),uiText("Sell","Продать"),uiText("Talk","Разговор"),uiText("Exit","Выход")};
        s.sellSlots=0;s.infoTop=242;s.infoActive=false;
        globalBody(L,s,"maintalk",false);
    } else if(next==Menu::buy) {
        offers(L,s);
        for(const auto &i:s.offers) s.choices.push_back(i.price?std::to_string(i.price)+"G - "+
            utpr::item(i.name.c_str())->displayName(activeSettings().language==Language::Russian):
            std::string("[color:808080]")+uiText("--- SOLD OUT ---","--- ПРОДАНО ---")+"[color:ffffff]");
        s.choices.push_back(uiText("Exit","Выход"));globalBody(L,s,"buytalk",true);
        s.infoRow=-1;
    } else if(next==Menu::sell) {
        auto p=readWorldPlayer(L);
        s.sellItems=p.items;
        s.sellGold=p.gold;
        if(p.items.empty()) {
            notify(L,"FailSell","empty");
            if(s.menu==next) enter(L,s,Menu::main,1);
            return;
        }
        if(!s.sellSlots) s.sellSlots=static_cast<int>(p.items.size());
        for(const auto &name:p.items) {
            auto *it=utpr::item(name.c_str());
            std::string price=it && it->price?std::to_string(it->price/5)+"G":uiText("NO!","НЕТ!");
            s.choices.push_back(price+" - "+(it?it->menuLabel(activeSettings().language==Language::Russian):name));
        }
        s.choices.push_back(uiText("Exit","Выход"));
    } else if(next==Menu::talk) {
        s.topics=strings(L,"talklist",1);
        rowTable(L,"talklist",2);
        // Keep the response shown with each topic. Lua may replace the list
        // before Confirm, or edit the selected table of pages in SuccessTalk.
        lua_createtable(L,static_cast<int>(s.topics.size()),0);
        for(size_t i=1;i<=s.topics.size();++i) {
            lua_rawgeti(L,-2,i);lua_rawseti(L,-2,i);
        }
        luaL_unref(L,LUA_REGISTRYINDEX,s.replies);
        s.replies=luaL_ref(L,LUA_REGISTRYINDEX);lua_pop(L,1);
        s.choices=s.topics;s.choices.push_back(uiText("Exit","Выход"));globalBody(L,s,"talktalk",true);
    } else if(next==Menu::talking) {
        if(row<0 || static_cast<size_t>(row)>=s.topics.size())
            throw std::runtime_error("TALKINPROGRESS requires a selected topic");
        notify(L,"SuccessTalk",s.topics[row]);
        if(s.menu==next) {
            lua_rawgeti(L,LUA_REGISTRYINDEX,s.replies);lua_rawgeti(L,-1,row+1);
            body(L,s,-1);lua_pop(L,2);
        }
    } else if(next==Menu::exit) {
        globalBody(L,s,"exittalk",false,true);
    } else if(next==Menu::buyConfirm || next==Menu::sellConfirm) {
        s.selected=row;
        s.choices={uiText("Yes","Да"),uiText("No","Нет")}; s.row=1;
        bool buy=next==Menu::buyConfirm;
        std::string prompt;
        if(buy) {
            if(row<0 || static_cast<size_t>(row)>=s.offers.size())
                throw std::runtime_error("BUYCONFIRM requires a selected offer");
            prompt=std::string(uiText("Buy for\n","Купить за\n"))+std::to_string(s.offers[row].price)+"G?\n\n    "+s.choices[0]+"\n    "+s.choices[1];
        }
        else {
            auto p=readWorldPlayer(L);
            if(s.selected<0 || static_cast<size_t>(s.selected)>=p.items.size() || p.items!=s.sellItems) {
                enter(L,s,Menu::sell,s.selected,true);
                return;
            }
            s.sellGold=p.gold;
            const auto& name=p.items.at(s.selected);
            const auto* item=utpr::item(name.c_str());
            prompt=std::string("\n[font:uidialoglilspace]          ")+uiText("Sell the ","Продать ")+item->displayName(activeSettings().language==Language::Russian)+uiText(" for "," за ")+
                   std::to_string(item->price/5)+"G?\n\n              "+s.choices[0]+"\t"+s.choices[1]+
                   "\n\n\t   [color:ffff00]("+std::to_string(p.gold)+"G)";
        }
        lua_pushlstring(L,prompt.data(),prompt.size());
        shopText(L,s.body,-1,buy?448:40,257,buy?164:574,buy?"uidialoglilspace":"uidialog",0,false,true,false);
        lua_pop(L,1);
    }
    if(!s.choices.empty()) s.row=std::clamp(s.row,0,static_cast<int>(s.choices.size()-1));
    std::string labels;
    if(next==Menu::sell) {
        for(int i=0;i<8;++i) {
            if(i+1<int(s.choices.size())) {
                std::string line=(i%2?"    ":"  ")+s.choices[i];
                // Tabs start the right column at screen x=356; keep both labels on this row.
                int width=i%2?sellListWidth-sellTabOffset:sellTabOffset-4;
                if(measureCaptionFont(L,line.c_str(),0,"uidialoglilspace")>width) {
                    const int spacing=measureCaptionFont(L,line.c_str(),0,"uidialoglilspace",1)<=width?1:0;
                    labels+="[charspacing:"+std::to_string(spacing)+"]"+line+"[charspacing:default]";
                } else labels+=line;
            } else if(i<s.sellSlots)
                labels+=uiText("  [color:888888](thanks PURCHASE)[color:ffffff]",
                               "  [color:888888](продано)[color:ffffff]");
            labels+=i%2?'\n':'\t';
        }
        labels+="  "+s.choices.back()+"\t                [color:ffff00]("+std::to_string(readWorldPlayer(L).gold)+"G)";
        listText(L,s,labels,40,sellListWidth,11);
    } else if(next==Menu::main || next==Menu::buy || next==Menu::talk) {
        for(const auto& choice:s.choices) {
            if(!labels.empty()) labels+='\n';
            labels+=(next==Menu::main?"    ":"  ")+choice;
        }
        listText(L,s,labels,next==Menu::main?448:40,next==Menu::main?164:364,next==Menu::main?9:11);
    }
}
int interrupt(lua_State *L) {
    try {
        auto &s=shop(L);
        if(s.menu==Menu::interrupt) return 0;
        std::string next=luaL_optstring(L,2,"MENU");
        const std::string requested=next;
        for(char &c:next) c=static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        constexpr std::array<const char*,9> names={"MENU","BUY","BUYCONFIRM","SELL","SELLCONFIRM","TALK","TALKINPROGRESS","EXIT","INTERRUPT"};
        auto it=std::find(names.begin(),names.end(),next);
        if(it==names.end() || next=="INTERRUPT") throw std::runtime_error("invalid target shop state: "+next);
        s.after=static_cast<Menu>(it-names.begin());
        if(s.after!=Menu::buyConfirm || (s.menu!=Menu::buy && s.menu!=Menu::buyConfirm))
            clearText(L,s.list);
        s.menu=Menu::interrupt; s.choices.clear();
        notify(L,"OnInterrupt",requested);body(L,s,1);
        return 0;
    } catch(const std::exception &e) {lua_pushstring(L,e.what());}
    return lua_error(L);
}
int pressed(lua_State *L,const char *name) {
    lua_getglobal(L,"Input");lua_getfield(L,-1,name);
    auto n=lua_tointeger(L,-1);lua_pop(L,2);return n==1;
}
void trade(lua_State *L,Shop &s,bool buy) {
    auto p=readWorldPlayer(L);
    if(buy) {
        auto &i=s.offers.at(s.selected);
        if(!i.price) notify(L,"FailBuy","soldout");
        else if(p.gold<i.price) notify(L,"FailBuy","gold");
        else if(p.items.size()>=8) notify(L,"FailBuy","full");
        else {
            notify(L,"SuccessBuy",i.name);
            p=readWorldPlayer(L);
            if(p.gold>=i.price && p.items.size()<8) {
                p.gold=static_cast<int>(std::min(99999LL,static_cast<long long>(p.gold)-i.price));
                p.items.push_back(i.name);
                writeWorldPlayer(L,p);
                playEngineSound("SeparateSound","ShopSuccess");
            }
        }
    } else if(s.selected>=0 && static_cast<size_t>(s.selected)<p.items.size()) {
        auto name=p.items[s.selected];auto *spec=utpr::item(name.c_str());
        if(!spec || !spec->price) notify(L,"FailSell","cantsell");
        else {
            notify(L,"SuccessSell",name);
            p=readWorldPlayer(L);
            if(s.selected<int(p.items.size()) && p.items[s.selected]==name) {
                p.items.erase(p.items.begin()+s.selected);
                p.gold=std::min(99999,p.gold+spec->price/5);
                writeWorldPlayer(L,p);
                playEngineSound("SeparateSound","ShopSuccess");
            }
            // Selling the second of two items leaves the cursor on Exit.
            if(p.items.size()>1) s.selected=std::min(s.selected,int(p.items.size())-1);
        }
    }
    if(s.menu!=Menu::interrupt) enter(L,s,buy?Menu::buy:Menu::sell,s.selected);
}
void cancel(lua_State *L,Shop &s) {
    if(s.menu==Menu::main) return;
    if(s.menu==Menu::buyConfirm || s.menu==Menu::sellConfirm) {
        bool buy=s.menu==Menu::buyConfirm;
        enter(L,s,buy?Menu::buy:Menu::sell,s.selected);
        return;
    }
    int row=s.menu==Menu::buy?0:s.menu==Menu::sell?1:2;
    enter(L,s,Menu::main,row);
}
void confirm(lua_State *L,Shop &s) {
    if(s.menu==Menu::main) {
        constexpr Menu target[]={Menu::buy,Menu::sell,Menu::talk,Menu::exit};
        enter(L,s,target[s.row]);return;
    }
    if(s.menu==Menu::buyConfirm || s.menu==Menu::sellConfirm) {
        if(s.row==1) {
            callback(L,s.menu==Menu::buyConfirm?"ReturnBuy":"ReturnSell");
            if(s.menu!=Menu::interrupt) cancel(L,s);
        }
        else trade(L,s,s.menu==Menu::buyConfirm);
        return;
    }
    if(s.row==static_cast<int>(s.choices.size())-1) {cancel(L,s);return;}
    s.selected=s.row;
    if(s.menu==Menu::buy) {
        if(!s.offers.at(s.selected).price) {
            notify(L,"FailBuy","soldout");
            if(s.menu!=Menu::interrupt) enter(L,s,Menu::buy,s.selected);
        } else enter(L,s,Menu::buyConfirm,s.selected);
    } else if(s.menu==Menu::sell) {
        auto p=readWorldPlayer(L); auto *spec=utpr::item(p.items.at(s.selected).c_str());
        if(!spec || !spec->price) {
            playEngineSound("SeparateSound","ShopFail");notify(L,"FailSell","cantsell");
            if(s.menu!=Menu::interrupt) enter(L,s,Menu::sell,s.selected);
            return;
        }
        enter(L,s,Menu::sellConfirm,s.selected);
    } else if(s.menu==Menu::talk) {
        enter(L,s,Menu::talking,s.row);
    }
}
void updateInfo(lua_State* L,Shop& s) {
    const int row=s.row;
    if(s.menu==Menu::buy) s.infoActive=row>=0 && row<int(s.offers.size());
    if(s.menu==Menu::buy && s.infoActive && row!=s.infoRow) {
        const auto& offer=s.offers[row];
        lua_pushstring(L,offer.price?offer.info.c_str():uiText("SOLD OUT","ПРОДАНО"));
        shopText(L,s.info,-1,448,102,164,"uidialoglilspace",0,false,true,false);
        lua_pop(L,1);
        s.infoRow=row;
    }
    s.infoTop=s.infoActive?std::max(78,s.infoTop-6):std::min(242,s.infoTop+6);
}
int sellNavigation(int row,int count,int dx,int dy) {
    int exit=count-1;
    if(dx) {
        if(row==exit) return row;
        if(row%2 || row+1==exit) return (row+count-1)%count;
        return row+1;
    }
    if(dy>0) {
        if(row==exit) return 0;
        if(count%2==0 && row==exit-2) return row+1;
        return std::min(row+2,exit);
    }
    if(row==0) return exit;
    if(row==exit && exit%2) return exit-1;
    return (row+count-2)%count;
}
ShopReturn readReturnPoint(lua_State* L) {
    ShopReturn point;
    lua_getglobal(L,"returnscene");
    if(lua_type(L,-1)!=LUA_TSTRING || !lua_rawlen(L,-1))
        throw std::runtime_error("returnscene must name an Overworld map");
    point.map=stringAt(L,-1); lua_pop(L,1);
    lua_getglobal(L,"returnpos");
    if(!lua_istable(L,-1)) throw std::runtime_error("returnpos must contain two numbers");
    lua_rawgeti(L,-1,1); lua_rawgeti(L,-2,2);
    point.x=lua_tonumber(L,-2); point.y=lua_tonumber(L,-1);
    if(lua_type(L,-2)!=LUA_TNUMBER || lua_type(L,-1)!=LUA_TNUMBER ||
       !std::isfinite(point.x) || !std::isfinite(point.y))
        throw std::runtime_error("returnpos must contain two finite numbers");
    lua_pop(L,3);
    lua_getglobal(L,"returndir");
    double dir=lua_tonumber(L,-1);
    if(lua_type(L,-1)!=LUA_TNUMBER || (dir!=2 && dir!=4 && dir!=6 && dir!=8))
        throw std::runtime_error("returndir must be 2, 4, 6 or 8");
    point.direction=static_cast<int>(dir); lua_pop(L,1);
    return point;
}
} // namespace

void prepareShop(lua_State *L) {
    auto *data=lua_newuserdata(L,sizeof(Shop)); new(data) Shop();
    luaL_newmetatable(L,"UTPRmaster.Shop");
    lua_pushcfunction(L,[](lua_State *state){static_cast<Shop*>(lua_touserdata(state,1))->~Shop();return 0;});
    lua_setfield(L,-2,"__gc");lua_setmetatable(L,-2);lua_rawsetp(L,LUA_REGISTRYINDEX,&registryKey);
    lua_register(L,"Interrupt",interrupt);
    lua_getglobal(L,"CreateSprite");lua_pushliteral(L,"empty");lua_pushliteral(L,"Bottom");call(L,2,1);
    lua_getfield(L,-1,"MoveTo");lua_pushinteger(L,320);lua_pushinteger(L,360);call(L,2);
    lua_setglobal(L,"background");
}
void startShop(lua_State *L) {
    beginSceneFade(L,false);
    callback(L,"Start");
    lua_getglobal(L,"music");
    if(lua_isstring(L,-1) && lua_rawlen(L,-1)>0) {
        lua_getglobal(L,"Audio");lua_getfield(L,-1,"LoadFile");lua_remove(L,-2);
        lua_pushvalue(L,-2);call(L,1);
    }
    lua_pop(L,1);
    auto& s=shop(L);
    if(s.menu!=Menu::interrupt) enter(L,s,Menu::main,0,true);
}
static void stepShopInput(lua_State* L,Shop& s) {
    if(s.menu==Menu::sell || s.menu==Menu::sellConfirm) {
        const auto p=readWorldPlayer(L);
        if(s.sellItems!=p.items) {
            int row=s.menu==Menu::sellConfirm?s.selected:s.row;
            if(s.menu==Menu::sell && row==static_cast<int>(s.sellItems.size()))
                row=static_cast<int>(p.items.size());
            enter(L,s,Menu::sell,row,true);
            return;
        }
        if(s.sellGold!=p.gold) {
            const int row=s.row;
            enter(L,s,s.menu,s.menu==Menu::sellConfirm?s.selected:row,true);
            s.row=row;
        }
    }
    if(s.menu==Menu::talking || s.menu==Menu::exit || s.menu==Menu::interrupt) {
        if(textActive(L,s.body)) return;
        if(s.menu==Menu::exit) {
            s.destination=readReturnPoint(L);
            s.leaving=true;
            beginSceneFade(L,true);
        }
        else enter(L,s,s.menu==Menu::talking?Menu::talk:s.after,s.row);
        return;
    }
    int count=static_cast<int>(s.choices.size());
    if(!count) return;
    int dx=0,dy=0;
    if(pressed(L,"Down")) dy=1;
    else if(pressed(L,"Right")) dx=1;
    else if(pressed(L,"Up")) dy=-1;
    else if(pressed(L,"Left")) dx=-1;
    if(dx || dy) {
        s.row=s.menu==Menu::sell?sellNavigation(s.row,count,dx,dy):(s.row+count+dx+dy)%count;
    } else if(pressed(L,"Confirm")) confirm(L,s);
    else if(pressed(L,"Cancel")) cancel(L,s);
}
void stepShop(lua_State *L,double dt) {
    auto &s=shop(L);
    if(s.done) return;
    if(s.leaving) {
        s.done=advanceSceneFade(L,true,dt);
        return;
    }
    advanceSceneFade(L,false,dt);
    callback(L,"Update");
    stepShopInput(L,s);
    updateInfo(L,s);
}
void drawShop(lua_State *L) {
    auto& s=shop(L);
    auto panel=[](int x,int y,int width,int height) {
        DrawRectangle(x,y,width,height,WHITE);
        DrawRectangle(x+6,y+6,width-12,height-12,BLACK);
    };
    bool split=s.menu==Menu::main || s.menu==Menu::buy || s.menu==Menu::buyConfirm || s.menu==Menu::talk;
    if(s.infoTop<240 && s.info!=LUA_NOREF) {
        panel(420,s.infoTop,220,168);
        rlPushMatrix();
        rlTranslatef(0,float(s.infoTop-78),0);
        drawOnlyText(L,s.info);
        rlPopMatrix();
    }
    if(split) {
        panel(0,240,426,240);
        panel(420,240,220,240);
        auto p=readWorldPlayer(L);
        int y=416+int(battleFontTopInset(L,"uidialog"));
        drawCaptionFont(L,(std::to_string(p.gold)+"G").c_str(),460,y,0,"uidialog",WHITE);
        drawCaptionFont(L,(std::to_string(p.items.size())+"/8").c_str(),560,y,0,"uidialog",WHITE);
    } else panel(0,240,640,240);
    if(s.menu!=Menu::interrupt && s.list!=LUA_NOREF) drawOnlyText(L,s.list);
    if(s.body!=LUA_NOREF) drawOnlyText(L,s.body);
    if(s.choices.empty()) return;
    int ref=s.list, segment=s.row;
    if(s.menu==Menu::buyConfirm || s.menu==Menu::sellConfirm) {
        ref=s.body;segment=3+s.row;
    } else if(s.menu==Menu::sell && s.row==int(s.choices.size())-1) segment=8;
    if(auto point=textChoiceCursor(L,ref,segment))
        drawOverworldHeart(L,int(std::round(point->x)),int(std::round(point->y)));
}
bool shopDone(lua_State *L) {return shop(L).done;}
const ShopReturn& shopDestination(lua_State* L) {return shop(L).destination;}
