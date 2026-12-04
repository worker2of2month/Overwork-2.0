#include "battle.hpp"
#include "png_image.hpp"
#include "death.hpp"
#include "encounter.hpp"
#include "settings.hpp"
#include "platform.hpp"
#include "text_render.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <algorithm>
#include <array>
#include <cmath>
#include <filesystem>
#include <new>
#include <stdexcept>
#include <utility>

void stepOnlyText(lua_State*,int,double);
void drawOnlyText(lua_State*,int);

namespace {
namespace fs=std::filesystem;
char key;
struct Death {
    bool active=false, battle=false, revive=false, textStarted=false;
    double time=0, fade=-1, returnFade=0;
    double musicVolume=.901;
    float x=320,y=240;
    Vector2 jitter{};
    Color heartColor{};
    std::array<Vector2,6> velocity{};
    std::array<Texture2D,7> textures{};
    std::optional<std::vector<std::string>> pages;
    std::string music;
    std::function<void()> restartMusic;
    int text=LUA_NOREF;
    ~Death() { if(IsWindowReady()) for(auto t:textures) if(t.id) UnloadTexture(t); }
};
Death *get(lua_State *L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&key);
    auto *d=static_cast<Death*>(lua_touserdata(L,-1));lua_pop(L,1);
    return d;
}
int destroy(lua_State *L) {static_cast<Death*>(lua_touserdata(L,1))->~Death();return 0;}
void call(lua_State *L,int args,int results=0) {
    if(lua_pcall(L,args,results,0)==LUA_OK) return;
    std::string error=lua_tostring(L,-1);lua_pop(L,1);
    throw std::runtime_error(error);
}
std::string globalString(lua_State* L,const char *name) {
    lua_getglobal(L,name);const char *s=lua_tostring(L,-1);
    std::string value=s?s:"";lua_pop(L,1);return value;
}
void audioMethod(lua_State *L,const char *api,const char *method) {
    lua_getglobal(L,api);lua_getfield(L,-1,method);lua_remove(L,-2);
}
void setSoulAlpha(lua_State* L,int alpha) {
    pushBattlePlayer(L);
    lua_getfield(L,-1,"sprite");
    lua_pushinteger(L,alpha);lua_setfield(L,-2,"alpha");
    lua_pop(L,2);
}
void begin(lua_State *L,double x,double y,std::optional<std::vector<std::string>> pages,
           const std::string &track,bool battle,Color heartColor) {
    auto *d=get(L);
    if(!d) {
        d=new(lua_newuserdata(L,sizeof(Death)))Death;
        lua_newtable(L);lua_pushcfunction(L,destroy);lua_setfield(L,-2,"__gc");lua_setmetatable(L,-2);
        lua_rawsetp(L,LUA_REGISTRYINDEX,&key);
    } else if(d->active) return;
    d->active=true;d->time=0;d->fade=-1;d->textStarted=false;d->battle=battle;d->revive=false;
    d->returnFade=0;
    auto [cameraX,cameraY]=resetSceneCamera();
    d->x=static_cast<float>(x-cameraX);d->y=480-static_cast<float>(y-cameraY);
    d->jitter={};
    d->heartColor=heartColor;
    d->music=track.empty()?"mus_gameover":track;
    d->pages=std::move(pages);
    for(auto &v:d->velocity) {
        float a=GetRandomValue(0,359)*DEG2RAD;
        float speed=100*std::sqrt(GetRandomValue(1,100)/100.f);
        v={speed*std::cos(a),speed*std::sin(a)};
    }
    if(IsWindowReady()) {
        constexpr const char *names[]={"ut-heart","ut-heart-broken","UI/Battle/heartshard_0","UI/Battle/heartshard_1",
                                      "UI/Battle/heartshard_2","UI/Battle/heartshard_3","UI/spr_gameoverbg_0"};
        for(size_t i=0;i<d->textures.size();++i) {
            if(d->textures[i].id) UnloadTexture(d->textures[i]);
            d->textures[i]={};
            for(const char *global:{"UTPRModRoot","UTPRDefaultRoot"}) {
                auto path=fs::u8path(globalString(L,global))/"Sprites"/(std::string(names[i])+".png");
                if(!fs::is_regular_file(path)) continue;
                d->textures[i]=loadSpriteTexture(path);break;
            }
        }
    }
    if(battle) d->restartMusic=stopMusicForRevival();
    else {audioMethod(L,"NewAudio","StopAll");call(L,0);}
}
void openText(lua_State *L,Death &d) {
    d.textStarted=true;
    if(!d.revive && !d.pages) {
        struct Exchange { const char *openingEn, *openingRu, *replyEn, *replyRu; };
        constexpr Exchange exchanges[]={
            {"I caught a piece.\nIt's still warm.", "Я поймала осколок.\nОн ещё тёплый.",
             "Hold it for me?\nI'll get the rest.", "Подержишь?\nЯ подберу остальные."},
            {"I heard a click.\nWas that you?", "Я слышала щелчок.\nЭто ты?",
             "Press it again.\nI'll follow the sound.", "Нажми ещё раз.\nЯ пойду на звук."},
            {"Give me your hand.\nA little to the left.", "Дай мне руку.\nЧуть левее.",
             "There you are.\nPull us both through.", "Вот ты где.\nТеперь тяни нас обоих."},
            {"I lost count.\nDid you?", "Я сбилась со счёта.\nА ты?",
             "You know what?\nLet's start at one.", "Знаешь что?\nПусть эта будет первой."},
            {"A little red dot.\nSee it?", "Красная точка.\nВидишь?",
             "I took it for a star.\nOh. It's you.", "Я приняла её за звезду.\nА это ты."}
        };
        const auto& exchange=exchanges[GetRandomValue(0,static_cast<int>(std::size(exchanges))-1)];
        const std::string style="[font:uidialog][color:ff0000][voice:v_chara][waitall:2]";
        d.pages=std::vector<std::string>{
            style+uiText("Chara\n","Чара\n")+uiText(exchange.openingEn,exchange.openingRu),
            style+uiText(exchange.replyEn,exchange.replyRu)};
    }
    if(!d.pages || d.pages->empty()) {d.fade=0;return;}
    pushGameOverTextConstructor(L);lua_createtable(L,static_cast<int>(d.pages->size()),0);
    for(size_t i=0;i<d.pages->size();++i) {
        lua_pushstring(L,(*d.pages)[i].c_str());lua_rawseti(L,-2,static_cast<lua_Integer>(i)+1);
    }
    lua_createtable(L,2,0);lua_pushinteger(L,160);lua_rawseti(L,-2,1);
    lua_pushinteger(L,d.revive?332:112);lua_rawseti(L,-2,2);lua_pushinteger(L,320);call(L,3,1);
    d.text=luaL_ref(L,LUA_REGISTRYINDEX);
}
void centered(Texture2D t,float x,float y,Color tint) {
    if(t.id) DrawTexture(t,int(std::round(x-t.width*.5f)),int(std::round(y-t.height*.5f)),tint);
}
bool battleRevivalRequested(lua_State* L) {
    lua_getglobal(L,"revive");
    bool revive=lua_toboolean(L,-1);
    lua_pop(L,1);
    return revive;
}
bool finishScreen(lua_State* L,Death& d,bool skipped) {
    if(d.text!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,d.text);
        lua_getfield(L,-1,"Remove");call(L,0);lua_pop(L,1);
        luaL_unref(L,LUA_REGISTRYINDEX,d.text);d.text=LUA_NOREF;
    }
    stopGameOverAudio();
    if(!d.revive) {audioMethod(L,"NewAudio","StopAll");call(L,0);}
    d.active=false;
    d.musicVolume=1;
    d.returnFade=d.revive && !skipped ? 1 : 0;
    return true;
}
} // namespace

