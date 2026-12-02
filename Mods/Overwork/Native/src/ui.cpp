#include "ui.hpp"
#include "battle.hpp"
#include "platform.hpp"
#include "profile.hpp"
#include "text_render.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <cmath>
#include <stdexcept>
#include <string>

namespace {
char controllerKey;
void call(lua_State* L,int args,int results) {
    if(lua_pcall(L,args,results,0)==LUA_OK) return;
    const char* reason=lua_tostring(L,-1);
    std::string message=reason?reason:"battle UI failed";lua_pop(L,1);
    throw std::runtime_error(message);
}
void controller(lua_State* L,const char* name) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&controllerKey);
    lua_getfield(L,-1,name);lua_remove(L,-2);
}
// The HUD is composed of the same native sprite and text objects available to mods.
// Keep references and dispatch on the owning Lua state so modifications are visible on both sides.
constexpr const char* uiLayout=R"LUA(
local imageExists, spelling, hudGroup, setHudLayer, copyParent, alignText = ...
local Player=Player
local control={}
local animations=setmetatable({},{__mode="k"})
local function sprite(image,x,y,layer)
    local s=CreateSprite(image,layer or "BelowArena")
    s.SetPivot(0,0); s.MoveTo(x,y)
    return s
end
local function size(sprite,w,h) sprite.Scale(w/sprite.width,h/sprite.height) end
local function attach(child,parent)
    child.SetParent(parent)
    child.SetAnchor(0,0)
    child.MoveTo(0,0)
end
local barImage=imageExists("bar-px") and "bar-px" or "px"
local function bar(x,y,bgName,fillName,w,h)
    local b={}
    b.background=sprite(bgName,x,y)
    b.mask=sprite(barImage,x,y)
    b.fill=sprite(fillName,x,y)
    if b.fill.width~=b.background.width or b.fill.height~=b.background.height then
        b.fill.Remove(); b.mask.Remove(); b.background.Remove()
        error("bar images must have matching dimensions",2)
    end
    attach(b.mask,b.background)
    attach(b.fill,b.mask)
    b.mask.Mask("stencil")
    local value,visible,thickness=1,true,0
    local function layoutFill()
        local width=b.background.width*b.background.xscale
        local height=b.background.height*b.background.yscale
        size(b.mask,width*value,height)
        local fullWidth=width
        if (value<0 or value>1) and b.fill.spritename==barImage and b.mask.spritename==barImage
            and b.background.spritename==barImage then fullWidth=width*value end
        size(b.fill,fullWidth,height)
    end
    function b.Resize(w,h,updateOutline)
        if b.outline and updateOutline~=false then
            local x,y=b.background.absx,b.background.absy
            local width,height=w*b.background.width,h*b.background.height
            size(b.outline,width+2*thickness,height+2*thickness)
            b.background.MoveTo(thickness,thickness)
            b.outline.Move(x-b.background.absx,y-b.background.absy)
        end
        b.background.Scale(w,h)
        layoutFill()
    end
    function b.SetInstant(v,unclamped)
        animations[b]=nil
        value=unclamped and v or math.max(0,math.min(1,v)); layoutFill()
    end
    function b.SetLerp(a,c,d,e)
        local target,time,free
        if type(d)=="number" then
            b.SetInstant(a,e); target,time,free=c,d,e
        else target,time,free=a,c or 60,d end
        if time<=0 then b.SetInstant(target,free);return end
        animations[b]={start=value,target=target,time=time,elapsed=0,free=free}
    end
    function b.SetSprites(bg,fill,mask,outline)
        b.background.Set(bg); b.fill.Set(fill or bg)
        if mask then b.mask.Set(mask) end
        if b.outline and outline then b.outline.Set(outline) end
        b.Resize(1,1)
    end
    function b.SetVisible(show)
        visible=show
        b.background.alpha=show and 1 or 0; b.fill.alpha=show and 1 or 0
        if b.outline then b.outline.alpha=show and 1 or 0 end
    end
    function b.AddOutline(t,r,g,blue)
        if t<0 then error("outline thickness must be nonnegative") end
        if b.outline then b.RemoveOutline() end
        thickness=t
        b.outline=sprite(barImage,b.background.absx-t,b.background.absy-t)
        copyParent(b.outline,b.background)
        b.outline.color={r or 0,g or 0,blue or 0,visible and 1 or 0}
        attach(b.background,b.outline)
        b.background.MoveTo(t,t)
        b.Resize(b.background.xscale,b.background.yscale)
    end
    function b.RemoveOutline()
        if not b.outline then return end
        copyParent(b.background,b.outline)
        b.outline.Remove();b.outline=nil;thickness=0
    end
    function b.Destroy()
        if UI and b==UI.hpbar then error("the player's life bar cannot be destroyed") end
        animations[b]=nil;(b.outline or b.background).Remove()
    end
    b.Resize(w or 1,h or 1)
    return setmetatable(b,{
        __index=function(_,k)
            if k=="currentFill" then return value elseif k=="hasOutline" then return b.outline~=nil
            elseif k=="outlineThickness" then return thickness end
        end,
        __newindex=function(t,k,v)
            if k=="outlineThickness" then if b.outline then thickness=v;b.Resize(b.background.xscale,b.background.yscale) end
            elseif k=="currentFill" or k=="hasOutline" then error("read-only bar field")
            else rawset(t,k,v) end
        end
    })
