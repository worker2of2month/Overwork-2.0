#include "platform.hpp"
#include "png_image.hpp"
#include "input.hpp"
#include "death.hpp"
#include "settings.hpp"
#include "battle.hpp"
#include "masks.hpp"
#include "encounter.hpp"
#include "shaders.hpp"
#include "shop.hpp"
#include "travel.hpp"
#include "text_render.hpp"
#include "screenshot.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <rlgl.h>
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>

namespace fs = std::filesystem;
namespace {
// Developer aid: UTPR_CAPTURE_DIR=<folder> saves every UTPR_CAPTURE_EVERY-th
// scene frame (default 30) as a PNG, for reviewing attacks without a recorder.
void captureFrame() {
    static const char* dir = std::getenv("UTPR_CAPTURE_DIR");
    if (!dir || !*dir) return;
    static const int every = [] {
        const char* value = std::getenv("UTPR_CAPTURE_EVERY");
        const int n = value ? std::atoi(value) : 0;
        return n > 0 ? n : 30;
    }();
    static int frame = 0;
    if (frame++ % every) return;
    rlDrawRenderBatchActive();
    Image image = LoadImageFromScreen();
    char name[32];
    std::snprintf(name, sizeof name, "/frame%05d.png", frame - 1);
    ExportImage(image, (std::string(dir) + name).c_str());
    UnloadImage(image);
}
struct Clock {
    double time = 0, waveTime=0, dt = 1.0/60, scale = 1;
    int frame = 0;
    bool wave = false;
} clockState;
bool hasWindow = false;
utpr::input::Frame inputFrame;
std::map<std::string,Texture2D> textures;
Texture2D arenaBorder{};
fs::path modSprites, defaultSprites;
void captureHeldActions() {
    hasWindow=IsWindowReady();
    inputFrame.sample(utpr::input::pollButtons(hasWindow),true);
}

int timeRead(lua_State* L) {
    const auto key = luaL_checkstring(L,2);
    if (!strcmp(key,"time")) lua_pushnumber(L,clockState.time);
    else if (!strcmp(key,"dt")) lua_pushnumber(L,clockState.dt);
    else if (!strcmp(key,"mult")) lua_pushnumber(L,clockState.dt*60);
    else if (!strcmp(key,"wave")) lua_pushnumber(L,waveElapsedSeconds());
    else if (!strcmp(key,"frameCount")) lua_pushinteger(L,clockState.frame);
    else if (!strcmp(key,"timeScale")) lua_pushnumber(L,clockState.scale);
    else lua_pushnil(L);
    return 1;
}
int timeWrite(lua_State* L) {
    const char* key = luaL_checkstring(L,2);
    if (strcmp(key,"timeScale")) return luaL_error(L,"cannot write Time.%s",key);
    double scale = luaL_checknumber(L,3);
    if (scale < 0 || !std::isfinite(scale)) return luaL_error(L,"timeScale must be finite and non-negative");
    clockState.scale = scale;
    return 0;
}

int getKey(lua_State* L) {
    const char* name=luaL_checkstring(L,1);
    const auto code=utpr::input::keyCode(name);
    if(!code) return luaL_error(L,"unsupported key '%s'",name);
    lua_pushinteger(L,inputFrame.key(*code));
    return 1;
}
int inputRead(lua_State* L) {
    const char* key=luaL_checkstring(L,2);
    if(auto state=inputFrame.action(key,activeSettings().wasd)) {
        lua_pushinteger(L,*state);
        return 1;
    }
    if (!strcmp(key,"GetKey")) lua_pushcfunction(L,getKey);
    else if (!strcmp(key,"MousePosX")) lua_pushinteger(L,hasWindow ? logicalMouseX() : 0);
    else if (!strcmp(key,"MousePosY")) lua_pushinteger(L,hasWindow ? logicalMouseY() : 0);
    else if (!strcmp(key,"MousePosAbsX")) lua_pushinteger(L,hasWindow?absoluteMouseX():0);
    else if (!strcmp(key,"MousePosAbsY")) lua_pushinteger(L,hasWindow?absoluteMouseY():0);
    else if (!strcmp(key,"MouseScroll") || !strcmp(key,"mouseScroll")) lua_pushnumber(L,hasWindow ? GetMouseWheelMoveV().y : 0);
    else if (!strcmp(key,"IsMouseInWindow") || !strcmp(key,"isMouseInWindow")) lua_pushboolean(L,hasWindow && mouseInGameView());
    else lua_pushnil(L);
    return 1;
}
int readonly(lua_State* L) { return luaL_error(L,"read-only field"); }

void object(lua_State* L,const char* name,lua_CFunction read,lua_CFunction write) {
    lua_newtable(L);
    lua_newtable(L);
    lua_pushcfunction(L,read); lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,write); lua_setfield(L,-2,"__newindex");
    lua_setmetatable(L,-2);
    lua_setglobal(L,name);
}
int globalGet(lua_State* L) {
    luaL_checktype(L,1,LUA_TSTRING);
    lua_settop(L,1);
    lua_rawget(L,lua_upvalueindex(1));
    return 1;
}
int globalSet(lua_State* L) {
    luaL_checktype(L,1,LUA_TSTRING);
    lua_settop(L,2);
    if (lua_toboolean(L,lua_upvalueindex(2)) && lua_type(L,2)>LUA_TSTRING)
        return luaL_error(L,"expected nil, boolean, number or string");
    lua_rawset(L,lua_upvalueindex(1));
    return 0;
}
void globals(lua_State* L,const char* getter,const char* setter,bool primitive) {
    lua_newtable(L);
    lua_pushvalue(L,-1); lua_pushcclosure(L,globalGet,1); lua_setglobal(L,getter);
    lua_pushboolean(L,primitive); lua_pushcclosure(L,globalSet,2); lua_setglobal(L,setter);
}
Texture2D texture(const char* name) {
    auto [it,inserted] = textures.try_emplace(name,Texture2D{});
    if (inserted) {
        auto file=relativeSpriteFile(name);
        if(file.empty()) return {};
        for (const auto* dir : {&modSprites,&defaultSprites}) {
            auto path = *dir/file;
            if (fs::is_regular_file(path)) {
                it->second = loadSpriteTexture(path);
                break;
            }
        }
    }
    return it->second;
}
void drawSprite(const BattleSpriteView& s) {
    Texture2D tex{};
    if(s.atlas) {
        loadFontTexture(*s.atlasTexture,*s.atlas);
        tex=*s.atlasTexture;
        if(!tex.id) return;
    } else tex=texture(s.image);
    Color color{spriteColorByte(s.r),spriteColorByte(s.g),spriteColorByte(s.b),spriteColorByte(s.alpha)};
    bool bound=beginObjectShader(s.shader,tex);
    const auto& m=s.basis;
    const int radius=s.pixelOutlineWidth;
    const int diameter=2*radius+1;
    rlCheckRenderBatchLimit(4*diameter*diameter);
    rlSetTexture(tex.id?tex.id:rlGetTextureIdDefault());
    rlBegin(RL_QUADS);
    rlNormal3f(0,0,1);
    auto vertex=[&](float u,float v,int dx,int dy) {
        double x=(u-s.xpivot)*s.width;
        double y=(1.-v-s.ypivot)*s.height;
        if(s.atlas && s.region.width>0) rlTexCoord2f((s.region.x+u*s.region.width)/tex.width,
                                 1-(s.region.y+(1-v)*s.region.height)/tex.height);
        else rlTexCoord2f(u,v);
        rlVertex2f(float(s.x+m[0]*x+m[2]*y+dx),float(480-s.y-m[1]*x-m[3]*y+dy));
    };
    bool mirrored=m[0]*m[3]<m[1]*m[2];
    auto quad=[&](int dx,int dy) {
        vertex(0,0,dx,dy);
        vertex(mirrored?1.f:0.f,mirrored?0.f:1.f,dx,dy);
        vertex(1,1,dx,dy);
        vertex(mirrored?0.f:1.f,mirrored?1.f:0.f,dx,dy);
    };
    if(radius>0) {
        rlColor4ub(0,0,0,color.a);
        for(int dy=-radius;dy<=radius;++dy)
            for(int dx=-radius;dx<=radius;++dx)
                if(dx || dy) quad(dx,dy);
    }
    rlColor4ub(color.r,color.g,color.b,color.a);
    quad(0,0);
    rlEnd();
    rlSetTexture(0);
    if(bound) endObjectShader();
}
void paintMask(const BattleSpriteView& sprite,SpriteMask mode,bool entering) {
    if(mode==SpriteMask::OpenArena) {
        updateSpriteMask(sprite,SpriteMask::Box,entering,[](const BattleSpriteView& arena) {
            drawSprite(arena);
            fillBattleViewAbove(arena.y+arena.height/2);
        });
    } else updateSpriteMask(sprite,mode,entering,drawSprite);
}
void drawParticles(const char* name,const BattleParticle* points,size_t count) {
    unsigned id=name?texture(name).id:rlGetTextureIdDefault();
    if(!id)return;
    for(size_t start=0;start<count;start+=1024) {
        size_t end=std::min(count,start+1024);
        rlCheckRenderBatchLimit(int(4*(end-start)));rlSetTexture(id);rlBegin(RL_QUADS);
        for(size_t i=start;i<end;++i) {
            const auto& p=points[i];float h=p.size*.5f,x=p.x,y=480-p.y;
            rlColor4ub(p.color.r,p.color.g,p.color.b,p.color.a);
            rlTexCoord2f(0,0);rlVertex2f(x-h,y-h);
            rlTexCoord2f(0,1);rlVertex2f(x-h,y+h);
            rlTexCoord2f(1,1);rlVertex2f(x+h,y+h);
            rlTexCoord2f(1,0);rlVertex2f(x+h,y-h);
        }
        rlEnd();rlSetTexture(0);
    }
}
void drawArena(double cx,double cy,double w,double h,const std::array<double,4>& tint,bool border) {
    auto color=[](const std::array<double,4>& c) {
        return Color{spriteColorByte(c[0]),spriteColorByte(c[1]),spriteColorByte(c[2]),spriteColorByte(c[3])};
    };
    const float left=float(cx-w/2),top=float(480-cy-h/2);
    const Rectangle inner{left,top,float(w),float(h)};
    if(!border) { DrawRectangleRec(inner,color(tint)); return; }
    // The arena sprite is a bilinear 25x25 nine-slice with a hollow 15x15 center.
    if(!arenaBorder.id) {
        Image image=GenImageColor(25,25,WHITE);
        ImageDrawRectangle(&image,5,5,15,15,Color{255,255,255,0});
        arenaBorder=LoadTextureFromImage(image);
        UnloadImage(image);
        SetTextureFilter(arenaBorder,TEXTURE_FILTER_BILINEAR);
        SetTextureWrap(arenaBorder,TEXTURE_WRAP_CLAMP);
    }
    const float source[]={0,5,20,25};
    const float xs[]={left-5,left,left+inner.width,left+inner.width+5};
    const float ys[]={top-5,top,top+inner.height,top+inner.height+5};
    for(int y=0;y<3;++y) for(int x=0;x<3;++x) {
        if(x==1 && y==1) continue;
        DrawTexturePro(arenaBorder,{source[x],25-source[y+1],source[x+1]-source[x],source[y]-source[y+1]},
                       {xs[x],ys[y],xs[x+1]-xs[x],ys[y+1]-ys[y]}, {},0,color(tint));
    }
}
}