void startOverworldDeathScreen(lua_State *L,double x,double y,
                              std::optional<std::vector<std::string>> pages,const std::string &track) {
    begin(L,x,y,std::move(pages),track,false,{255,0,0,255});
}
void startDeathScreen(lua_State *L,double x,double y) {
    std::optional<std::vector<std::string>> pages;
    lua_getglobal(L,"deathtext");
    if(lua_istable(L,-1)) {
        pages.emplace();
        for(size_t i=1;i<=lua_rawlen(L,-1);++i) {
            lua_rawgeti(L,-1,static_cast<lua_Integer>(i));
            if(lua_isstring(L,-1)) pages->emplace_back(lua_tostring(L,-1));
            lua_pop(L,1);
        }
    } else if(lua_isstring(L,-1)) pages.emplace(1,lua_tostring(L,-1));
    lua_pop(L,1);
    begin(L,x,y,std::move(pages),globalString(L,"deathmusic"),true,battleHeartColor(L));
}
bool deathScreenActive(lua_State *L) {auto d=get(L);return d && d->active;}
bool finishBattleRevival(lua_State* L) {
    auto* d=get(L);
    if(!d || !d->revive) return false;
    auto restart=std::move(d->restartMusic);
    reviveBattlePlayer(L);
    if(restart) restart();
    return true;
}
bool stepDeathScreen(lua_State *L,double dt) {
    auto *d=get(L);
    if(!d || !d->active) return false;
    if(inputState(L,"Menu")==1) {
        if(d->battle && d->time<1) d->revive=battleRevivalRequested(L);
        if(d->revive && d->time<5) setSoulAlpha(L,1);
        return finishScreen(L,*d,true);
    }
    double prior=d->time;
    d->time+=std::max(0.,dt);
    auto crossed=[&](double t) {return prior<t && d->time>=t;};
    if(crossed(1)) {
        playGameOverSound("heartbeatbreaker");
        if(d->battle) {
            setSoulAlpha(L,0);
            d->revive=battleRevivalRequested(L);
        }
    }
    if(d->revive) {
        // The revival clock starts when the heart first breaks, one second after the hit.
        if(d->time>=3.5 && d->time<5)
            d->jitter={float(GetRandomValue(-3,1)),float(GetRandomValue(-1,3))};
        else d->jitter={};
        if(crossed(5.0)) {setSoulAlpha(L,1);playGameOverSound("heartbeatbreaker");}
    } else {
        if(crossed(2.5)) playGameOverSound("heartsplosion");
        if(crossed(4.5)) playGameOverMusic(d->music,d->musicVolume);
    }
    if(!d->textStarted && d->time>=(d->revive?6.0:6.5)) openText(L,*d);
    if(d->text!=LUA_NOREF) {
        stepOnlyText(L,d->text,dt);
        lua_rawgeti(L,LUA_REGISTRYINDEX,d->text);lua_getfield(L,-1,"isactive");
        bool active=lua_toboolean(L,-1);lua_pop(L,2);
        if(!active) {luaL_unref(L,LUA_REGISTRYINDEX,d->text);d->text=LUA_NOREF;d->fade=0;}
    }
    if(d->fade<0) return false;
    d->fade+=dt;
    if(!d->revive && d->fade>=2) fadeGameOverMusic(d->musicVolume-(d->fade-2));
    if(d->fade<3.) return false;
    return finishScreen(L,*d,false);
}
void advanceRevivalFade(lua_State* L,double dt) {
    if(auto* d=get(L)) d->returnFade=std::max(0.,d->returnFade-dt*.5);
}
float revivalFadeOpacity(lua_State* L) {
    const auto* d=get(L);
    return d?static_cast<float>(d->returnFade):0.f;
}
void drawDeathScreen(lua_State *L,void (*drawSprite)(const BattleSpriteView&)) {
    auto *d=get(L);if(!d || !d->active || !IsWindowReady()) return;
    DrawRectangle(0,0,640,480,BLACK);
    bool intact=d->time<1 || (d->revive && d->time>=5);
    if(intact && d->battle) {
        auto soul=deathSoulView(L,d->x,480-d->y);
        if(soul.atlas || std::string_view(soul.image)!="empty") drawSprite(soul);
    } else if(d->revive || d->time<2.5) {
        centered(d->textures[intact?0:1],d->x+d->jitter.x,d->y+d->jitter.y,d->heartColor);
    } else {
        float t=static_cast<float>(d->time-2.5);
        for(size_t i=0;i<d->velocity.size();++i)
            centered(d->textures[2+int(t*5)%4],d->x+t*d->velocity[i].x,d->y+t*d->velocity[i].y+50*t*t,d->heartColor);
        if(d->time>=4.5) {
            float alpha=static_cast<float>(std::clamp((d->time-4.5)*.5,0.,1.));
            if(d->fade>=0) alpha*=static_cast<float>(std::clamp(1.-d->fade*.5,0.,1.));
            if(d->textures[6].id) centered(d->textures[6],320,120,Fade(WHITE,alpha));
            else drawCaptionFont(L,"GAME OVER",181,86,47,"uidamagetext",Fade(WHITE,alpha));
        }
    }
    if(d->text!=LUA_NOREF) drawOnlyText(L,d->text);
    drawCaptionFont(L,uiText("C - Skip","C - Пропустить"),16,450,16,"uidialog",GRAY);
    if(d->revive && d->fade>=0) DrawRectangle(0,0,640,480,Fade(WHITE,float(std::clamp(d->fade*.5,0.,1.))));
}