end
function CreateBar(x,y,w,h)
    local b=bar(x,y,barImage,barImage,w,h or 20)
    b.background.color={1,0,0}; b.fill.color={1,1,0}
    return b
end
function CreateBarWithSprites(x,y,bg,fill) return bar(x,y,bg,fill or bg) end

function control.strikeBar(parent,x,y,width,from,to)
    local b=bar(0,0,barImage,barImage,width,13)
    b.background.color32={64,64,64}
    b.fill.color32={0,255,0}
    b.AddOutline(1)
    b.outline.SetParent(parent)
    b.outline.SetPivot(.5,.5)
    b.outline.SetAnchor(.5,1)
    b.outline.MoveToAbs(x-1,y+19)
    b.SetLerp(from,to,60)
    return b
end

local function trySprite(image,x,y,layer)
    if imageExists(image) then return sprite(image,x,y,layer),image end
    return sprite("empty",x,y,layer),"empty"
end
local function resetLabel(t)
    t.SetFont("uibattlesmall")
    t.HideBubble();t.progressmode="NONE"
    t.color={1,1,1,1}
end
local function label(parent,x,y,limit)
    local t=CreateText("[instant] ",{x,y},limit,"BelowArena")
    resetLabel(t)
    t.SetParent(parent); t.SetAnchor(0,0); t.MoveTo(x,y)
    alignText(t)
    return t
end
local standardNames={"FIGHT","ACT","ITEM","MERCY"}
local names={table.unpack(standardNames)}
local alternateNames={"gifht","cat","tem","mecry"}
local customPaths,callbacks={},{}
local function buttonPath(i)
    if customPaths[i] then return customPaths[i] end
    return "UI/Buttons/"..(spelling and alternateNames[i] or names[i]:lower()).."bt_"
end
local statusSkin
local function hpLabelImage()
    if statusSkin then return statusSkin.label end
    local image=spelling and "UI/spr_phname_0" or "UI/spr_hpname_0"
    return imageExists(image) and image or "empty"
end
local buttons,enabled,normal,active,dx,dy={},{},{},{},{},{}
local concealed={}
local buttonX={0,154,313,467}
local resetX={32,185,355,500}
local selected,atButton,hidden,stopped=1,false,false,false
UI={}
UI.background=trySprite("bg",320,240,"Bottom")
UI.background.SetPivot(.5,.5)
local stats=hudGroup("Stats",30,74)
local hpRect=hudGroup("HPRect",0,0)
attach(hpRect,stats); hpRect.MoveTo(215,0)
local buttonRect=hudGroup("UIRect",321,6)
UI.namelv=label(stats,0,-11,240)
local hpImage=hpLabelImage()
UI.hplabel=sprite(hpImage,0,0)
attach(UI.hplabel,hpRect); UI.hplabel.MoveTo(0,-9)
UI.hpbar=bar(0,0,barImage,barImage,24,20)
attach(UI.hpbar.background,hpRect); UI.hpbar.background.MoveTo(31,-14)
UI.hpbar.background.color={1,0,0};UI.hpbar.fill.color={1,1,0}
UI.hptext=label(hpRect,70,-11,270)
local function createButton(i,name)
    local path=buttonPath(i)
    buttons[i],normal[i]=trySprite(path.."0",0,0)
    attach(buttons[i],buttonRect); buttons[i].MoveTo(buttonX[i],0)
    active[i]=normal[i]=="empty" and "empty" or path.."1"
    UI[name:lower().."btn"]=buttons[i]
    enabled[i],dx[i],dy[i]=true,16,19
