#include <lua.hpp>
#include "shaders.hpp"
#include "text_render.hpp"
#include "settings.hpp"
#include "platform.hpp"
#include "death.hpp"
#include <functional>
#include <raylib.h>
#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <string>
#include <utility>

namespace {
struct ScreenShake {
    double duration=0,frames=0,amplitude=0,x=0,y=0;
    bool fade=true,startedThisFrame=false,stopping=false;
};
struct Display {
    lua_State* map=nullptr;
    double x=0,y=0,debugX=620,debugY=480;
    ScreenShake shake;
    int width=640,height=480,windowX=0,windowY=0;
    bool wide=false,quit=false,debug=false,follow=true,overworld=false;
    std::string title="UTPRmaster",message;
} view;
int monitorWidth() { return IsWindowReady()?GetMonitorWidth(GetCurrentMonitor()):view.width; }
int monitorHeight() { return IsWindowReady()?GetMonitorHeight(GetCurrentMonitor()):view.height; }
float scale() {
    if(!IsWindowReady()) return 1;
    return std::min(GetScreenWidth()/640.f,GetScreenHeight()/480.f);
}
Vector2 margin() {
    float s=scale();
    return {(GetScreenWidth()-640*s)/2,(GetScreenHeight()-480*s)/2};
}
bool resize(int w,int h) {
    if(view.overworld || w<=0 || h<=0 || (IsWindowReady() && (w>monitorWidth() || h>monitorHeight()))) return false;
    view.width=w; view.height=h;
    if(IsWindowReady() && !gameFullscreen()) SetWindowSize(w,h);
    return true;
}
int winX() { return IsWindowReady()?int(GetWindowPosition().x):view.windowX; }
int winY() { return IsWindowReady()?monitorHeight()-int(GetWindowPosition().y)-GetScreenHeight():view.windowY; }
void moveWindow(int x,int y) {
    view.windowX=x; view.windowY=y;
    if(IsWindowReady()) SetWindowPosition(x,monitorHeight()-y-GetScreenHeight());
}
bool mapCameraActive() {return view.map && !deathScreenActive(view.map);}
std::pair<double,double> cameraPosition() {
    if(mapCameraActive()) return overworldCameraPosition(view.map);
    return {view.x,view.y};
}
int get(lua_State* L) {
    const char* name=luaL_checkstring(L,2);
    if(!strcmp(name,"ScreenShader")) pushScreenShader(L);
    else if(!strcmp(name,"cameraX")) lua_pushnumber(L,cameraPosition().first);
    else if(!strcmp(name,"cameraY")) lua_pushnumber(L,cameraPosition().second);
    else if(!strcmp(name,"debuggerX")) lua_pushnumber(L,view.debugX-view.x);
    else if(!strcmp(name,"debuggerY")) lua_pushnumber(L,view.debugY-view.y);
    else if(!strcmp(name,"debuggerAbsX")) lua_pushnumber(L,view.debugX);
    else if(!strcmp(name,"debuggerAbsY")) lua_pushnumber(L,view.debugY);
    else if(!strcmp(name,"isDebuggerAttachedToCamera")) lua_pushboolean(L,view.follow);
    else if(!strcmp(name,"FullScreen")) lua_pushboolean(L,gameFullscreen());
    else if(!strcmp(name,"WindowWidth")) lua_pushinteger(L,IsWindowReady()?GetScreenWidth():view.width);
    else if(!strcmp(name,"WindowHeight")) lua_pushinteger(L,IsWindowReady()?GetScreenHeight():view.height);
    else if(!strcmp(name,"MonitorWidth") || !strcmp(name,"ScreenWidth")) lua_pushinteger(L,monitorWidth());
    else if(!strcmp(name,"MonitorHeight") || !strcmp(name,"ScreenHeight")) lua_pushinteger(L,monitorHeight());
    else if(!strcmp(name,"WindowName")) lua_pushstring(L,view.title.c_str());
    else if(!strcmp(name,"WindowX")) lua_pushinteger(L,winX());
    else if(!strcmp(name,"WindowY")) lua_pushinteger(L,winY());
    else if(!strcmp(name,"MachineName")) {
        const char* user=std::getenv("USERNAME"); if(!user) user=std::getenv("USER");
        lua_pushstring(L,user?user:"");
    } else if(!strcmp(name,"OSType")) {
#ifdef _WIN32
        lua_pushliteral(L,"Windows");
#elif defined(__APPLE__)
        lua_pushliteral(L,"Mac");
#else
        lua_pushliteral(L,"Linux");
#endif
    } else lua_pushnil(L);
    return 1;
}
void camera(double x,double y) {
    if(view.follow) { view.debugX+=x-view.x; view.debugY+=y-view.y; }
    view.x=x; view.y=y;
}
void moveCamera(double dx,double dy) {
    if(mapCameraActive()) moveOverworldCamera(view.map,dx,dy);
    else camera(view.x+dx,view.y+dy);
}
void sampleShake() {
    auto& s=view.shake;
    const double amplitude=s.amplitude*(s.fade?1-s.frames/s.duration:1);
    auto offset=[amplitude]() { return amplitude*(GetRandomValue(0,65535)/32767.5-1); };
    double x=offset(),y=offset();
    moveCamera(x-s.x,y-s.y);
    s.x=x; s.y=y; ++s.frames;
}
int set(lua_State* L) {
    const char* name=luaL_checkstring(L,2);
    if(!strcmp(name,"cameraX")) moveCamera(luaL_checknumber(L,3)-cameraPosition().first,0);
    else if(!strcmp(name,"cameraY")) moveCamera(0,luaL_checknumber(L,3)-cameraPosition().second);
    else if(!strcmp(name,"debuggerAbsX")) view.debugX=float(luaL_checknumber(L,3));
    else if(!strcmp(name,"debuggerAbsY")) view.debugY=float(luaL_checknumber(L,3));
    else if(!strcmp(name,"debuggerX")) view.debugX=view.x+float(luaL_checknumber(L,3));
    else if(!strcmp(name,"debuggerY")) view.debugY=view.y+float(luaL_checknumber(L,3));
    else if(!strcmp(name,"isDebuggerAttachedToCamera")) view.follow=lua_toboolean(L,3);
    else if(!strcmp(name,"FullScreen")) {
        setGameFullscreen(lua_toboolean(L,3));
    } else if(!strcmp(name,"WindowWidth")) resize(int(luaL_checkinteger(L,3)),view.height);
    else if(!strcmp(name,"WindowHeight")) resize(view.width,int(luaL_checkinteger(L,3)));
    else if(!strcmp(name,"WindowName")) {
        view.title=luaL_checkstring(L,3); if(IsWindowReady()) SetWindowTitle(view.title.c_str());
    } else if(!strcmp(name,"WindowX")) moveWindow(int(luaL_checkinteger(L,3)),winY());
    else if(!strcmp(name,"WindowY")) moveWindow(winX(),int(luaL_checkinteger(L,3)));
    else return luaL_error(L,"read-only or unknown Misc field: %s",name);
    return 0;
}
int method(lua_State* L) {
    const char* name=lua_tostring(L,lua_upvalueindex(1));
    if(!strcmp(name,"StopShake")) view.shake.stopping=true;
    else if(!strcmp(name,"ShakeScreen")) {
        const double duration=luaL_checknumber(L,1),amplitude=luaL_optnumber(L,2,3);
        if(!activeSettings().screenShake || view.shake.duration>0 || !(duration>0)) return 0;
        view.shake.duration=duration;
        view.shake.amplitude=amplitude;
        view.shake.fade=lua_isnoneornil(L,3)||lua_toboolean(L,3);
        view.shake.startedThisFrame=true;
        view.shake.stopping=false;
        sampleShake();
    } else if(!strcmp(name,"ResetCamera")) {
        if(mapCameraActive()) resetOverworldCamera(view.map);
        else camera(0,0);
    }
    else if(!strcmp(name,"DestroyWindow")) view.quit=true;
    else if(!strcmp(name,"SetWideFullscreen")) view.wide=lua_toboolean(L,1);
    else {
        float x=float(luaL_checknumber(L,1)),y=float(luaL_checknumber(L,2));
        if(!strcmp(name,"ResizeWindow")) { lua_pushboolean(L,resize(int(x),int(y))); return 1; }
        if(!strcmp(name,"MoveCamera")) moveCamera(x,y);
        else if(!strcmp(name,"MoveCameraTo")) {
            auto [cx,cy]=cameraPosition();
            moveCamera(x-cx,y-cy);
        }
        else if(!strcmp(name,"MoveWindow")) moveWindow(winX()+int(x),winY()+int(y));
        else if(!strcmp(name,"MoveWindowTo")) moveWindow(int(x),int(y));
        else if(!strcmp(name,"MoveDebugger")) { view.debugX+=x; view.debugY+=y; }
        else if(!strcmp(name,"MoveDebuggerTo")) { view.debugX=view.x+x; view.debugY=view.y+y; }
        else { view.debugX=x; view.debugY=y; }
    }
    return 0;
}
}
void registerDisplay(lua_State* L,bool overworld,bool shop) {
    view=Display{}; view.overworld=overworld;
    if(overworld && !shop) view.map=L;
    view.width=640*activeSettings().scale;
    view.height=480*activeSettings().scale;
    lua_newtable(L);
    for(auto name:{"MoveCamera","MoveCameraTo","ResetCamera","ShakeScreen","StopShake","ResizeWindow","SetWideFullscreen",
                   "DestroyWindow","MoveWindow","MoveWindowTo","MoveDebugger","MoveDebuggerTo","MoveDebuggerToAbs"}) {
        lua_pushstring(L,name); lua_pushcclosure(L,method,1); lua_setfield(L,-2,name);
    }
    lua_newtable(L);
    lua_pushcfunction(L,get); lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,set); lua_setfield(L,-2,"__newindex");
    lua_setmetatable(L,-2); lua_setglobal(L,"Misc");
    lua_register(L,"EnableDebugger",[](lua_State* s){view.debug=lua_toboolean(s,1);return 0;});
    lua_register(L,"DEBUG",[](lua_State* s){
        size_t length; const char* text=luaL_tolstring(s,1,&length);
        view.message.assign(text,length); view.debug=true;
        lua_getglobal(s,"print"); lua_pushvalue(s,1); lua_call(s,1,0); return 0;
    });
}
bool displayClosed() { return view.quit; }
void beginDisplayFrame() { view.shake.startedThisFrame=false; }
void clearScreenShake() {
    moveCamera(-view.shake.x,-view.shake.y);
    view.shake={};
}
std::pair<double,double> resetSceneCamera() {
    std::pair<double,double> offset{view.x,view.y};
    view.shake={};
    camera(0,0);
    return offset;
}
void finishDisplayFrame() {
    const auto& s=view.shake;
    if(s.duration==0 || s.startedThisFrame) return;
    if(s.stopping || s.frames>=s.duration) clearScreenShake();
    else sampleShake();
}
std::function<void()> suspendDisplay() {
    return [saved=view]() {
        bool quit=view.quit; view=saved; view.quit|=quit;
        if(IsWindowReady()) SetWindowTitle(view.title.c_str());
    };
}
double battleViewTop() { return 480.0 + view.y; }
void fillBattleViewAbove(double y) {
    // Match beginView's camera and margins, including widescreen and shake.
    const auto offset=margin();
    const float zoom=scale();
    const float top=float(-view.y)-offset.y/zoom;
    const float height=float(480-y)-top;
    if(height>0) DrawRectangleRec({float(view.x)-offset.x/zoom,top,GetScreenWidth()/zoom,height},WHITE);
}
void beginView() {
    auto offset=margin(); float zoom=scale();
    if(!(view.wide && gameFullscreen()))
        BeginScissorMode(int(offset.x),int(offset.y),int(640*zoom),int(480*zoom));
    Camera2D camera2d{offset,{float(view.x),-float(view.y)},0,zoom};
    BeginMode2D(camera2d);
}
void endView(lua_State* L) {
    if(view.debug && !view.message.empty()) {
        int x=int(view.debugX)-320,y=480-int(view.debugY);
        DrawRectangle(x,y,320,140,Color{0,0,0,190});
        drawCaptionFont(L,view.message.c_str(),x+5,y+5,17,"uidialog",WHITE);
    }
    EndMode2D();
    if(!(view.wide && gameFullscreen())) EndScissorMode();
}
int logicalMouseX() { return int((GetMouseX()-margin().x)/scale()); }
int logicalMouseY() { return 479-int((GetMouseY()-margin().y)/scale()); }
int absoluteMouseX() { return int(GetMouseX()/scale()); }
int absoluteMouseY() { return int((GetScreenHeight()-1-GetMouseY())/scale()); }
bool mouseInGameView() {
    if(!IsCursorOnScreen())return false;
    if(view.wide && gameFullscreen())return true;
    return logicalMouseX()>=0 && logicalMouseX()<640 && logicalMouseY()>=0 && logicalMouseY()<480;
}