void registerPlatform(lua_State* L,bool wave) {
    lua_register(L,"GetLanguage",[](lua_State* state) {
        lua_pushstring(state,uiText("en","ru"));
        return 1;
    });
    const auto elapsed=clockState.time;
    const auto frame=clockState.frame;
    clockState = Clock{};
    clockState.time=elapsed; clockState.frame=frame;
    clockState.wave = wave;
    captureHeldActions();
    object(L,"Time",timeRead,timeWrite);
    object(L,"Input",inputRead,readonly);
    globals(L,"GetGlobal","SetGlobal",false);
    lua_pushboolean(L,1); lua_setglobal(L,"isCYF");
    lua_pushliteral(L,"0.6.6"); lua_setglobal(L,"CYFversion");
    lua_pushinteger(L,1); lua_setglobal(L,"LTSversion");
    lua_pushboolean(L,0); lua_setglobal(L,"isRetro");
    lua_pushboolean(L,0); lua_setglobal(L,"safe");
#ifdef _WIN32
    lua_pushboolean(L,1);
#else
    lua_pushboolean(L,0);
#endif
    lua_setglobal(L,"windows");
    lua_getglobal(L,"print"); lua_setglobal(L,"DEBUG");
}
double advanceClock(lua_State*, double elapsed) {
    beginDisplayFrame();
    clockState.dt = elapsed*clockState.scale;
    clockState.time += clockState.dt;
    if(clockState.wave) clockState.waveTime+=clockState.dt;
    ++clockState.frame;
    return clockState.dt;
}
void resetWaveClock(bool active) {
    clockState.wave=active; clockState.waveTime=0;
}
double waveElapsedSeconds() {
    return clockState.wave ? clockState.waveTime : -1.;
}
std::function<void()> suspendClock() {
    return [saved=clockState]() {
        auto elapsed=clockState.time; auto frame=clockState.frame;
        clockState=saved; clockState.time=elapsed; clockState.frame=frame;
        captureHeldActions();
    };
}
void updateInput(lua_State*,bool window) {
    hasWindow = window;
    inputFrame.sample(utpr::input::pollButtons(window));
}
int inputState(lua_State* L,const char* name) {
    lua_getglobal(L,"Input");
    int v=0;
    if(lua_istable(L,-1) || lua_isuserdata(L,-1)) {
        lua_getfield(L,-1,name); v=static_cast<int>(lua_tointeger(L,-1)); lua_pop(L,1);
    }
    lua_pop(L,1);
    return v;
}
int slowWalkState(lua_State* L) {
    if(int x=inputFrame.key('x')) return x;
    if(inputFrame.key(304) || inputFrame.key(303)) return 0;
    return inputState(L,"Cancel");
}
void showScene(lua_State* L,const fs::path& mod,const fs::path& defaults,bool battle,bool encounter,bool shop) {
    lua_getglobal(L,"UTPRModRoot");
    modSprites=(lua_isstring(L,-1)?fs::u8path(lua_tostring(L,-1)):mod)/"Sprites";
    lua_pop(L,1);
    defaultSprites = defaults/"Sprites";
    BeginDrawing();
    if(deathScreenActive(L)) {
        ClearBackground(BLACK);beginView();drawDeathScreen(L,drawSprite);endView(L);screenshotOverlay(L);drawSettingsOverlay();EndDrawing();return;
    }
    bool offscreen=beginScreenShader(L);
    ClearBackground(BLACK);
    beginView();
    if(!battle && !shop) drawOverworld(L);
    visitBattleScene(L,battle?drawArena:nullptr,drawSprite,paintMask,[&](const SceneLayer& layer) {
        if(!layer.projectile && layer.name=="Top") {
            if(encounter)drawEncounter(L);
        }
        drawDialogueLayer(L,layer);
        if(shop && !layer.projectile && layer.name=="BelowUI") drawShop(L);
    },drawParticles);
    if(!battle && !shop) drawOverworldOverlay(L);
    endView(L);
    if(offscreen) endScreenShader(L);
    if(encounter) {
        float alpha=revivalFadeOpacity(L);
        if(alpha>0) DrawRectangle(0,0,GetScreenWidth(),GetScreenHeight(),Fade(WHITE,alpha));
    }
    if(!battle) {
        float alpha=sceneFadeOpacity(L);
        if(alpha>0) DrawRectangle(0,0,GetScreenWidth(),GetScreenHeight(),Fade(BLACK,alpha));
    }
    screenshotOverlay(L);
    captureFrame();
    drawSettingsOverlay();
    EndDrawing();
}
void drawMapSprite(lua_State* L,int spriteIndex,double cameraLeft,double cameraBottom) {
    rlPushMatrix();
    rlTranslatef(float(-cameraLeft),float(cameraBottom),0);
    visitMapSprite(L,spriteIndex,drawSprite,paintMask,drawParticles);
    rlPopMatrix();
}
void releaseTextures() {
    if(arenaBorder.id) { UnloadTexture(arenaBorder); arenaBorder={}; }
    releaseSpriteMasks();
    for (auto& entry:textures) if (entry.second.id) UnloadTexture(entry.second);
    textures.clear();
}
void drawLetterSprites(lua_State* L,const LetterSprites& letters) {visitLetterSprites(L,letters,drawSprite);}
void loadFontTexture(Texture2D& texture,const fs::path& image) {
    if(texture.id || image.empty()) return;
    texture=loadSpriteTexture(image);
    if(texture.id) SetTextureFilter(texture,TEXTURE_FILTER_POINT);
}
void maskTextParent(lua_State* L,int parentIndex,bool entering) {
    visitParentSpriteMasks(L,parentIndex,paintMask,entering);
}
void changeModRoot(lua_State* L,const fs::path& root) {
    lua_getglobal(L,"UTPRModRoot");
    bool same=lua_isstring(L,-1) && fs::u8path(lua_tostring(L,-1))==root;
    lua_pop(L,1);
    if(same) return;
    releaseTextures();
    changeSpriteMod(L,root);
    changeShaderMod(L,root);
    changeAudioMod(root);
    lua_getglobal(L,"UTPRDefaultRoot");
    setScriptRoots(L,root,fs::u8path(lua_tostring(L,-1)));
    lua_pop(L,1);
    registerFiles(L,root);
    lua_pushstring(L,root.u8string().c_str()); lua_setglobal(L,"UTPRModRoot");
}