end
for i,name in ipairs(names) do createButton(i,name) end
function control.spelling(on)
    spelling=on
    local previousHP=hpImage
    hpImage=hpLabelImage()
    if UI.hplabel.spritename==previousHP then UI.hplabel.Set(hpImage);UI.RepositionHPElements() end
    for i=1,#buttons do
        local previousActive=normal[i]=="empty" and "empty" or normal[i]:sub(1,-2).."1"
        local path=buttonPath(i)
        normal[i]=imageExists(path.."0") and path.."0" or "empty"
        if active[i]==previousActive then active[i]=normal[i]=="empty" and "empty" or path.."1" end
    end
    UI.UpdateButtons()
end
local function findIndex(name)
    for i,n in ipairs(names) do if n==name then return i end end
end
local function index(name)
    return findIndex(name) or error("unknown button "..tostring(name),3)
end
local function setButtonArt(i,name,path,onConfirm)
    assert(imageExists(path.."0") and imageExists(path.."1"),"button requires idle and selected sprites")
    if name~=standardNames[i] or onConfirm~=nil then
        assert(type(onConfirm)=="function","custom button requires a callback")
    end
    customPaths[i],callbacks[i]=path,onConfirm
    normal[i],active[i]=path.."0",path.."1"
end
function UI.ConfigureButton(name,path,x,onConfirm)
    assert(type(name)=="string" and name~="" and type(x)=="number","expected a button name and x position")
    local i=findIndex(name) or #names+1
    setButtonArt(i,name,path,onConfirm)
    resetX[i]=x
    if not buttons[i] then
        names[i],buttonX[i]=name,0
        createButton(i,name)
        buttons[i].alpha=hidden and 0 or 1
    end
    UI.ResetButtonPosition(name)
end
function UI.ReplaceButton(oldName,name,path,onConfirm)
    local i=index(oldName)
    assert(type(name)=="string" and name~="" and not findIndex(name),"expected an unused button name")
    setButtonArt(i,name,path,onConfirm)
    names[i]=name
    UI[oldName:lower().."btn"]=nil
    UI[name:lower().."btn"]=buttons[i]
    UI.UpdateButtons()
end
function control.actions() return names end
function control.activate(i)
    if not callbacks[i] then return false end
    callbacks[i]()
    return true
end
function UI.GetCurrentButton() return names[selected] end
function UI.UpdateButtons()
    for i,button in ipairs(buttons) do
        if button.isactive then
            local image=atButton and i==selected and enabled[i] and active[i] or normal[i]
            if button.spritename~=image then button.Set(image) end
        end
    end
    if atButton and not hidden and buttons[selected].isactive then
        local b=buttons[selected]
        Player.MoveToAbs(b.absx+dx[selected],b.absy+dy[selected],true)
    end
end
function UI.EnableButton(n) enabled[index(n)]=true;UI.UpdateButtons() end
function UI.DisableButton(n) enabled[index(n)]=false;UI.UpdateButtons() end
function UI.SetButtonVisible(name,visible)
    local i=index(name)
    concealed[i]=not visible
    buttons[i].alpha=(hidden or concealed[i]) and 0 or 1
end
function UI.ResetButtonPosition(n,x,y)
    local i=index(n);local b=buttons[i]
    b.MoveToAbs(x==false and b.absx or resetX[i],y==false and b.absy or 6);UI.UpdateButtons()
end
function UI.GetPlayerXPosOnButton(n) return dx[index(n)] end
function UI.GetPlayerYPosOnButton(n) return dy[index(n)] end
function UI.SetPlayerXPosOnButton(n,x) dx[index(n)]=x;UI.UpdateButtons() end
function UI.SetPlayerYPosOnButton(n,y) dy[index(n)]=y;UI.UpdateButtons() end
function UI.ResetPlayerPosOnButton(n,x,y)
    local i=index(n);if x~=false then dx[i]=16 end;if y~=false then dy[i]=19 end
    UI.UpdateButtons()
end
function UI.SetButtonActiveSprite(n,img) active[index(n)]=img;UI.UpdateButtons() end
function UI.ResetButtonActiveSprite(n)
    local i=index(n);active[i]=normal[i]=="empty" and "empty" or normal[i]:sub(1,-2).."1";UI.UpdateButtons()
end
function UI.Hide(h)
    hidden=h
    local a=h and 0 or 1
    for i,b in ipairs(buttons) do if b.isactive then b.alpha=concealed[i] and 0 or a end end
    UI.namelv.alpha=a;UI.hplabel.alpha=a;UI.hptext.alpha=a;UI.hpbar.SetVisible(not h)
end
function UI.StopUpdate(stop) stopped=stop end
local function alignHPValue()
    local b=UI.hpbar.background
    alignText(UI.hptext,b.absx+b.width*b.xscale+(statusSkin and 8 or 14))
end
function UI.RepositionHPElements()
    UI.hpbar.background.absx=UI.hplabel.absx+UI.hplabel.width*UI.hplabel.xscale+8
    alignHPValue()
end
local lastName,lastLV,lastHP,lastMax
local function resetLifeBar()
    local b=UI.hpbar
    b.SetSprites(statusSkin and statusSkin.empty or barImage,statusSkin and statusSkin.full)
    b.background.color=statusSkin and {1,1,1,1} or {1,0,0,1}
    b.fill.color=statusSkin and {1,1,1,1} or {1,1,0,1}
end
local function setStatusText(label,value)
    label.SetText(value)
    if statusSkin and statusSkin.outlineWidth>0 then
        for _,letter in ipairs(label.GetLetters()) do letter.pixeloutlinewidth=statusSkin.outlineWidth end
    end
end
function UI.SetStatusSkin(label,empty,full,textStyle,outlineWidth)
    assert(imageExists(label) and imageExists(empty) and imageExists(full),"missing status sprite")
    local outline=textStyle=="outline"
    local width=outline and (outlineWidth or 1) or 0
    UI.hplabel.pixeloutlinewidth=width
    statusSkin={label=label,empty=empty,full=full,outlineWidth=width}
    hpImage=hpLabelImage()
    UI.hplabel.Set(hpImage)
    resetLifeBar()
    local wordBacking=textStyle~=false and not outline
    alignText(UI.namelv,nil,wordBacking);alignText(UI.hptext,nil,wordBacking)
    lastName,lastLV,lastHP,lastMax=nil,nil,nil,nil
    control.tick(0)
end
function UI.Reset()
    stopped=false; UI.Hide(false)
    if imageExists("bg") then UI.background.Set("bg");UI.background.color={1,1,1,1} end
    size(UI.background,640,480)
    resetLabel(UI.namelv);resetLabel(UI.hptext)
    UI.hplabel.Set(hpImage);UI.hplabel.SetPivot(0,0);UI.hplabel.SetAnchor(0,0);UI.hplabel.Scale(1,1)
    UI.hpbar.RemoveOutline();resetLifeBar()
    UI.hpbar.background.SetPivot(0,0);UI.hpbar.background.SetAnchor(0,0)
    for i,n in ipairs(names) do
        enabled[i]=true;UI.ResetButtonPosition(n);UI.ResetButtonActiveSprite(n);UI.ResetPlayerPosOnButton(n)
    end
    lastName,lastLV,lastHP,lastMax=nil,nil,nil,nil
    control.tick(0)
end
function SetButtonLayer(layer)
    setHudLayer(layer,stats,buttonRect)
end
function control.tick(dt,frozen)
    for b,a in pairs(animations) do
        if frozen or not b.background.isactive then
            animations[b]=nil
        else
            a.elapsed=math.min(a.elapsed+dt*60,a.time)
            b.SetInstant(a.start+(a.target-a.start)*a.elapsed/a.time,a.free)
            if a.elapsed<a.time then animations[b]=a end
        end
    end
    if stopped then return end
    local n,lv,hp,m=Player.name,Player.lv,Player.hp,Player.maxhp
    if n~=lastName or lv~=lastLV then
        local caps={}
        for _,code in utf8.codes(n:upper()) do
            if code>=0x430 and code<=0x44F then code=code-32
            elseif code==0x451 then code=0x401 end
            caps[#caps+1]=utf8.char(code)
        end
        setStatusText(UI.namelv,("[instant]%s  LV %g"):format(table.concat(caps),lv))
        UI.namelv.MoveTo(0,-11); UI.hptext.MoveTo(70,-11)
        local hpX=(utf8.len(n) or #n)>6 and 286 or 215
        hpRect.MoveTo(hpX-(statusSkin and 28 or 0),0)
        if statusSkin then
            local b=UI.hpbar.background
            UI.hplabel.MoveTo(0,-4-math.floor(UI.hplabel.height/2))
            b.MoveTo(UI.hplabel.width+8,-4-math.floor(b.height*b.yscale/2))
            alignHPValue()
        else
            UI.hplabel.MoveTo(0,-9); UI.hpbar.background.MoveTo(31,-14)
        end
    end
    if m~=lastMax then
        if UI.hpbar.background.spritename==barImage then
            UI.hpbar.Resize(math.min(120,math.max(1,m)*1.2),20)
        end
        alignHPValue()
    end
    if hp~=lastHP or m~=lastMax then
        local digits=("%.5f"):format(hp):gsub("0+$",""):gsub("%.$","")
        setStatusText(UI.hptext,("[instant]%s%s / %02d"):format(hp<10 and "0" or "",digits,m))
        UI.hpbar.SetInstant(m>0 and hp/m or 0)
    end
    lastName,lastLV,lastHP,lastMax=n,lv,hp,m
end
function control.select(i,on)
    selected,atButton=i,on; UI.UpdateButtons()
end
function control.enabled(i) return enabled[i] and not concealed[i] end
function control.pick(x,y)
    if hidden then return -1 end
    for i,b in ipairs(buttons) do
        if control.enabled(i) and b.isactive and b.alpha>0 and x>=b.absx and y>=b.absy
            and x<b.absx+b.width*b.xscale and y<b.absy+b.height*b.yscale then return i-1 end
    end
    return -1
end
control.tick(0)
return control
)LUA";
}
void registerBattleUI(lua_State* L) {
    if(luaL_loadstring(L,uiLayout)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    lua_pushcfunction(L,[](lua_State* l){lua_pushboolean(l,hasBattleSprite(l,luaL_checkstring(l,1)));return 1;});
    lua_pushboolean(L,sceneSpellingMode(L));
    lua_pushcfunction(L,createHudGroup);lua_pushcfunction(L,setHudLayer);
    lua_pushcfunction(L,copySpriteParent);lua_pushcfunction(L,alignHudText);
    call(L,6,1);lua_rawsetp(L,LUA_REGISTRYINDEX,&controllerKey);
}
void updateBattleSpelling(lua_State* L) {
    controller(L,"spelling");lua_pushboolean(L,sceneSpellingMode(L));call(L,1,0);
}
void stepBattleUI(lua_State* L,double dt,bool frozen) {
    controller(L,"tick");lua_pushnumber(L,dt);lua_pushboolean(L,frozen);call(L,2,0);
}
int createStrikeBar(lua_State* L,int parent,double x,double bottom,double width,double from,double to) {
    controller(L,"strikeBar");
    lua_pushvalue(L,parent);
    for(double number:{x,bottom,width,from,to}) lua_pushnumber(L,number);
    call(L,6,1);
    return luaL_ref(L,LUA_REGISTRYINDEX);
}
void syncBattleSelection(lua_State* L,int button,bool onButton) {
    controller(L,"select");lua_pushinteger(L,button+1);lua_pushboolean(L,onButton);call(L,2,0);
}
std::vector<std::string> battleActionNames(lua_State* L) {
    controller(L,"actions");call(L,0,1);
    std::vector<std::string> names;
    const int count=static_cast<int>(lua_rawlen(L,-1));
    names.reserve(count);
    for(int i=1;i<=count;++i) {
        lua_geti(L,-1,i);names.emplace_back(lua_tostring(L,-1));lua_pop(L,1);
    }
    lua_pop(L,1);
    return names;
}
bool activateCustomBattleButton(lua_State* L,int button) {
    controller(L,"activate");lua_pushinteger(L,button+1);call(L,1,1);
    bool handled=lua_toboolean(L,-1);lua_pop(L,1);return handled;
}
bool battleButtonEnabled(lua_State* L,int button) {
    controller(L,"enabled");lua_pushinteger(L,button+1);call(L,1,1);
    bool ok=lua_toboolean(L,-1);lua_pop(L,1);return ok;
}
int clickedBattleButton(lua_State* L) {
    if(!IsWindowReady() || !IsMouseButtonPressed(MOUSE_BUTTON_LEFT)) return -1;
    controller(L,"pick");lua_pushnumber(L,logicalMouseX());lua_pushnumber(L,logicalMouseY());call(L,2,1);
    int button=static_cast<int>(lua_tointeger(L,-1));lua_pop(L,1);return button;
}

