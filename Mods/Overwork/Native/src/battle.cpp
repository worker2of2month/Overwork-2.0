#include "battle.hpp"
#include "asgore_checkpoint.hpp"
#include "png_image.hpp"
#include "script.hpp"
#include "battle_stats.hpp"
#include "inventory.hpp"
#include "shaders.hpp"
#include "travel.hpp"
#include "encounter.hpp"
#include "death.hpp"
#include "platform.hpp"
#include <lua.hpp>
#include <raylib.h>

#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <limits>
#include <memory>
#include <new>
#include <random>
#include <stdexcept>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace {
constexpr double pi = 3.14159265358979323846;
const char *handleMeta = "utpr.battle.handle", *stateMeta = "utpr.battle.state";
char stateKey, spriteKey, envKey, hitKey, shaderKey;
bool playerDefenseEnabled=false;

struct Point { double x = 0, y = 0; };
struct Transform {
    double a = 1, b = 0, c = 0, d = 1, x = 0, y = 0;
    Point apply(double u, double v) const { return {x + a*u + c*v, y + b*u + d*v}; }
    Point inverse(Point p) const {
        const double det = a*d - b*c;
        if (det == 0) return {};
        return {(d*(p.x-x)-c*(p.y-y))/det, (a*(p.y-y)-b*(p.x-x))/det};
    }
};
// Unity stores world rotation separately from the dimensions of a UI rectangle.
struct Basis {
    double m[3][3]={{1,0,0},{0,1,0},{0,0,1}};
    Basis operator*(const Basis& other) const {
        Basis out{};
        for(int r=0;r<3;++r) for(int c=0;c<3;++c)
            out.m[r][c]=m[r][0]*other.m[0][c]+m[r][1]*other.m[1][c]+m[r][2]*other.m[2][c];
        return out;
    }
    Basis transposed() const {
        Basis out{};
        for(int r=0;r<3;++r) for(int c=0;c<3;++c) out.m[r][c]=m[c][r];
        return out;
    }
};
Basis euler(double x,double y,double z) {
    x*=pi/180; y*=pi/180; z*=pi/180;
    double cx=std::cos(x),sx=std::sin(x),cy=std::cos(y),sy=std::sin(y),cz=std::cos(z),sz=std::sin(z);
    // Unity applies Z, then X, then Y.
    return {{{cy*cz+sy*sx*sz,-cy*sz+sy*sx*cz,sy*cx},
             {cx*sz,cx*cz,-sx},
             {-sy*cz+cy*sx*sz,sy*sz+cy*sx*cz,cy*cx}}};
}
double degrees(double value) {
    double normalized=std::fmod(value,360.);
    return normalized<0?normalized+360:normalized;
}
using Tint = std::array<double,4>;
struct TextureData {
    int width = 0, height = 0;
    std::vector<Color> pixels;
};
struct ImportedSprite {
    std::filesystem::path path;
    std::string name;
    Texture2D* texture=nullptr;
    TextureData dimensions;
    Point drawnSize;
};
struct GlyphImage {
    std::filesystem::path atlas;
    Texture2D* texture=nullptr;
    Rectangle region{};
    TextureData dimensions;
    Point layout,offset;
    LetterTint color{};
    float scale=1;
    bool visible=false,hasChildren=false;
};
struct Particle {
    Point position,velocity;
    double lifetime=0,spread=0,lift=0;
    float size=1;
    Color color=WHITE;
};
struct Emission {
    bool smoke=false;
    double age=0,duration=0;
    std::vector<Particle> particles;
};
enum class Kind { Arena, Player, Bullet, Sprite };
struct Node {
    Kind kind = Kind::Sprite;
    Point lastRelative, lastAbsolute, pos, scale{1,1}, pivot{.5,.5}, anchor{.5,.5};
    double rotation = 0, z = 0;
    Basis localRotation;
    EventPose scenePose;
    Tint color{1,1,1,1};
    std::string image, loop = "LOOP";
    SceneLayer layer;
    const TextureData* texture = nullptr;
    std::vector<std::string> frames;
    float frameTime = 1.f/30, elapsed = 0;
    bool paused = false, animationStopped = false, blankFrame = false, active = true, persistent = false;
    bool pp = false, ppChanged = false;
    bool eventSprite = false, monsterSprite=false, mapSprite=false;
    const char* hudGroupName=nullptr;
    std::unique_ptr<ImportedSprite> imported;
    std::unique_ptr<Emission> effect;
    std::unique_ptr<GlyphImage> glyph;
    LetterOrigin letterOrigin;
    std::function<void(const BattleSpriteView&)> paintContent;
    bool syncingOrigin=false;
    int pixelOutlineWidth=0;
    SpriteMask mask=SpriteMask::Off;
    std::weak_ptr<Node> parent;
    ShaderHandle* shader = nullptr;
    int reference = LUA_NOREF;
};
using NodePtr = std::shared_ptr<Node>;
struct Handle { Kind view; NodePtr node; };
struct Rect { double x=320, y=90, w=155, h=130; };
Point center(const Rect& r) { return {r.x, r.y + 5 + r.h*.5}; }
struct Battle {
    Rect current, target;
    bool overworld=false, showSoul=true, frameBased=false, visible=true, carry=true, wave=false, control=false, moving=false, pp=false;
    bool frozen=false, controlBeforePause=false;
    bool halfSpeed=false;
    void setControlOverride(bool enabled) { control=enabled; halfSpeed=false; }
    Tint outer{1,1,1,1}, inner{0,0,0,1};
    int lv=1, maxhp=20, atk=10, def=10, exp=0, gold=0;
    double hp=20, speed=120;
    float invincible=0;
    bool debugInvincible=false;
    bool blinkVisible=true;
    bool deathEscape=true;
    int hurtSoundDelay=0;
    std::string name="Rhenao";
    std::optional<std::vector<std::string>> worldBox;
    std::vector<SceneLayer> layers{{"Bottom"},{"BelowUI"},{"BelowArena"},
        {"specialEnemyLayer",false,EnemyPlane::UnderArena},{"specialEnemyLayer",false,EnemyPlane::Bound},
        {"specialEnemyLayer",false,EnemyPlane::OverArena},{"BelowPlayer"},{"ArenaRain"},{"ArenaFire"},{"ArenaClipped"},{"none"},{"BelowBullet"},{"",true},{"Top"},{"Default"}};
    std::vector<SceneLayer> detachedLayers;
    std::array<std::filesystem::path,2> roots;
    std::unordered_map<std::string,TextureData> textures;
    std::unordered_multimap<const Node*,std::weak_ptr<TextContainer>> textChildren;
    std::vector<std::string> slashFrames;
    float slashPeriod=1.f/6;
    float frameDelta=1.f/60;
    NodePtr soul;
    std::weak_ptr<Node> fightMeter;
    std::vector<NodePtr> nodes;
    std::mt19937 particleRandom{std::random_device{}()};
};
Battle& state(lua_State* L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&stateKey);
    auto* s=static_cast<Battle*>(lua_touserdata(L,-1)); lua_pop(L,1);
    return *s;
}
Handle& handle(lua_State* L,int i) { return *static_cast<Handle*>(luaL_checkudata(L,i,handleMeta)); }
void pushHandle(lua_State* L,Kind kind,const NodePtr& n) {
    new(lua_newuserdata(L,sizeof(Handle))) Handle{kind,n};
    luaL_setmetatable(L,handleMeta);
    lua_newtable(L);
    lua_setuservalue(L,-2);
}
int boolResult(lua_State* L,bool x) { lua_pushboolean(L,x); return 1; }
int number(lua_State* L,double x) {
    lua_Integer integer;
    if(std::trunc(x)==x && lua_numbertointeger(x,&integer)) lua_pushinteger(L,integer);
    else lua_pushnumber(L,x);
    return 1;
}
int str(lua_State* L,const std::string& v) { lua_pushlstring(L,v.data(),v.size()); return 1; }
bool flag(lua_State* L,int i,bool fallback=false) {
    if (lua_isnoneornil(L,i)) return fallback;
    luaL_checktype(L,i,LUA_TBOOLEAN);
    return lua_toboolean(L,i)!=0;
}
double numeric(lua_State* L,int i) {
    double x=luaL_checknumber(L,i);
    luaL_argcheck(L,std::isfinite(x),i,"finite number required");
    return x;
}
int color(lua_State* L,const Tint& c,double factor) {
    lua_createtable(L,3,0);
    for (int i=0;i<3;i++) {
        lua_pushnumber(L,factor==255 ? spriteColorByte(c[i]) : c[i]);
        lua_rawseti(L,-2,i+1);
    }
    return 1;
}
void setColor(lua_State* L,int i,Tint& dest,double factor) {
    luaL_checktype(L,i,LUA_TTABLE);
    auto size=lua_rawlen(L,i);
    luaL_argcheck(L,size==3 || size==4,i,"expected RGB or RGBA array");
    Tint c=dest;
    if(factor==255) c[3]=spriteColorByte(c[3])/255.;
    for(size_t k=0;k<size;k++) {
        lua_rawgeti(L,i,k+1);
        const auto v=numeric(L,-1);
        c[k]=factor==255 ? std::trunc(std::clamp(v,0.,255.))/255. : v;
        lua_pop(L,1);
    }
    dest=c;
}
const TextureData* lookup(Battle& s,std::string_view requested) {
    const std::string name(requested);
    auto key=s.roots[0].generic_u8string()+"|"+name;
    auto found=s.textures.find(key);
    if (found!=s.textures.end()) return &found->second;
    auto relative=relativeSpriteFile(name);
    if(relative.empty()) return nullptr;
    TextureData texture;
    for (const auto& root:s.roots) {
        std::error_code ec;
        const auto path=root/"Sprites"/relative;
        if(root.empty() || !std::filesystem::is_regular_file(path,ec)) continue;
        Image image=loadSpriteImage(path);
        if (!image.data) continue;
        texture.width=image.width; texture.height=image.height;
        ImageFormat(&image,PIXELFORMAT_UNCOMPRESSED_R8G8B8A8);
        const auto* pixels=static_cast<const Color*>(image.data);
        if(pixels) texture.pixels.assign(pixels,pixels+size_t(image.width)*image.height);
        UnloadImage(image);
        break;
    }
    if(!texture.width) {
        if(name=="bullet") texture.width=texture.height=8;
        else if(name=="ut-heart") texture.width=texture.height=16;
        else if(name=="empty" || name=="px") {
            texture.width=texture.height=1;
            texture.pixels.push_back(name=="empty" ? BLANK : WHITE);
        } else return nullptr;
    }
    return &s.textures.emplace(std::move(key),std::move(texture)).first->second;
}
int missingSprite(lua_State* L,const Battle& s,const char* name) {
    lua_pushfstring(L,"Attempted to load %s from either a mod or default directory, but it was missing in both.",
                    (s.roots[0]/"Sprites"/std::filesystem::u8path(std::string(name)+".png").relative_path()).u8string().c_str());
    return lua_error(L);
}
void changeImage(Battle& s,Node& n,const std::string& name) {
    n.image=name; n.texture=lookup(s,name);n.blankFrame=false;
}
Basis worldRotation(const Node& n) {
    auto parent=n.parent.lock();
    return parent?worldRotation(*parent)*n.localRotation:n.localRotation;
}
void setWorldRotation(Node& n,const Basis& desired) {
    auto parent=n.parent.lock();
    n.localRotation=parent?worldRotation(*parent).transposed()*desired:desired;
}
void applySpriteRotation(Node& n) {
    setWorldRotation(n,euler(n.scale.y<0?180:0,n.scale.x<0?180:0,n.rotation));
}
void applySpriteScale(lua_State* L,const Battle& s,Node& n,Point scale) {
    if(!s.overworld) {
        lua_getglobal(L,"noscalerotationbug");
        const bool keepWorld=lua_toboolean(L,-1)!=0;
        lua_pop(L,1);
        if(keepWorld) {
            auto world=worldRotation(n);
            n.rotation=degrees(std::atan2(world.m[1][0],world.m[1][1])*180/pi);
        }
    }
    n.scale=scale;
    n.scenePose={};
    applySpriteRotation(n);
}
bool scalesChildren(const Node& n) {return n.mapSprite || bool(n.letterOrigin);}
Point anchorOffset(const Node& n,const Node& parent) {
    const bool spatial=scalesChildren(parent);
    return {(n.anchor.x-parent.pivot.x)*parent.texture->width*(spatial?1:std::abs(parent.scale.x)),
            (n.anchor.y-parent.pivot.y)*parent.texture->height*(spatial?1:std::abs(parent.scale.y))};
}
Transform transform(const Node& n,bool geometry=true) {
    const auto& r=n.localRotation.m;
    const bool scale=geometry || scalesChildren(n);
    const double sx=scale?std::abs(n.scale.x):1,sy=scale?std::abs(n.scale.y):1;
    const auto& pose=n.scenePose;
    Transform local{r[0][0]*sx*pose.scaleX,r[1][0]*sx*pose.scaleX,
                    (r[0][0]*pose.shear+r[0][1]*pose.scaleY)*sy,
                    (r[1][0]*pose.shear+r[1][1]*pose.scaleY)*sy,n.pos.x,n.pos.y};
    auto parent=n.parent.lock();
    if(!parent)return local;
    auto p=transform(*parent,false);
    auto anchor=anchorOffset(n,*parent);
    Point offset=p.apply(local.x+anchor.x,local.y+anchor.y);
    return {p.a*local.a+p.c*local.b,p.b*local.a+p.d*local.b,
            p.a*local.c+p.c*local.d,p.b*local.c+p.d*local.d,offset.x,offset.y};
}
Point absolute(const Node& n) { auto t=transform(n); return {t.x,t.y}; }
} // namespace
struct TextContainer {
    NodePtr node=std::make_shared<Node>();
    std::function<void(lua_State*)> onRemove;
};
namespace {
void refreshLetterOrigin(lua_State* L,Node& n) {
    if(!n.glyph && !n.letterOrigin) return;
    auto root=&n;
    while(!root->letterOrigin) {
        auto p=root->parent.lock();
        if(!p) return;
        root=p.get();
    }
    if(!root->letterOrigin || root->syncingOrigin) return;
    root->syncingOrigin=true;
    Vector2 origin{},scale{1,1};
    auto container=root->letterOrigin(L,origin,scale);
    root->syncingOrigin=false;
    root->parent=container?container->node:nullptr;
    root->pos={origin.x,origin.y};
    root->scale={scale.x,scale.y};
    root->localRotation=euler(scale.y<0?180:0,scale.x<0?180:0,0);
}
void setAbsolute(Node& n,Point pt) {
    if(auto p=n.parent.lock()) {
        pt=transform(*p,false).inverse(pt);
        auto anchor=anchorOffset(n,*p);
        pt.x-=anchor.x;pt.y-=anchor.y;
    }
    n.pos=pt;
}
double absoluteDepth(const Node& n) {
    double z=n.z;
    for(auto p=n.parent.lock();p;p=p->parent.lock()) z+=p->z;
    return z;
}
void setParent(Node& n,const NodePtr& parent) {
    double z=absoluteDepth(n);
    auto position=absolute(n);auto orientation=worldRotation(n);
    n.parent=parent;setAbsolute(n,position);setWorldRotation(n,orientation);
    n.z=z-(parent?absoluteDepth(*parent):0);
}
Point position(const Battle& s,const Handle& h,bool abs) {
    if(!h.node->active && h.view==Kind::Bullet) return abs?h.node->lastAbsolute:h.node->lastRelative;
    if(h.view==Kind::Sprite && !abs) return h.node->pos;
    auto p=h.view==Kind::Bullet && !abs?h.node->pos:absolute(*h.node);
    if(!abs) { auto c=center(s.current); p.x-=c.x; p.y-=c.y; }
    return p;
}
void constrain(const Battle& s,Point& p) {
    const auto c=center(s.current);
    const auto& soul=*s.soul;
    // The arena constrains the upright sprite rectangle, even for a rotated heart.
    // A sprite wider than the arena can cross both bounds, so test the lower one first.
    auto limit=[](double position,double middle,double arenaSize,double spriteSize) {
        const double room=(arenaSize-spriteSize)*.5;
        if(position<middle-room) return middle-room;
        return std::min(position,middle+room);
    };
    p.x=limit(p.x,c.x,s.current.w,soul.texture->width*std::abs(soul.scale.x));
    p.y=limit(p.y,c.y,s.current.h,soul.texture->height*std::abs(soul.scale.y));
}
void move(Battle& s,Handle& h,Point p,bool abs,bool ignoreWalls) {
    if(h.view==Kind::Sprite && !abs) { h.node->pos=p; return; }
    if(!abs) { auto c=center(s.current); p.x+=c.x; p.y+=c.y; }
    if(h.view==Kind::Player && !ignoreWalls) constrain(s,p);
    setAbsolute(*h.node,p);
}
int layerIndex(const Battle& s,const SceneLayer& layer) {
    auto it=std::find(s.layers.begin(),s.layers.end(),layer);
    return it==s.layers.end() ? -1 : static_cast<int>(it-s.layers.begin());
}
const SceneLayer* findLayer(const Battle& s,std::string_view name,bool projectile) {
    for(const auto* list:{&s.layers,&s.detachedLayers})
        for(const auto& layer:*list)
            if(!layer.hud && layer.enemies==EnemyPlane::None && layer.projectile==projectile && layer.name==name) return &layer;
    return nullptr;
}
void removeNode(lua_State* L,Battle& s,NodePtr n) {
    if(!n->active) return;
    while(true) {
        auto it=s.textChildren.find(n.get());
        if(it==s.textChildren.end()) break;
        auto text=it->second.lock();
        s.textChildren.erase(it);
        if(text && text->onRemove) {
            auto notify=text->onRemove;
            notify(L);
        }
    }
    for(;;) {
        auto child=std::find_if(s.nodes.begin(),s.nodes.end(),[&](const NodePtr& o){return o->parent.lock()==n;});
        if(child==s.nodes.end()) break;
        NodePtr keep=*child; removeNode(L,s,keep);
    }
    if(n->kind==Kind::Bullet) {
        auto c=center(s.current);
        n->lastRelative={n->pos.x-c.x,n->pos.y-c.y};
        n->lastAbsolute=absolute(*n);
        setParent(*n,nullptr);
        n->pos={-999,-999};
        n->frames.clear();n->mask=SpriteMask::Off;n->layer={"",true};
    } else setParent(*n,nullptr);
    n->active=false;
    luaL_unref(L,LUA_REGISTRYINDEX,n->reference); n->reference=LUA_NOREF;
    s.nodes.erase(std::remove(s.nodes.begin(),s.nodes.end(),n),s.nodes.end());
}
void reorder(Battle& s,const NodePtr& n,bool above,const NodePtr& other={}) {
    const auto parent=n->parent.lock();
    auto sibling=[&](const NodePtr& item) {
        return item->parent.lock()==parent && (parent || item->layer==n->layer);
    };
    if(other && !sibling(other)) return;
    auto it=std::find(s.nodes.begin(),s.nodes.end(),n);
    if(it==s.nodes.end()) return;
    // SetSiblingIndex uses the target's index before removing the moving sprite.
    int index=0;
    if(other) {
        auto target=std::find(s.nodes.begin(),s.nodes.end(),other);
        if(target==s.nodes.end()) return;
        index=static_cast<int>(std::count_if(s.nodes.begin(),target,sibling))+(above?1:0);
    }
    s.nodes.erase(it);
    auto where=above?s.nodes.end():s.nodes.begin();
    if(other) {
        where=std::find_if(s.nodes.begin(),s.nodes.end(),[&](const NodePtr& item){return sibling(item) && index--==0;});
    }
    s.nodes.insert(where,n);
}
void applyArena(Battle& s,Rect r) {
    if(auto meter=s.fightMeter.lock(); meter && meter->active) setAbsolute(*meter,center(r));
    if(s.carry && s.soul) {
        auto p=absolute(*s.soul);
        setAbsolute(*s.soul,{p.x+r.x-s.current.x,p.y+r.y-s.current.y});
    }
    double dx=r.x-s.current.x, dy=(r.y-s.current.y)+(r.h-s.current.h);
    if(dx!=0 || dy!=0) {
        for(const auto& node:s.nodes) if(node->layer.enemies==EnemyPlane::Bound && node->parent.expired()) {
            auto p=absolute(*node);
            setAbsolute(*node,{p.x+dx,p.y+dy});
        }
    }
    s.current=r;
}
void setLevelHealth(Battle& s,int hp) {
    s.maxhp=std::clamp(hp,0,999);
    s.hp=std::min<double>(s.maxhp,s.hp);
}
void setHealth(lua_State* L,Battle& s,double requested,bool allowOverheal=false) {
    double limit=allowOverheal?999.:std::max<double>(s.maxhp,s.hp);
    double hp=std::nearbyint(std::clamp(requested,0.,limit)*100000.)/100000.;
    if(s.debugInvincible && s.wave && hp<s.hp) return;
    if(hp<=0) {
        if(!s.deathEscape)return;
        s.deathEscape=false;
        bool defeated=beforeBattleDeath(L,s.deathEscape);
        if(s.deathEscape)return;
        s.invincible=0;
        s.blinkVisible=true;
        if(defeated) {
            s.hp=s.maxhp;
            s.setControlOverride(true);
            auto soul=absolute(*s.soul);
            startDeathScreen(L,soul.x,soul.y);
            return;
        }
    } else s.deathEscape=true;
    s.hp=hp;
}
void shiftMaxHealth(lua_State* L,Battle& s,lua_Integer value,bool absolute,double inv,bool heal,bool sound) {
    const int old=s.maxhp;
    const int requested=static_cast<int>(std::clamp<lua_Integer>(value,-999,999))+(absolute?0:old);
    const int next=std::min(requested,999);
    if(s.debugInvincible && s.wave && next<old) return;
    if(sound)playEngineSound("PlayerStatSound",next<old?"hurtsound":"healsound",true);
    if(next<old)s.invincible=static_cast<float>(inv);
    if(next<=0) {setHealth(L,s,0);return;}
    if(next==old)return;
    s.maxhp=next;
    if(heal && next>old)setHealth(L,s,s.hp+(next-old));
    if(s.hp>next)setHealth(L,s,next);
}
void hurt(lua_State* L,Battle& s,double damage,double invincible,bool ignoreDefense=false,bool sound=true) {
    if(s.debugInvincible && damage>0) return;
    if(damage>0 && !ignoreDefense && playerDefenseEnabled) {
        const double defense=static_cast<double>(s.def)+battleEquipmentStat(L,false);
        damage+=2-std::floor(defense/5.);
        if(damage<=0) damage=1;
    }
    if(damage==0 && invincible==0) { s.invincible=0; s.blinkVisible=true; return; }
    if(damage>=0 && s.invincible>0 && invincible>=0) return;
    if(sound && (damage<0 || s.hurtSoundDelay<0)) {
        playEngineSound("CollisionSoundChannel",damage<0?"healsound":"hurtsound");
        if(damage>=0) s.hurtSoundDelay=2;
    }
    if(damage>=0 && invincible>=0) s.invincible=static_cast<float>(invincible);
    if(damage!=0)setHealth(L,s,s.hp-damage,damage>0);
}

bool collides(const Battle& s,const Node& n) {
    if(!n.active || !s.soul->active) return false;
    const auto& image=*n.texture;
    const float sx=float(n.scale.x),sy=float(n.scale.y);
    const float width=image.width*std::abs(sx),height=image.height*std::abs(sy);
    const float angle=float(n.rotation)*DEG2RAD;
    float boxW=width,boxH=height;
    if(n.pp) {
        if(sx==0 || sy==0) return false;
        const float cs=std::abs(float(std::cos(double(angle)))),sn=std::abs(float(std::sin(double(angle))));
        boxW=std::ceil(width*cs+height*sn);
        boxH=std::ceil(height*cs+width*sn);
    }
    Vector2 offset{};
    if(n.pivot.x!=.5 || n.pivot.y!=.5) {
        const float dx=(.5f-float(n.pivot.x))*image.width*sx,dy=(.5f-float(n.pivot.y))*image.height*sy;
        const float distance=std::sqrt(dx*dx+dy*dy);
        const float direction=float(std::atan2(double(dy),double(dx)))+angle;
        offset={distance*float(std::cos(double(direction))),distance*float(std::sin(double(direction)))};
    }
    const auto origin=absolute(n),soul=absolute(*s.soul);
    const float left=float(origin.x)+(offset.x-boxW*.5f),bottom=float(origin.y)+(offset.y-boxH*.5f);
    const float px=float(soul.x),py=float(soul.y);
    if(!(px+4>left && px-4<left+boxW && py+4>bottom && py-4<bottom+boxH)) return false;
    if(!n.pp || image.pixels.empty()) return true;

    // The pixel sampler projects three points, then advances across the 8x8 heart
    // in single precision. Recomputing an inverse matrix per pixel changes edge hits.
    const float startX=(px-left)-(boxW+8)*.5f,startY=(py-bottom)-(boxH+8)*.5f;
    auto project=[&](int x,int y) -> Vector2 {
        float dx=startX+x,dy=startY+y;
        if(sx<0) dx=-dx;
        if(sy<0) dy=-dy;
        const float distance=std::sqrt(dx*dx+dy*dy);
        const float direction=float(std::atan2(double(dy),double(dx)))-angle;
        return {image.width*.5f+float(std::cos(double(direction)))*distance/std::abs(sx),
                image.height*.5f+float(std::sin(double(direction)))*distance/std::abs(sy)};
    };
    const auto start=project(0,0),nextX=project(1,0),nextY=project(0,1);
    const Vector2 stepX{nextX.x-start.x,nextX.y-start.y},stepY{nextY.x-start.x,nextY.y-start.y};
    auto opaque=[&](Vector2 uv) {
        if(!(uv.x>=0 && uv.x<image.width && uv.y>=0 && uv.y<image.height)) return false;
        return image.pixels[(image.height-1-int(uv.y))*size_t(image.width)+int(uv.x)].a!=0;
    };
    if(opaque(start)||opaque(nextX)||opaque(nextY)) return true;
    for(int y=0;y<8;++y) for(int x=0;x<8;++x) {
        if(x+y<2) continue;
        if(opaque({start.x+stepX.x*x+stepY.x*y,start.y+stepX.y*x+stepY.y*y})) return true;
    }
    return false;
}
float duration(const Node& n) {return static_cast<float>(n.frames.size())*n.frameTime;}
float animationTime(const Node& n) {
    return n.loop=="LOOP"?std::fmod(n.elapsed,duration(n)):n.elapsed;
}
bool animationComplete(const Node& n) {
    return n.animationStopped || (n.loop!="LOOP" && !n.frames.empty() && n.elapsed/n.frameTime>=n.frames.size());
}
float frame(const Node& n) {
    return n.frames.empty()?0:std::trunc(animationTime(n)/n.frameTime)+1;
}
void animate(lua_State* L,Battle& s,Node& n,float time) {
    if(n.frames.empty())return;
    // The frame index comes from a continuously accumulating single-precision clock.
    // A looping animation wraps only the sample time, not the clock itself.
    n.elapsed=time;
    float index=frame(n)-1;
    bool blank=index>=n.frames.size() && n.loop!="LOOP";
    if(blank && n.loop=="ONESHOT") {
        n.animationStopped=true;
        return;
    }
    size_t image=static_cast<size_t>(std::clamp(index,0.f,static_cast<float>(n.frames.size()-1)));
    changeImage(s,n,blank?"empty":n.frames[image]);
    n.blankFrame=blank;
    applySpriteScale(L,s,n,n.scale);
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
bool held(lua_State* L,const char* name) {
    int state=inputState(L,name);
    return state==1 || state==2;
}
void spawn(lua_State* L,Battle& s,Kind kind,const char* name,const SceneLayer& layer,Point pos) {
    auto n=std::make_shared<Node>();
    n->kind=kind; n->pos=pos; n->layer=layer; n->pp=s.pp;
    changeImage(s,*n,name);
    pushHandle(L,kind,n);
    if(kind!=Kind::Sprite) {
        lua_getuservalue(L,-1); pushHandle(L,Kind::Sprite,n); lua_rawsetp(L,-2,&spriteKey);
        if(kind==Kind::Bullet) { lua_pushvalue(L,lua_upvalueindex(2)); lua_rawsetp(L,-2,&envKey); }
        lua_pop(L,1);
    }
    lua_pushvalue(L,-1); n->reference=luaL_ref(L,LUA_REGISTRYINDEX);
    s.nodes.push_back(n);
    if(kind==Kind::Player) s.soul=n;
}
int create(lua_State* L) {
    auto& s=state(L);
    auto mode=lua_tointeger(L,lua_upvalueindex(1));
    const char* name=luaL_checkstring(L,1);
    if(!lookup(s,name)) return missingSprite(L,s,name);
    bool sprite=mode==2;
    Point pos{320,240};
    const SceneLayer* layer;
    int child=-1;
    if(sprite) {
        int numericLayer=0;
        lua_tointegerx(L,2,&numericLayer);
        numericLayer=numericLayer && luaL_optinteger(L,3,-1)==-1;
        const char* defaultLayer=s.overworld?"Default":"BelowArena";
        const char* layerName=numericLayer?defaultLayer:luaL_optstring(L,2,defaultLayer);
        if(s.overworld && !std::strcmp(layerName,"BelowArena")) layerName="Default";
        if(!std::strcmp(layerName,"BasisNewest")) layerName="BelowArena";
        child=static_cast<int>(luaL_optinteger(L,numericLayer?2:3,-1));
        layer=findLayer(s,layerName,false);
        if(!layer) return luaL_error(L,"unknown layer '%s'",layerName);
    } else {
        pos={numeric(L,2),numeric(L,3)};
        const char* layerName=luaL_optstring(L,4,"");
        layer=findLayer(s,layerName,true);
        if(!layer) layer=findLayer(s,layerName,false);
        if(!layer) layer=findLayer(s,"",true);
        if(!mode) { auto c=center(s.current); pos.x+=c.x; pos.y+=c.y; }
    }
    spawn(L,s,sprite?Kind::Sprite:Kind::Bullet,name,*layer,pos);
    if(sprite && child!=-1) {
        child=std::max(1,child);
        auto n=s.nodes.back(); s.nodes.pop_back();
        auto it=s.nodes.begin();
        while(it!=s.nodes.end()) {
            if((*it)->parent.expired() && (*it)->layer==n->layer && --child==0) break;
            ++it;
        }
        s.nodes.insert(it,n);
    }
    return 1;
}
int createLayer(lua_State* L) {
    auto& s=state(L);
    const char* name=luaL_checkstring(L,1);
    bool bullet=lua_toboolean(L,lua_upvalueindex(1));
    const char* place=luaL_optstring(L,2,bullet?"":"BelowArena");
    bool below=flag(L,3);
    SceneLayer layer{name,bullet};
    if(findLayer(s,name,bullet)) return bullet?0:boolResult(L,false);
    int idx=layerIndex(s,{place,bullet});
    if(bullet) {
        if(idx<0) s.detachedLayers.push_back(layer);
        else {
            // Projectile layers use a descendant index as a canvas sibling index.
            // Count the engine's nested HUD and arena transforms before the pool.
            int sibling=idx+1+(below?0:1);
            if(idx>layerIndex(s,{"BelowArena"})) sibling+=29+4+6;
            for(const auto& node:s.nodes) {
                auto root=node;
                while(auto parent=root->parent.lock()) root=parent;
                const int i=layerIndex(s,root->layer);
                if(i>=0 && i<idx) ++sibling;
            }
            s.layers.insert(s.layers.begin()+std::min<int>(sibling,static_cast<int>(s.layers.size())),layer);
        }
        return 0;
    }
    if(!std::strcmp(place,"VeryLowest")) idx=0;
    else if(!std::strcmp(place,"VeryHighest")) idx=static_cast<int>(s.layers.size());
    else {
        if(!std::strcmp(place,"BasisNewest")) idx=layerIndex(s,{"BelowArena"});
        if(idx==-1) return boolResult(L,false);
        if(!below) idx++;
    }
    s.layers.insert(s.layers.begin()+idx,layer);
    return boolResult(L,true);
}
int setPP(lua_State* L) {
    auto& s=state(L); s.pp=flag(L,1);
    for(auto& n:s.nodes) if(!n->ppChanged) n->pp=s.pp;
    return 0;
}
double randomUnit(Battle& s) {
    return std::generate_canonical<double,24>(s.particleRandom);
}
void emitDust(Battle& s,Node& n) {
    if(n.color[3]<=0 || !n.texture)return;
    const auto& image=*n.texture;
    auto tr=transform(n);
    double w=std::floor(std::hypot(tr.a,tr.b)*image.width);
    double h=std::floor(std::hypot(tr.c,tr.d)*image.height);
    if(w<1 || h<1 || !std::isfinite(w*h))return;
    Emission e;
    double low=std::numeric_limits<double>::max(),high=-low;
    // Oversized backgrounds can span many screens. Group their pixels into
    // correspondingly larger particles while preserving ordinary sprite pixels.
    const double step=std::max(1.,std::ceil(std::sqrt(w*h/(640.*480.*4))));
    auto tint=[](unsigned char channel,double factor){return spriteColorByte(channel/255.*factor);};
    for(double y=0;y<h;y+=step) for(double x=0;x<w;x+=step) {
        double u=(x+.5)/w,v=(y+.5)/h;
        int row=image.height-1-int(v*image.height),column=int(u*image.width);
        Color c=image.pixels.empty()?WHITE:image.pixels[size_t(row)*image.width+column];
        if(!c.a)continue;
        Particle p;
        p.position=tr.apply((u-n.pivot.x)*image.width,(v-n.pivot.y)*image.height);
        p.size=float(step);p.spread=randomUnit(s);p.lift=randomUnit(s);
        p.color={tint(c.r,n.color[0]),tint(c.g,n.color[1]),tint(c.b,n.color[2]),tint(c.a,n.color[3])};
        low=std::min(low,p.position.y);high=std::max(high,p.position.y);
        e.particles.push_back(p);
    }
    if(e.particles.empty())return;
    for(auto& p:e.particles) {
        p.lifetime=(high>low?1.5*(high-p.position.y)/(high-low):0)+randomUnit(s)*.3;
        e.duration=std::max(e.duration,p.lifetime);
    }
    n.color[3]=0;
    auto cloud=std::make_shared<Node>();
    cloud->effect=std::make_unique<Emission>(std::move(e));
    cloud->layer=n.layer;cloud->parent=n.parent;
    // The cloud is a sibling, so removing the source leaves its particles
    // visible and later siblings still paint over them.
    auto it=std::find_if(s.nodes.begin(),s.nodes.end(),[&](const NodePtr& entry){return entry.get()==&n;});
    s.nodes.insert(std::next(it),std::move(cloud));
}
void emitSpareSmoke(Battle& s,Node& n) {
    auto middle=transform(n).apply((.5-n.pivot.x)*n.texture->width,(.5-n.pivot.y)*n.texture->height);
    Emission e; e.smoke=true;e.duration=.8;
    for(int i=0;i<10;++i) {
        double direction=2*pi*randomUnit(s),speed=50+70*randomUnit(s);
        double x=std::cos(direction),y=std::sin(direction);
        Particle p; p.position={middle.x+5*x,middle.y+5*y};
        p.velocity={speed*x,speed*y};p.lifetime=e.duration;p.size=float(15+15*randomUnit(s));
        e.particles.push_back(p);
    }
    n.color={1,1,1,.4};
    auto cloud=std::make_shared<Node>();
    cloud->layer={"Top"};cloud->effect=std::make_unique<Emission>(std::move(e));
    s.nodes.push_back(std::move(cloud));
}
// Integral of the prefab's cubic Hermite velocity curve, including its
// constant end segments. This gives the same path at different frame rates.
double integratedCurve(double time,double start,double end,double a,double b,double slopeA,double slopeB) {
    double span=end-start,t=std::clamp((time-start)/span,0.,1.),t2=t*t,t3=t2*t,t4=t3*t;
    return a*std::min(time,start)+span*(a*(.5*t4-t3+t)+b*(t3-.5*t4)
           +span*(slopeA*(.25*t4-2*t3/3+.5*t2)+slopeB*(.25*t4-t3/3)))+b*std::max(0.,time-end);
}
void paintEmission(const Emission& e,ParticlePainter paint) {
    std::vector<BattleParticle> points;
    points.reserve(e.particles.size());
    for(const auto& p:e.particles) {
        if(e.age>=p.lifetime)continue;
        double age=e.age/p.lifetime;
        double x=p.position.x,y=p.position.y,alpha=1;
        if(e.smoke) {
            x+=p.velocity.x*e.age;y+=p.velocity.y*e.age;
            alpha=std::clamp((49922.-age*65535)/(49922.-17733.),0.,1.);
        } else {
            double left=integratedCurve(age,0,.93729556,.0024298842,-1,-.19151238,-2.5760689);
            double right=integratedCurve(age,0,.95089287,.0048597683,1,.11567845,3.1368952);
            double up=integratedCurve(age,.34490806,1,0,1,.36789447,0);
            double slow=integratedCurve(age,.34466934,1,.020274999,.7590544,.049614236,0);
            x+=40*p.lifetime*(left+(right-left)*p.spread);
            y+=20*p.lifetime*(slow+(up-slow)*p.lift);
            alpha=std::clamp((1-age)/(1-48188./65535),0.,1.);
        }
        Color c=p.color;c.a=static_cast<unsigned char>(std::round(c.a*alpha));
        if(c.a)points.push_back({float(x),float(y),p.size,c});
    }
    if(!points.empty())paint(e.smoke?"UI/Battle/spr_dustcloud_1":nullptr,points.data(),points.size());
}
using Key=std::string_view;
bool in(Key k,std::initializer_list<Key> terms) {
    return std::find(terms.begin(),terms.end(),k)!=terms.end();
}
bool methodFor(Kind kind,Key k) {
    if(kind==Kind::Arena) return in(k,{"Resize","ResizeImmediate","Move","MoveTo","MoveAndResize","MoveToAndResize","Hide","Show"});
    if(in(k,{"Move","MoveTo","MoveToAbs"})) return true;
    if(kind==Kind::Player) return in(k,{"Hurt","Heal","ForceHP","SetControlOverride","ResetStats","SetMaxHPShift","ChangeTarget","ForceAttack","MultiTarget","ForceMultiAttack","CheckDeath","SetAttackAnim","ResetAttackAnim"});
    if(in(k,{"Remove","SetVar","GetVar","SendToTop","SendToBottom"})) return true;
    if(kind==Kind::Bullet) return in(k,{"isColliding","ResetCollisionSystem"});
    return in(k,{"Set","SetParent","SetPivot","SetAnchor","Scale","SetAnimation","StopAnimation","MoveAbove","MoveBelow","Mask","Dust"});
}
Key resolveMethod(Kind kind,Key key,char (&spelling)[64]) {
    return resolveLuaMethod(key,spelling,[kind](Key member){return methodFor(kind,member);});
}
double healthValue(lua_State* L,int i) {
    double requested=luaL_checknumber(L,i);
    luaL_argcheck(L,!std::isnan(requested),i,"health must be a number");
    return requested;
}
double positive(lua_State* L,int i) {
    auto v=numeric(L,i); luaL_argcheck(L,v>0,i,"positive value required"); return v;
}
float animationPeriod(lua_State* L,int i,size_t count,float fallback) {
    float period=lua_isnoneornil(L,i)?fallback:static_cast<float>(positive(L,i));
    luaL_argcheck(L,period>0 && std::isfinite(period*count),i,"invalid animation period");
    return period;
}
int arenaMethod(lua_State* L,Battle& s,Key k) {
    if(k=="Hide" || k=="Show") { s.visible=k=="Show"; return 0; }
    auto r=s.target;
    bool resizeOnly=k=="Resize" || k=="ResizeImmediate";
    if(!resizeOnly) {
        bool relative=k=="Move" || k=="MoveAndResize";
        r.x=(relative?s.target.x:0)+numeric(L,1);
        r.y=(relative?s.target.y:0)+numeric(L,2);
    }
    bool resize=resizeOnly || k=="MoveAndResize" || k=="MoveToAndResize";
    if(resize) { r.w=positive(L,resizeOnly?1:3); r.h=positive(L,resizeOnly?2:4); }
    bool immediate=resizeOnly ? k=="ResizeImmediate" : flag(L,resize?6:4);
    bool carry=resizeOnly ? s.carry : flag(L,resize?5:3,true);
    s.target=r; s.carry=carry;
    if(immediate) {
        auto current=s.current;
        if(!resizeOnly) { current.x=r.x; current.y=r.y; }
        if(resize) { current.w=r.w; current.h=r.h; }
        applyArena(s,current);
    }
    return 0;
}
int playerMethod(lua_State* L,Battle& s,Key k) {
    if(in(k,{"ChangeTarget","ForceAttack","MultiTarget","ForceMultiAttack","CheckDeath"})) return encounterPlayerCommand(L,k.data());
    if(k=="ResetAttackAnim") { s.slashFrames.clear();s.slashPeriod=1.f/6;return 0; }
    if(k=="SetAttackAnim") {
        luaL_checktype(L,1,LUA_TTABLE);size_t count=lua_rawlen(L,1);
        float period=animationPeriod(L,2,count?count:6,1.f/6);
        const char* prefix=luaL_optstring(L,3,"");
        while(*prefix=='/') ++prefix;
        for(size_t i=1;i<=count;++i) {
            lua_rawgeti(L,1,i);luaL_checktype(L,-1,LUA_TSTRING);lua_pop(L,1);
        }
        std::string path(prefix); if(!path.empty() && path.back()!='/') path+='/'; 
        std::vector<std::string> frames;
        for(size_t i=1;i<=count;++i) {
            lua_rawgeti(L,1,i);frames.push_back(path+lua_tostring(L,-1));lua_pop(L,1);
        }
        if(frames.empty()) {frames={"empty"};period=1./30;}
        s.slashFrames=std::move(frames);s.slashPeriod=period;return 0;
    }
    if(k=="SetControlOverride") {
        bool enabled=flag(L,1);
        if(s.wave) s.setControlOverride(enabled);
    }
    else if(k=="Hurt") {
        double dmg=numeric(L,1), inv=luaL_optnumber(L,2,1.7);
        hurt(L,s,dmg,inv,flag(L,3),flag(L,4,true));
    } else if(k=="Heal") hurt(L,s,-numeric(L,1),0);
    else if(k=="ForceHP") setHealth(L,s,healthValue(L,1),true);
    else if(k=="SetMaxHPShift") {
        lua_Integer shift=luaL_checkinteger(L,1);
        double inv=luaL_optnumber(L,2,1.7);
        bool set=flag(L,3),heal=flag(L,4);
        shiftMaxHealth(L,s,shift,set,inv,heal,flag(L,5,true));
    } else if(k=="ResetStats") {
        if(flag(L,1,true)) s.maxhp=utpr::baseHealth(s.lv);
        if(flag(L,2,true)) s.atk=utpr::baseAttack(s.lv);
        if(flag(L,3,true)) s.def=utpr::baseDefense(s.lv);
    }
    return 0;
}
int method(lua_State* L) {
    auto& h=handle(L,lua_upvalueindex(1));
    if(lua_rawequal(L,1,lua_upvalueindex(1))) lua_remove(L,1);
    auto& s=state(L);
    Key k=lua_tostring(L,lua_upvalueindex(2));
    if(h.view==Kind::Arena) return arenaMethod(L,s,k);
    auto& n=*h.node;
    if(n.glyph && in(k,{"Remove","Dust","Mask"})) return luaL_error(L,"operation not available on letter sprites");
    if(n.glyph && (k=="MoveToAbs" || k=="SetParent")) refreshLetterOrigin(L,n);
    if(k=="Dust") {
        if(n.monsterSprite)return luaL_error(L,"cannot dust an enemy sprite directly");
        if(!n.active)return 0;
        bool sound=flag(L,1,true),remove=flag(L,2,false);
        emitDust(s,n);
        if(sound) {
            lua_getglobal(L,"Audio");lua_getfield(L,-1,"PlaySound");lua_pushliteral(L,"enemydust");lua_call(L,1,0);lua_pop(L,1);
        }
        if(remove && n.kind!=Kind::Player)removeNode(L,s,h.node);
        return 0;
    }
    if(!n.active && h.view==Kind::Bullet && k=="isColliding") return boolResult(L,false);
    if(!n.active && !(h.view==Kind::Sprite && n.kind==Kind::Bullet) && !in(k,{"Remove","GetVar","SetVar"}))
        return luaL_error(L,"object has been removed");
    if(in(k,{"Move","MoveTo","MoveToAbs"})) {
        Point p{numeric(L,1),numeric(L,2)};
        bool abs=k=="MoveToAbs" || (k=="Move" && h.view==Kind::Bullet);
        if(k=="Move") { auto old=position(s,h,abs); p.x+=old.x; p.y+=old.y; }
        move(s,h,p,abs,h.view!=Kind::Player || flag(L,3)); return 0;
    }
    if(h.view==Kind::Player) return playerMethod(L,s,k);
    if(k=="GetVar" || k=="SetVar") {
        luaL_checkany(L,1);
        if(k=="SetVar") luaL_checkany(L,2);
        lua_getuservalue(L,lua_upvalueindex(1)); lua_pushvalue(L,1);
        if(k=="GetVar") { lua_rawget(L,-2); return 1; }
        lua_pushvalue(L,2); lua_rawset(L,-3); return 0;
    }
    if(k=="Remove") {
        if(n.kind==Kind::Player) return luaL_error(L,"cannot remove the player soul");
        removeNode(L,s,h.node);
    } else if(k=="isColliding") return boolResult(L,collides(s,n));
    else if(k=="ResetCollisionSystem") { n.ppChanged=false; n.pp=s.pp; }
    else if(k=="SendToTop" || k=="SendToBottom") reorder(s,h.node,k=="SendToTop");
    else if(k=="MoveAbove" || k=="MoveBelow") {
        auto& other=handle(L,1);
        if(other.view!=Kind::Sprite) return luaL_argerror(L,1,"sprite required");
        reorder(s,h.node,k=="MoveAbove",other.node);
    } else if(k=="Set") {
        const char* name=luaL_checkstring(L,1);
        if(lookup(s,name)) changeImage(s,n,name);
        else if(n.imported && name==n.imported->name) {
            n.image=name;n.texture=&n.imported->dimensions;
        } else return missingSprite(L,s,name);
        applySpriteScale(L,s,n,n.scale);
    } else if(k=="Mask") {
        if(n.eventSprite) return luaL_error(L,"Mask cannot be applied to an overworld event sprite");
        std::string mode=luaL_checkstring(L,1);
        std::transform(mode.begin(),mode.end(),mode.begin(),[](unsigned char c){return char(std::tolower(c));});
        constexpr const char* names[]={"off","box","sprite","stencil","invertedsprite","invertedstencil"};
        auto it=std::find(std::begin(names),std::end(names),mode);
        if(it==std::end(names)) return luaL_error(L,"invalid sprite mask mode '%s'",mode.c_str());
        n.mask=static_cast<SpriteMask>(it-std::begin(names));
    } else if(k=="SetParent") {
        auto& parent=handle(L,1);
        if(parent.view!=Kind::Sprite || !parent.node->active) return luaL_argerror(L,1,"active sprite required");
        if(n.eventSprite || parent.node->eventSprite) return luaL_error(L,"an overworld event sprite cannot be reparented or used as a parent");
        if(bool(n.glyph)!=bool(parent.node->glyph)) return luaL_argerror(L,1,"letter sprites require a letter parent");
        if(parent.node->glyph) {
            refreshLetterOrigin(L,*parent.node);
            parent.node->glyph->hasChildren=true;
        }
        for(auto p=parent.node;p;p=p->parent.lock())
            if(p==h.node) return luaL_argerror(L,1,"cyclic sprite hierarchy");
        if(n.parent.lock()!=parent.node) {
            setParent(n,parent.node);
            reorder(s,h.node,true);
        }
    } else if(k=="Scale" || k=="SetAnchor" || k=="SetPivot") {
        Point p{numeric(L,1),numeric(L,2)};
        if(k=="Scale") applySpriteScale(L,s,n,p);
        else if(k=="SetPivot") n.pivot=p;
        else n.anchor=p;
    } else if(k=="SetAnimation") {
        luaL_checktype(L,1,LUA_TTABLE);
        size_t count=lua_rawlen(L,1);
        luaL_argcheck(L,count>0,1,"expected animation frames");
        float speed=animationPeriod(L,2,count,1.f/30);
        const char* prefix=luaL_optstring(L,3,"");
        // Stage names on the Lua stack so a validation error keeps the old animation intact.
        lua_createtable(L,static_cast<int>(count),0);
        for(size_t i=1;i<=count;i++) {
            lua_rawgeti(L,1,i);
            const char* name=luaL_checkstring(L,-1);
            if(*prefix) {
                size_t len=std::strlen(prefix);
                lua_pushfstring(L,"%s%s%s",prefix,prefix[len-1]=='/'?"":"/",name);
                lua_remove(L,-2);
            }
            if(!lookup(s,lua_tostring(L,-1))) return luaL_error(L,"animation image '%s' not found",lua_tostring(L,-1));
            lua_rawseti(L,-2,i);
        }
        n.frames.clear();
        for(size_t i=1;i<=count;i++) { lua_rawgeti(L,-1,i); n.frames.emplace_back(lua_tostring(L,-1)); lua_pop(L,1); }
        n.frameTime=speed;n.animationStopped=false;
        // The first frame is installed even when an existing animation is paused.
        animate(L,s,n,0);
        if(n.paused) n.elapsed=-s.frameDelta;
    } else if(k=="StopAnimation" && !n.frames.empty()) n.animationStopped=true;
    return 0;
}
int arenaIndex(lua_State* L,const Battle& s,Key k) {
    const auto& t=s.target; const auto& c=s.current;
    if(k=="width") return number(L,t.w);
    if(k=="height") return number(L,t.h);
    if(k=="x") return number(L,t.x);
    if(k=="y") return number(L,t.y);
    if(k=="currentwidth") return number(L,c.w);
    if(k=="currentheight") return number(L,c.h);
    if(k=="currentx") return number(L,c.x);
    if(k=="currenty") return number(L,c.y+5);
    bool moving=c.x!=t.x || c.y!=t.y, resizing=c.w!=t.w || c.h!=t.h;
    if(k=="isMoving" || k=="ismoving") return boolResult(L,moving);
    if(k=="isResizing" || k=="isresizing") return boolResult(L,resizing);
    if(k=="isModifying" || k=="ismodifying") return boolResult(L,moving||resizing);
    if(k=="innerColor" || k=="innerColor32") return color(L,s.inner,k=="innerColor"?1:255);
    if(k=="outerColor" || k=="outerColor32") return color(L,s.outer,k=="outerColor"?1:255);
    return 0;
}
int playerIndex(lua_State* L,const Battle& s,Key k) {
    if(k=="hp") return number(L,s.hp);
    if(k=="lastenemychosen" || k=="lasthitmultiplier") return encounterPlayerCommand(L,k.data());
    if(k=="maxhp") return number(L,s.maxhp);
    if(k=="maxhpshift" || k=="MaxHPShift") return number(L,s.maxhp-utpr::baseHealth(s.lv));
    if(k=="weapon" || k=="armor") return str(L,battleEquipped(L,k=="weapon"));
    if(k=="weaponatk" || k=="armordef") return number(L,battleEquipmentStat(L,k=="weaponatk"));
    if(k=="atk") return number(L,s.atk);
    if(k=="def") return number(L,s.def);
    if(k=="lv") return number(L,s.lv);
    if(k=="speed") return number(L,s.speed);
    if(k=="name") return str(L,s.name);
    if(k=="ishurting" || k=="isHurting") return boolResult(L,s.invincible>0);
    if(k=="debugInvincible") return boolResult(L,s.debugInvincible);
    if(k=="ismoving" || k=="isMoving") return boolResult(L,s.moving);
    return 0;
}
int read(lua_State* L) {
    auto& h=handle(L,1); auto& s=state(L);
    const char* key=lua_type(L,2)==LUA_TSTRING?lua_tostring(L,2):"";
    Key k=key;
    if(h.view==Kind::Arena) {
        if(auto n=arenaIndex(L,s,k)) return n;
    } else {
        auto& n=*h.node;
        // Lua keeps the letter controller alive after its text discards the rendered glyph.
        if(k=="isactive") return boolResult(L,n.active || n.glyph || (h.view==Kind::Sprite && n.kind==Kind::Bullet));
        if(!n.active && h.view==Kind::Sprite && n.kind!=Kind::Bullet && k!="Remove" && k!="Dust") return luaL_error(L,"sprite has been removed");
        if(in(k,{"x","y","absx","absy"})) {
            if(n.glyph && (k=="absx" || k=="absy")) refreshLetterOrigin(L,n);
            auto p=position(s,h,k=="absx" || k=="absy");
            return number(L,k=="x" || k=="absx"?p.x:p.y);
        }
        if(k=="sprite" && h.view!=Kind::Sprite) {
            lua_getuservalue(L,1); lua_rawgetp(L,-1,&spriteKey); return 1;
        }
        if(h.view==Kind::Player) {
            if(auto result=playerIndex(L,s,k)) return result;
        } else if(h.view==Kind::Bullet) {
            if(k=="OnHit") {lua_getuservalue(L,1);lua_rawgetp(L,-1,&hitKey);return 1;}
            if(!n.active && in(k,{"ppcollision","ppchanged"})) return luaL_error(L,"bullet has been removed");
            if(k=="ppcollision") return boolResult(L,n.pp);
            if(k=="ppchanged") return boolResult(L,n.ppChanged);
            if(k=="isPersistent") return boolResult(L,n.persistent);
        } else {
            if(k=="shader") {
                lua_getuservalue(L,1);lua_rawgetp(L,-1,&shaderKey);
                if(lua_isnil(L,-1)) {
                    lua_pop(L,1);n.shader=pushNewShader(L);
                    lua_pushvalue(L,-1);lua_rawsetp(L,-3,&shaderKey);
                }
                return 1;
            }
            if(k=="spritename") return str(L,n.blankFrame?"blank":n.image);
            if(k=="pixeloutline") return boolResult(L,n.pixelOutlineWidth>0);
            if(k=="pixeloutlinewidth") return number(L,n.pixelOutlineWidth);
            if(k=="z" || k=="absz") return number(L,k=="z"?n.z:absoluteDepth(n));
            if(k=="width") return number(L,n.texture->width);
            if(k=="height") return number(L,n.texture->height);
            if(k=="xscale") return number(L,n.scale.x);
            if(k=="yscale") return number(L,n.scale.y);
            if(k=="xpivot") return number(L,n.pivot.x);
            if(k=="ypivot") return number(L,n.pivot.y);
            if(k=="rotation") return number(L,n.rotation);
            if(k=="color" || k=="color32") return color(L,n.color,k=="color"?1.:255.);
            if(k=="alpha") return number(L,n.color[3]);
            if(k=="alpha32") return number(L,spriteColorByte(n.color[3]));
            if(k=="currentframe") return number(L,frame(n));
            if(k=="currenttime") {
                if(n.frames.empty()) return number(L,0);
                return number(L,animationComplete(n)?duration(n):animationTime(n));
            }
            if(k=="totaltime") return number(L,duration(n));
            if(k=="animationspeed") return number(L,n.frames.empty()?0:n.frameTime);
            if(k=="animcomplete") return boolResult(L,animationComplete(n));
            if(k=="animationpaused") {if(n.frames.empty()){lua_pushnil(L);return 1;}return boolResult(L,n.paused);}
            if(k=="loopmode") return str(L,n.loop);
        }
        if(k=="layer" && h.view!=Kind::Player) {
            if(n.glyph || n.eventSprite) return str(L,"none");
            if(auto parent=n.parent.lock(); parent && parent->hudGroupName) {
                std::string_view name=parent->hudGroupName;
                lua_pushlstring(L,name.data(),name.size()-5);
                return 1;
            }
            if(n.monsterSprite && !n.parent.expired()) return str(L,"specialEnemyLayer");
            if(h.view==Kind::Sprite && n.kind==Kind::Bullet && (n.layer.projectile || !n.parent.expired()))
                return str(L,"BulletPool");
            if(h.view==Kind::Bullet && !n.layer.projectile && !n.layer.name.empty()) {
                // The original bullet getter strips the six-character "Bullet" suffix
                // even when the projectile is attached to a regular five-character "Layer".
                auto end=n.layer.name.size()-1;
                while(end>0 && (static_cast<unsigned char>(n.layer.name[end])&0xc0)==0x80) --end;
                lua_pushlstring(L,n.layer.name.data(),end);return 1;
            }
            return str(L,n.layer.name);
        }
    }
    char spelling[64];
    auto canonical=resolveMethod(h.view,k,spelling);
    if(!canonical.empty()) {
        lua_pushvalue(L,1); lua_pushlstring(L,canonical.data(),canonical.size()); lua_pushcclosure(L,method,2); return 1;
    }
    lua_getuservalue(L,1); lua_pushvalue(L,2); lua_rawget(L,-2); return 1;
}
int write(lua_State* L) {
    auto& h=handle(L,1); auto& s=state(L);
    Key k=lua_type(L,2)==LUA_TSTRING?lua_tostring(L,2):"";
    if(h.view==Kind::Arena) {
        if(k=="innerColor" || k=="innerColor32") setColor(L,3,s.inner,k=="innerColor"?1.:255.);
        else if(k=="outerColor" || k=="outerColor32") setColor(L,3,s.outer,k=="outerColor"?1.:255.);
        else return luaL_error(L,"unknown or read-only arena property");
        return 0;
    }
    auto& n=*h.node;
    if(!n.active && n.kind!=Kind::Bullet) return luaL_error(L,"object has been removed");
    if(!n.active && h.view==Kind::Bullet) {
        if(in(k,{"x","y","absx","absy"})) return 0;
        if(k=="ppcollision") return luaL_error(L,"bullet has been removed");
    }
    if(h.view==Kind::Player) {
        if(k=="hp") setHealth(L,s,healthValue(L,3));
        else if(k=="maxhp") shiftMaxHealth(L,s,luaL_checkinteger(L,3),true,0,false,false);
        else if(k=="lv") {
            int level=static_cast<int>(std::clamp<lua_Integer>(luaL_checkinteger(L,3),1,99));
            if(level==s.lv) return 0;
            int shift=s.maxhp-utpr::baseHealth(s.lv);
            s.lv=level;
            s.exp=level==1?0:utpr::thresholds[std::min(level,20)-2];
            s.atk=utpr::baseAttack(level); s.def=utpr::baseDefense(level);
            setLevelHealth(s,utpr::baseHealth(level)+shift);
        } else if(k=="speed") s.speed=numeric(L,3);
        else if(k=="atk") s.atk=static_cast<int>(luaL_checkinteger(L,3));
        else if(k=="def") s.def=static_cast<int>(luaL_checkinteger(L,3));
        else if(k=="name") {
            const char* name=luaL_checkstring(L,3);
            size_t bytes=0,chars=0;
            while(name[bytes]) {
                if((static_cast<unsigned char>(name[bytes]) & 0xc0)!=0x80 && ++chars>9) break;
                ++bytes;
            }
            s.name.assign(name,bytes);
        } else return luaL_error(L,"unknown or read-only player property");
        return 0;
    }
    if(in(k,{"x","y","absx","absy"})) {
        bool abs=k=="absx" || k=="absy";
        if(!abs && h.view==Kind::Bullet) {
            auto c=center(s.current);
            if(k=="x") n.pos.x=numeric(L,3)+c.x;
            else n.pos.y=numeric(L,3)+c.y;
            return 0;
        }
        if(abs && n.glyph) refreshLetterOrigin(L,n);
        auto p=position(s,h,abs);
        (k=="x" || k=="absx" ? p.x : p.y)=numeric(L,3);
        move(s,h,p,abs,true);
    } else if(h.view==Kind::Sprite && (k=="z" || k=="absz")) {
        double parentDepth=k=="absz"?absoluteDepth(n)-n.z:0;
        n.z=numeric(L,3)-parentDepth;
    } else if(k=="layer") {
        if(n.glyph || n.eventSprite) return luaL_error(L,"event and letter sprite layers cannot be changed");
        const char* layerName=luaL_checkstring(L,3);
        if(h.view!=Kind::Bullet && !std::strcmp(layerName,"BasisNewest")) layerName="BelowArena";
        const auto* layer=findLayer(s,layerName,h.view==Kind::Bullet);
        if(layer && (!(n.layer==*layer) || !n.parent.expired())) {
            setParent(n,nullptr); n.layer=*layer; reorder(s,h.node,true);
        }
    } else if(h.view==Kind::Bullet && k=="isPersistent") n.persistent=flag(L,3);
    else if(h.view==Kind::Bullet && k=="OnHit") {
        if(!lua_isnil(L,3)) luaL_checktype(L,3,LUA_TFUNCTION);
        lua_getuservalue(L,1);lua_pushvalue(L,3);lua_rawsetp(L,-2,&hitKey);
    }
    else if(h.view==Kind::Bullet && k=="ppcollision") {n.pp=flag(L,3); n.ppChanged=true;}
    else if(h.view==Kind::Sprite && k=="xscale") applySpriteScale(L,s,n,{numeric(L,3),n.scale.y});
    else if(h.view==Kind::Sprite && k=="yscale") applySpriteScale(L,s,n,{n.scale.x,numeric(L,3)});
    else if(h.view==Kind::Sprite && k=="pixeloutline") n.pixelOutlineWidth=flag(L,3)?std::max(1,n.pixelOutlineWidth):0;
    else if(h.view==Kind::Sprite && k=="pixeloutlinewidth") {
        const auto width=luaL_checkinteger(L,3);
        luaL_argcheck(L,width>=0 && width<=2,3,"expected an outline of 0, 1 or 2 pixels");
        n.pixelOutlineWidth=static_cast<int>(width);
    }
    else if(h.view==Kind::Sprite && k=="xpivot") n.pivot.x=numeric(L,3);
    else if(h.view==Kind::Sprite && k=="ypivot") n.pivot.y=numeric(L,3);
    else if(h.view==Kind::Sprite && (k=="color" || k=="color32")) setColor(L,3,n.color,k=="color"?1.:255.);
    else if(h.view==Kind::Sprite && k=="alpha") n.color[3]=std::clamp(numeric(L,3),0.,1.);
    else if(h.view==Kind::Sprite && k=="alpha32") {
        // Assigning an alpha byte converts the entire tint to Color32.
        double byte=std::fmod(std::trunc(numeric(L,3)),256.);
        for(size_t i=0;i<3;++i) n.color[i]=spriteColorByte(n.color[i])/255.;
        n.color[3]=(byte<0?byte+256.:byte)/255.;
    }
    else if(h.view==Kind::Sprite && k=="rotation") {
        n.rotation=degrees(numeric(L,3));
        applySpriteRotation(n);
    } else if(h.view==Kind::Sprite && k=="loopmode") {
        size_t size;
        const char* value=luaL_checklstring(L,3,&size);
        char mode[sizeof("ONESHOTEMPTY")]={};
        if(size>=sizeof(mode))return luaL_argerror(L,3,"invalid animation loop mode");
        std::transform(value,value+size,mode,[](unsigned char c){return char(std::toupper(c));});
        if(!in(Key(mode,size),{"LOOP","ONESHOT","ONESHOTEMPTY"}))return luaL_argerror(L,3,"invalid animation loop mode");
        n.loop=mode;
        if(!n.frames.empty())n.elapsed=std::fmod(n.elapsed,duration(n));
    } else if(h.view==Kind::Sprite && k=="currentframe") {
        auto f=luaL_checkinteger(L,3);
        if(n.animationStopped || n.frames.empty())return luaL_error(L,"no active animation");
        luaL_argcheck(L,f>=1 && f<=static_cast<lua_Integer>(n.frames.size()),3,"frame outside animation");
        const float progress=std::fmod(n.elapsed/n.frameTime,1.f);
        n.elapsed=static_cast<float>(f-1)*n.frameTime+progress*n.frameTime;
    } else if(h.view==Kind::Sprite && k=="currenttime") {
        float time=static_cast<float>(numeric(L,3));
        if(n.animationStopped || n.frames.empty())return luaL_error(L,"no active animation");
        luaL_argcheck(L,time>=0 && time<=duration(n),3,"time outside animation");
        n.elapsed=std::fmod(time,duration(n));
    } else if(h.view==Kind::Sprite && k=="animationpaused") {
        if(n.frames.empty())return luaL_error(L,"no animation to pause");
        luaL_checktype(L,3,LUA_TBOOLEAN);
        n.paused=lua_toboolean(L,3)!=0;
    } else if(h.view==Kind::Sprite && k=="animationspeed") {
        if(n.frames.empty())return luaL_error(L,"no animation to change");
        const float progress=n.elapsed/duration(n);
        n.frameTime=animationPeriod(L,3,n.frames.size(),0);
        n.elapsed=std::fmod(progress*duration(n),duration(n));
    } else {
        char spelling[64];
        if(k=="isactive" || !resolveMethod(h.view,k,spelling).empty()
           || (h.view==Kind::Bullet && in(k,{"sprite","ppchanged"}))
           || (h.view==Kind::Sprite && in(k,{"width","height","animcomplete","spritename","totaltime"})))
            return luaL_error(L,"read-only property");
        lua_getuservalue(L,1); lua_pushvalue(L,2); lua_pushvalue(L,3); lua_rawset(L,-3);
    }
    return 0;
}
void onHit(lua_State* L,const NodePtr& node) {
    const int base=lua_gettop(L);
    lua_rawgeti(L,LUA_REGISTRYINDEX,node->reference);
    lua_getuservalue(L,-1);
    lua_rawgetp(L,-1,&hitKey);
    if(lua_isnil(L,-1)) {
        lua_pop(L,1); lua_rawgetp(L,-1,&envKey);
        lua_getfield(L,-1,"OnHit");
    }
    if(lua_isnil(L,-1)) {
        lua_pop(L,1);
        lua_pushcfunction(L,[](lua_State* l){hurt(l,state(l),3,1.7);return 0;});
    }
    lua_pushvalue(L,base+1);
    if(lua_pcall(L,1,0,0)!=LUA_OK) {
        const char* message=lua_tostring(L,-1);
        std::string err=message ? message : "OnHit callback failed";
        lua_settop(L,base); throw std::runtime_error(err);
    }
    lua_settop(L,base);
}
BattleSpriteView spriteView(const Node& n) {
    auto t=transform(n);
    double sx=std::hypot(t.a,t.b),sy=sx?(t.a*t.d-t.b*t.c)/sx:std::hypot(t.c,t.d);
    const auto& c=n.color;
    BattleSpriteView view{n.image.c_str(),t.x,t.y,static_cast<double>(n.texture->width),static_cast<double>(n.texture->height),
            sx,sy,std::atan2(t.b,t.a)*180/pi,n.pivot.x,n.pivot.y,c[0],c[1],c[2],c[3],
            n.kind==Kind::Player,n.kind==Kind::Bullet,n.shader,{t.a,t.b,t.c,t.d}};
    view.pixelOutlineWidth=n.pixelOutlineWidth;
    if(n.glyph && n.texture==&n.glyph->dimensions) {
        view.atlas=&n.glyph->atlas;
        view.atlasTexture=n.glyph->texture;
        view.region=n.glyph->region;
    } else if(n.imported && n.texture==&n.imported->dimensions) {
        view.width=n.imported->drawnSize.x;
        view.height=n.imported->drawnSize.y;
        view.atlas=&n.imported->path;
        view.atlasTexture=n.imported->texture;
    }
    return view;
}
bool soulImageVisible(const Battle& s) {
    return s.frozen || (s.showSoul && s.blinkVisible);
}
void walkScene(const Battle& s,const NodePtr& n,void (*draw)(const BattleSpriteView&),MaskPainter mask,ParticlePainter particles) {
    if(!n->active) return;
    if(n->effect) {if(particles)paintEmission(*n->effect,particles);return;}
    auto view=spriteView(*n);
    if(n->paintContent) {
        if(draw) n->paintContent(view);
        return;
    }
    bool stencil=n->mask==SpriteMask::Stencil || n->mask==SpriteMask::InvertedStencil;
    bool visible=n->glyph?n->glyph->visible:(n->kind!=Kind::Player || soulImageVisible(s));
    if(!stencil && visible && n->color[3]>0 && (view.atlas || n->image!="empty") && draw) draw(view);
    if(n->glyph && !n->glyph->hasChildren) return;
    bool entered=false;
    for(const auto& child:s.nodes) if(child->parent.lock()==n) {
        if(!entered && mask && n->mask!=SpriteMask::Off) { mask(view,n->mask,true); entered=true; }
        walkScene(s,child,draw,mask,particles);
    }
    if(entered) mask(view,n->mask,false);
}
} // namespace

std::filesystem::path relativeSpriteFile(std::string_view name) {
    if(!name.empty() && (name.front()=='/' || name.front()=='\\')) name.remove_prefix(1);
    auto file=std::filesystem::u8path(std::string(name)+".png");
    if(file.has_root_path() || std::find(file.begin(),file.end(),"..")!=file.end()) return {};
    return file;
}

struct LetterSprites {
    NodePtr root=std::make_shared<Node>();
    std::vector<NodePtr> letters;
};
Vector2 textContainerPosition(lua_State* L,const TextContainer& container,bool world) {
    const auto& n=*container.node;
    Point p=n.pos;
    if(auto parent=n.parent.lock()) {
        refreshLetterOrigin(L,*parent);
        auto anchor=anchorOffset(n,*parent);
        p.x+=anchor.x; p.y+=anchor.y;
    }
    if(world) p=absolute(n);
    return {float(p.x),float(p.y)};
}
void moveTextContainer(lua_State* L,TextContainer& container,Vector2 position,bool world) {
    auto& n=*container.node;
    Point p{position.x,position.y};
    if(auto parent=n.parent.lock()) {
        refreshLetterOrigin(L,*parent);
        if(world) {setAbsolute(n,p);return;}
        auto anchor=anchorOffset(n,*parent);
        p.x-=anchor.x; p.y-=anchor.y;
    }
    n.pos=p;
}
void anchorTextContainer(TextContainer& container,Vector2 anchor) {container.node->anchor={anchor.x,anchor.y};}
void resetTextContainerScale(TextContainer& container) {container.node->scenePose={};}
std::array<float,4> textContainerAxes(const TextContainer& container) {
    auto t=transform(*container.node);
    return {float(t.a),float(t.b),float(t.c),float(t.d)};
}
void parentTextContainer(lua_State* L,int parentIndex,std::shared_ptr<TextContainer>& container,Vector2 position,
                         Vector2 anchor,const std::shared_ptr<LetterSprites>& letters,std::function<void(lua_State*)> onRemove) {
    NodePtr parent;
    if(parentIndex) {
        auto* h=static_cast<Handle*>(luaL_testudata(L,parentIndex,handleMeta));
        if(!h || h->view!=Kind::Sprite || !h->node || !h->node->active)
            throw std::runtime_error("text.SetParent requires an active sprite");
        parent=h->node;
        if(parent->eventSprite) throw std::runtime_error("an overworld event sprite cannot parent text");
        refreshLetterOrigin(L,*parent);
        for(auto p=parent;p;p=p->parent.lock()) {
            if((letters && p==letters->root) || (container && p==container->node))
                throw std::runtime_error("text cannot be parented to its own descendants");
        }
    }
    if(!container) {
        static const TextureData empty;
        container=std::make_shared<TextContainer>();
        container->node->texture=&empty;
        container->node->pos={position.x,position.y};
        anchorTextContainer(*container,anchor);
    }
    auto& n=*container->node;
    auto& children=state(L).textChildren;
    auto previous=n.parent.lock();
    if(auto old=previous) {
        refreshLetterOrigin(L,*old);
        auto range=children.equal_range(old.get());
        for(auto it=range.first;it!=range.second;) {
            auto child=it->second.lock();
            if(!child || child==container) it=children.erase(it);
            else ++it;
        }
    }
    const auto before=transform(n);
    setParent(n,parent);
    const auto after=transform(n);
    const double x=std::hypot(after.a,after.b),y=std::hypot(after.c,after.d);
    if(x>1e-8) n.scenePose.scaleX*=std::hypot(before.a,before.b)/x;
    if(y>1e-8) n.scenePose.scaleY*=std::hypot(before.c,before.d)/y;
    if(letters) letters->root->parent=container->node;
    container->onRemove=std::move(onRemove);
    if(parent) {
        children.emplace(parent.get(),container);
        if(parent->glyph) parent->glyph->hasChildren=true;
    }
    if(n.paintContent && previous!=parent) reorder(state(L),container->node,true);
}
bool textLayerExists(lua_State* L,const char* name) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&stateKey);
    auto* battle=static_cast<Battle*>(lua_touserdata(L,-1));
    lua_pop(L,1);
    return battle && findLayer(*battle,name,false);
}
void showTextContainer(lua_State* L,TextContainer& text,const std::string& layer,
                       std::function<void(const BattleSpriteView&)> paint) {
    auto& s=state(L);
    auto& n=*text.node;
    const SceneLayer target{layer=="BasisNewest"?"BelowArena":layer};
    if(!n.paintContent) s.nodes.push_back(text.node);
    else if(n.parent.expired() && !(n.layer==target)) {
        n.layer=target;
        reorder(s,text.node,true);
    }
    n.layer=target;
    n.paintContent=std::move(paint);
}
void hideTextContainer(lua_State* L,TextContainer& text) {
    if(!text.node->paintContent) return;
    auto& nodes=state(L).nodes;
    nodes.erase(std::remove(nodes.begin(),nodes.end(),text.node),nodes.end());
    text.node->paintContent={};
}
bool hasTextPainter(const TextContainer& text) { return bool(text.node->paintContent); }
void reorderTextContainer(lua_State* L,TextContainer& text,const TextContainer& other,bool above) {
    reorder(state(L),text.node,above,other.node);
}
std::shared_ptr<LetterSprites> makeLetterSprites(LetterOrigin origin,bool hudText) {
    auto run=std::make_shared<LetterSprites>();
    static const TextureData empty;
    static const TextureData hudRect{15,15};
    run->root->texture=hudText?&hudRect:&empty;
    run->root->pivot={0,0};
    run->root->image="empty";
    run->root->letterOrigin=std::move(origin);
    return run;
}
void setLetterLayout(lua_State* L,LetterSprites& run,size_t i,const LetterLayout& layout) {
    bool fresh=i==run.letters.size();
    if(fresh) {
        auto n=std::make_shared<Node>();
        n->glyph=std::make_unique<GlyphImage>();
        n->image="empty";n->texture=&n->glyph->dimensions;
        n->layer={"none"};n->pivot={0,0};n->parent=run.root;
        const auto anchor=anchorOffset(*n,*run.root);
        n->pos={-anchor.x,-anchor.y};
        pushHandle(L,Kind::Sprite,n);
        n->reference=luaL_ref(L,LUA_REGISTRYINDEX);
        run.letters.push_back(n);
        state(L).nodes.push_back(n);
    }
    auto& n=*run.letters[i];
    auto& g=*n.glyph;
    if(n.parent.lock()==run.root) {
        n.pos.x+=layout.bottomLeft.x-g.layout.x;
        n.pos.y+=layout.bottomLeft.y-g.layout.y;
    }
    n.scale.x*=layout.scale/g.scale;n.scale.y*=layout.scale/g.scale;
    g.layout={layout.bottomLeft.x,layout.bottomLeft.y};g.scale=layout.scale;
    if(fresh || g.color!=layout.color) {
        n.color=layout.color;
        g.color=layout.color;
    }
    g.atlas=layout.atlas;g.texture=&layout.texture;g.region=layout.source;
    g.dimensions.width=int(layout.source.width);g.dimensions.height=int(layout.source.height);
}
void recolorLetters(LetterSprites& run,const LetterTint& oldTint,const LetterTint& newTint) {
    for(auto& n:run.letters) {
        if(n->glyph->color==oldTint) n->glyph->color=newTint;
        if(n->color==oldTint) n->color=newTint;
    }
}
void trimLetterSprites(lua_State* L,LetterSprites& run,size_t count) {
    while(run.letters.size()>count) {
        removeNode(L,state(L),run.letters.back());
        run.letters.pop_back();
    }
}
void pushLetterList(lua_State* L,const LetterSprites& run) {
    lua_createtable(L,static_cast<int>(run.letters.size()),0);
    int index=1;
    for(auto& n:run.letters) if(n->active) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,n->reference);lua_rawseti(L,-2,index++);
    }
}
void setLetterAppearance(LetterSprites& run,size_t i,bool visible,Vector2 offset) {
    auto& n=*run.letters[i];
    auto& glyph=*n.glyph;
    glyph.visible=visible;
    n.pos.x+=offset.x-glyph.offset.x;
    n.pos.y+=offset.y-glyph.offset.y;
    glyph.offset={offset.x,offset.y};
}
void visitLetterSprites(lua_State* L,const LetterSprites& run,void (*draw)(const BattleSpriteView&)) {
    refreshLetterOrigin(L,*run.root);
    walkScene(state(L),run.root,draw,nullptr,nullptr);
}

static void registerScene(lua_State* L,bool overworld) {
    luaL_newmetatable(L,stateMeta);
    lua_pushcfunction(L,[](lua_State* p){static_cast<Battle*>(lua_touserdata(p,1))->~Battle();return 0;});
    lua_setfield(L,-2,"__gc"); lua_pop(L,1);
    luaL_newmetatable(L,handleMeta);
    lua_pushcfunction(L,read); lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,write); lua_setfield(L,-2,"__newindex");
    lua_pushcfunction(L,[](lua_State* p){handle(p,1).~Handle();return 0;}); lua_setfield(L,-2,"__gc");
    lua_pop(L,1);
    auto& s=*new(lua_newuserdata(L,sizeof(Battle))) Battle;
    luaL_setmetatable(L,stateMeta); lua_rawsetp(L,LUA_REGISTRYINDEX,&stateKey);
    s.overworld=overworld;
    int root=0;
    for(const char* var:{"UTPRModRoot","UTPRDefaultRoot"}) {
        lua_getglobal(L,var);
        if(lua_isstring(L,-1)) s.roots[root]=std::filesystem::u8path(lua_tostring(L,-1));
        lua_pop(L,1); ++root;
    }
    lua_pushinteger(L,2); lua_pushcclosure(L,create,1); lua_setglobal(L,"CreateSprite");
    lua_pushboolean(L,false); lua_pushcclosure(L,createLayer,1); lua_setglobal(L,"CreateLayer");
    if(overworld) return;
    pushHandle(L,Kind::Arena,{}); lua_setglobal(L,"Arena");
    spawn(L,s,Kind::Player,"ut-heart",{"none"},center(s.current)); lua_setglobal(L,"Player");
    s.soul->color={1,0,0,1};
    lua_pushglobaltable(L);bindProjectileFactories(L,-1);lua_pop(L,1);
    lua_pushboolean(L,true); lua_pushcclosure(L,createLayer,1); lua_setglobal(L,"CreateProjectileLayer");
    lua_pushcfunction(L,setPP); lua_setglobal(L,"SetPPCollision");
    lua_pushcfunction(L,[](lua_State* l){state(l).frameBased=flag(l,1);return 0;});lua_setglobal(L,"SetFrameBasedMovement");
    lua_pushcfunction(L,[](lua_State* l){playerDefenseEnabled=flag(l,1);return 0;});lua_setglobal(L,"AllowPlayerDef");
}
static const SceneLayer hudLayer{"",false,EnemyPlane::None,true};
static int saveAsgoreCheckpoint(lua_State* L) {
    const int attempt=static_cast<int>(luaL_checkinteger(L,1));
    const bool hate=lua_toboolean(L,2)!=0;
    const int burning=static_cast<int>(luaL_checkinteger(L,3));
    const double drain=luaL_checknumber(L,4);
    const lua_Integer charge=luaL_optinteger(L,6,0);
    luaL_argcheck(L,charge>=0 && charge<=std::numeric_limits<int>::max(),6,"charge out of range");
    const lua_Integer armorPhases=luaL_optinteger(L,7,0);
    luaL_argcheck(L,armorPhases>=0 && armorPhases<=std::numeric_limits<int>::max(),7,"armor duration out of range");
    const lua_Integer healCooldown=luaL_optinteger(L,13,0);
    luaL_argcheck(L,healCooldown>=0 && healCooldown<=5,13,"heal cooldown out of range");
    AsgorePhaseTwoProgress progress;
    const bool midpoint=!lua_isnoneornil(L,14);
    if(midpoint) {
        luaL_argcheck(L,!lua_toboolean(L,5) && lua_toboolean(L,12),14,"progress requires phase two");
        auto integer=[L](int index,int fallback,int minimum,int maximum) {
            const auto value=luaL_optinteger(L,index,fallback);
            luaL_argcheck(L,value>=minimum && value<=maximum,index,"checkpoint value out of range");
            return static_cast<int>(value);
        };
        constexpr int limit=std::numeric_limits<int>::max();
        progress.hits=integer(14,0,AsgorePhaseTwoProgress::firstSavedHit,AsgorePhaseTwoProgress::lastSavedHit);
        progress.round=integer(15,1,1,limit);
        progress.mendCooldown=integer(16,0,0,3);
        progress.pendingBurn=integer(17,0,0,limit);
        progress.burnTicks=integer(18,0,0,limit);
        progress.nextBurnTickIn=luaL_optnumber(L,19,0);
        luaL_argcheck(L,std::isfinite(progress.nextBurnTickIn) && progress.nextBurnTickIn>=0,19,"burn timer out of range");
    }
    try {
        const auto& s=state(L);
        AsgoreCheckpoint save;
        save.opening=lua_toboolean(L,5)!=0;
        if(!save.opening) {
            save.charge=static_cast<int>(charge);
            save.armorPhases=static_cast<int>(armorPhases);
            save.counter=lua_toboolean(L,8)!=0;
            save.endure=lua_toboolean(L,9)!=0;
            save.tauntPending=lua_toboolean(L,10)!=0;
            save.counterTurn=lua_toboolean(L,11)!=0;
            save.phaseTwo=lua_toboolean(L,12)!=0;
            save.healCooldown=static_cast<int>(healCooldown);
            if(midpoint) save.progress=progress;
        }
        auto& p=save.player;
        p.level=s.lv; p.hp=s.hp; p.maxhp=s.maxhp; p.name=s.name;
        p.exp=s.exp; p.gold=s.gold; p.defense=s.def;
        p.weapon=battleEquipped(L,true); p.armor=battleEquipped(L,false); p.items=battleItemNames(L);
        p.box=s.worldBox;
        save.attack=s.atk; save.speed=s.speed; save.attempt=attempt;
        save.hate=hate; save.burning=burning; save.burnElapsed=drain;
        writeAsgoreCheckpoint(save);
        return 0;
    } catch(const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
static int loadAsgoreCheckpoint(lua_State* L) {
    try {
        auto save=readAsgoreCheckpoint();
        if(!save) throw std::runtime_error("Asgore checkpoint unavailable");
        enterWithPlayer(L,save->player);
        auto& s=state(L);
        s.atk=save->attack; s.speed=save->speed;
        lua_pushinteger(L,save->attempt); lua_pushboolean(L,save->hate);
        lua_pushinteger(L,save->burning); lua_pushnumber(L,save->burnElapsed);
        lua_pushboolean(L,save->opening);
        lua_pushinteger(L,save->charge);
        lua_pushinteger(L,save->armorPhases);
        lua_pushboolean(L,save->counter);
        lua_pushboolean(L,save->endure);
        lua_pushboolean(L,save->tauntPending);
        lua_pushboolean(L,save->counterTurn);
        lua_pushboolean(L,save->phaseTwo);
        lua_pushinteger(L,save->healCooldown);
        const auto progress=save->progress.value_or(AsgorePhaseTwoProgress{});
        lua_pushinteger(L,progress.hits);
        lua_pushinteger(L,progress.round);
        lua_pushinteger(L,progress.mendCooldown);
        lua_pushinteger(L,progress.pendingBurn);
        lua_pushinteger(L,progress.burnTicks);
        lua_pushnumber(L,progress.nextBurnTickIn);
        return 19;
    } catch(const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
void registerBattle(lua_State* L,bool debugInvincible) {
    registerScene(L,false);
    state(L).debugInvincible=debugInvincible;
    auto& layers=state(L).layers;
    layers.insert(std::find(layers.begin(),layers.end(),SceneLayer{"BelowArena"}),hudLayer);
    registerBattleInventory(L);
    lua_register(L,"SaveAsgoreCheckpoint",saveAsgoreCheckpoint);
    lua_register(L,"LoadAsgoreCheckpoint",loadAsgoreCheckpoint);
}
int createHudGroup(lua_State* L) {
    static const char* const names[]={"Stats","HPRect","UIRect",nullptr};
    static const TextureData rects[]={{580,15},{15,15},{578,42}};
    const int group=luaL_checkoption(L,1,nullptr,names);
    spawn(L,state(L),Kind::Sprite,"empty",hudLayer,{numeric(L,2),numeric(L,3)});
    auto& n=*handle(L,-1).node;
    n.texture=&rects[group]; n.hudGroupName=names[group];
    n.pivot={group==2?.5:0,0}; n.anchor={0,0};
    return 1;
}
int setHudLayer(lua_State* L) {
    const char* name=luaL_checkstring(L,1);
    auto& s=state(L);
    auto* layer=!std::strcmp(name,"default")?&hudLayer:findLayer(s,name,false);
    if(layer) for(int i=2;i<=lua_gettop(L);++i) {
        auto& n=handle(L,i).node;
        n->layer=*layer;
        reorder(s,n,true);
    }
    return 0;
}
int copySpriteParent(lua_State* L) {
    auto& n=handle(L,1).node;
    auto& sibling=handle(L,2).node;
    setParent(*n,sibling->parent.lock());
    n->layer=sibling->layer;
    reorder(state(L),n,false,sibling);
    return 0;
}
void bindProjectileFactories(lua_State* L,int environment) {
    environment=lua_absindex(L,environment);
    int mode=0;
    for(const char* name:{"CreateProjectile","CreateProjectileAbs"}) {
        lua_pushinteger(L,mode++);lua_pushvalue(L,environment);lua_pushcclosure(L,create,2);
        lua_setfield(L,environment,name);
    }
}
void pushBattlePlayer(lua_State* L) { lua_rawgeti(L,LUA_REGISTRYINDEX,state(L).soul->reference); }
Color battleHeartColor(lua_State* L) {
    const auto& rgba=state(L).soul->color;
    return {spriteColorByte(rgba[0]),spriteColorByte(rgba[1]),spriteColorByte(rgba[2]),spriteColorByte(rgba[3])};
}
BattleSpriteView deathSoulView(lua_State* L,float x,float y) {
    const auto& soul=*state(L).soul;
    auto view=spriteView(soul);
    const auto rotation=worldRotation(soul);
    view.x=x;view.y=y;
    // Game over resets the heart's rectangle to 16x16 while preserving its orientation and pivot.
    view.width=view.height=16;
    const auto& m=rotation.m;
    view.basis={m[0][0],m[1][0],m[0][1],m[1][1]};
    return view;
}
void registerOverworldSprites(lua_State* L,bool shop) {
    registerScene(L,true);
    if(shop) {
        auto& layers=state(L).layers;
        layers.erase(std::find(layers.begin(),layers.end(),SceneLayer{"Default"}));
        layers.insert(std::find(layers.begin(),layers.end(),SceneLayer{"BelowUI"}),SceneLayer{"Default"});
    }
}
void beginBattleWave(lua_State* L,double width,double height) {
    auto& s=state(L);
    s.target=Rect{}; s.target.w=width; s.target.h=height; applyArena(s,s.target);
    setAbsolute(*s.soul,center(s.current)); s.wave=true; s.setControlOverride(false); s.carry=true;
}
void enterEncounterArena(lua_State* L,double width,double height,bool defending) {
    auto& s=state(L);
    s.target.w=width;s.target.h=height;
    setAbsolute(*s.soul,{s.current.x,s.current.y+70});
    s.wave=defending;s.setControlOverride(!defending);
    s.blinkVisible=true;
}
Vector2 battleTextAnchor(lua_State* L) {
    const auto& r=state(L).current;
    return {float(r.x-267),float(r.y+5+r.h-14)};
}
double arenaResizeProgress(lua_State* L) {
    auto& s=state(L);
    auto ratio=[](double a,double b) {
        if(a==b)return 1.;
        if(a*b<=0)return 0.;
        return std::min(std::abs(a),std::abs(b))/std::max(std::abs(a),std::abs(b));
    };
    return std::min({ratio(s.current.w,s.target.w),ratio(s.current.h,s.target.h),
                     ratio(s.current.x,s.target.x),ratio(s.current.y,s.target.y)});
}
void removeWaveProjectiles(lua_State* L) {
    auto& s=state(L);
    const auto live=s.nodes;
    for(auto& n:live) if(n->kind==Kind::Bullet && !n->persistent) removeNode(L,s,n);
}
void resetEncounterArena(lua_State* L,bool immediate) {
    auto& s=state(L);
    s.wave=false; s.setControlOverride(true);
    s.invincible=0;
    s.blinkVisible=true;
    s.carry=false; s.target.x=320; s.target.y=Rect{}.y;
    s.target.w=565; s.target.h=130;
    auto reset=immediate?s.target:s.current; reset.x=s.target.x; reset.y=s.target.y; applyArena(s,reset);
}
void freezeBattleControls(lua_State* L,bool frozen) {
    auto& s=state(L);
    if(s.frozen==frozen) return;
    s.frozen=frozen;
    if(!s.wave) return;
    if(frozen) s.controlBeforePause=s.control;
    s.setControlOverride(frozen || s.controlBeforePause);
}
static void stepArenaAndPlayer(lua_State* L,Battle& s,double dt) {
    auto towards=[dt](double from,double to,double speed) { return from+std::clamp(to-from,-speed*dt,speed*dt); };
    const auto& a=s.current; const auto& b=s.target;
    applyArena(s,{towards(a.x,b.x,500),towards(a.y,b.y,500),towards(a.w,b.w,1000),towards(a.h,b.h,1000)});
    if(s.hurtSoundDelay>=0) --s.hurtSoundDelay;
    if(s.invincible>0) {
        constexpr float blinkCycle=.18f;
        s.invincible-=static_cast<float>(dt);
        s.blinkVisible=s.invincible<=0 || std::fmod(s.invincible,blinkCycle)<=blinkCycle/2;
    }
    if(s.wave && !s.control) {
        auto old=absolute(*s.soul);
        double dx=held(L,"Right")-held(L,"Left"),dy=held(L,"Up")-held(L,"Down");
        int cancel=inputState(L,"Cancel");
        if(cancel==1) s.halfSpeed=true;
        else if(cancel==-1) s.halfSpeed=false;
        double speed=s.speed*(s.halfSpeed?.5:1.);
        double seconds=s.frameBased?1./60:dt;
        Point p{old.x+dx*seconds*speed,old.y+dy*seconds*speed};
        constrain(s,p); s.moving=old.x!=p.x || old.y!=p.y; setAbsolute(*s.soul,p);
    }
}
void stepBattle(lua_State* L,double dt) {
    auto& s=state(L);
    if(!std::isfinite(dt) || dt<0) throw std::invalid_argument("invalid frame duration");
    s.frameDelta=static_cast<float>(dt);
    if(!s.frozen) stepArenaAndPlayer(L,s,dt);
    const auto live=s.nodes;
    for(auto& n:live) {
        if(!n->active) continue;
        if(n->effect) {
            n->effect->age+=dt;
            if(n->effect->age>=n->effect->duration)removeNode(L,s,n);
            continue;
        }
        if(!n->frames.empty() && !n->paused && !n->animationStopped) animate(L,s,*n,n->elapsed+s.frameDelta);
        if(n->kind==Kind::Bullet && collides(s,*n)) {
            onHit(L,n);
            if(deathScreenActive(L)) return;
        }
    }
}
void visitBattleScene(lua_State* L,ArenaPainter arena,void (*draw)(const BattleSpriteView&),MaskPainter mask,
                      const std::function<void(const SceneLayer&)>& afterLayer,ParticlePainter particles) {
    auto& s=state(L);
    auto meter=s.fightMeter.lock();
    for(const auto& layer:s.layers) {
        const bool paintArena=layer.enemies==EnemyPlane::Bound && s.visible && arena;
        auto c=center(s.current);
        if(paintArena) arena(c.x,c.y,s.current.w,s.current.h,s.outer,true);
        const bool rain=layer.name=="ArenaRain" && !layer.projectile;
        const bool clip=mask && !layer.projectile && (rain || layer.name=="ArenaClipped" || layer.name=="ArenaFire");
        const auto mode=rain?SpriteMask::OpenArena:SpriteMask::Box;
        BattleSpriteView bounds{};
        bool clipping=false;
        for(const auto& n:s.nodes) {
            if(n->mapSprite || n==meter || !n->parent.expired() || !(n->layer==layer)) continue;
            if(clip && !clipping) {
                bounds.image="empty";
                bounds.x=c.x; bounds.y=c.y;
                bounds.width=s.current.w; bounds.height=s.current.h;
                if(layer.name=="ArenaFire") {
                    const double bottom=c.y-s.current.h/2;
                    bounds.height=std::max(s.current.h,battleViewTop()-bottom);
                    bounds.y=bottom+bounds.height/2;
                }
                bounds.xpivot=bounds.ypivot=0.5;
                mask(bounds,mode,true);
                clipping=true;
            }
            walkScene(s,n,draw,mask,particles);
        }
        if(clipping) mask(bounds,mode,false);
        if(afterLayer)afterLayer(layer);
        if(paintArena) arena(c.x,c.y,s.current.w,s.current.h,s.inner,false);
        if(layer.enemies==EnemyPlane::Bound && meter && meter->active) walkScene(s,meter,draw,mask,particles);
    }
}
void visitParentSpriteMasks(lua_State* L,int index,MaskPainter mask,bool entering) {
    auto* h=static_cast<Handle*>(luaL_testudata(L,index,handleMeta));
    if(!h || !h->node || !h->node->active || !mask) return;
    std::vector<NodePtr> chain;
    for(auto p=h->node;p;p=p->parent.lock()) if(p->mask!=SpriteMask::Off) chain.push_back(p);
    if(entering) std::reverse(chain.begin(),chain.end());
    for(const auto& n:chain) mask(spriteView(*n),n->mask,entering);
}
void visitBattle(lua_State* L,void (*arena)(double,double,double,double),void (*player)(double,double),void (*bullet)(const char*,double,double)) {
    auto& s=state(L);
    auto c=center(s.current);
    if(s.visible && arena) arena(c.x,c.y,s.current.w,s.current.h);
    if(player && soulImageVisible(s) && s.soul->color[3]>0) {auto p=absolute(*s.soul); player(p.x,p.y);}
    if(bullet) for(const auto& n:s.nodes) if(n->kind==Kind::Bullet && n->color[3]>0 && n->image!="empty") {
        auto p=absolute(*n); bullet(n->image.c_str(),p.x,p.y);
    }
}



void changeSpriteMod(lua_State* L,const std::filesystem::path& root) {
    auto& s=state(L);
    if(s.roots[0]==root) return;
    s.roots[0]=root;
    for(auto& n:s.nodes) if(!n->hudGroupName && (!n->glyph || n->texture!=&n->glyph->dimensions)
                            && (!n->imported || n->texture!=&n->imported->dimensions))
        if(auto* asset=lookup(s,n->image)) n->texture=asset;
}
void showBattleHeart(lua_State* L,bool visible) { state(L).showSoul=visible; }
void enterWithPlayer(lua_State* L,const Traveler& traveler) {
    auto& s=state(L);
    if(traveler.box) s.worldBox=traveler.box;
    s.lv=std::clamp(traveler.level,1,99);
    s.exp=traveler.exp;s.gold=traveler.gold;
    s.atk=utpr::baseAttack(s.lv); s.def=traveler.defense;
    s.hp=std::clamp(traveler.hp,0.,999.); s.maxhp=std::clamp(static_cast<int>(traveler.maxhp),1,999);
    if(!traveler.name.empty()) s.name=traveler.name;
    restoreBattleBag(L,traveler);
}
void leaveWithPlayer(lua_State* L,Traveler& traveler) {
    auto& s=state(L);
    clearCustomBattleItems(L);
    traveler.level=s.lv;traveler.hp=s.hp;traveler.maxhp=s.maxhp;traveler.name=s.name;
    traveler.exp=s.exp;traveler.gold=s.gold;
    // Ending an encounter resets temporary battle stat changes for the map.
    traveler.defense=utpr::baseDefense(s.lv);
    traveler.armor=battleEquipped(L,false);traveler.weapon=battleEquipped(L,true);traveler.items=battleItemNames(L);
    traveler.box=s.worldBox;
}

bool addBattleRewards(lua_State* L,int experience,int gold) {
    auto& s=state(L);
    auto total=[](int base,int gain) {
        return int(std::clamp<long long>(static_cast<long long>(base)+gain,std::numeric_limits<int>::min(),99999));
    };
    s.exp=total(s.exp,experience);s.gold=total(s.gold,gold);
    if(s.lv>20) return false;
    int level=utpr::levelFromExperience(s.exp);
    if(level==s.lv) return false;
    int shift=s.maxhp-utpr::baseHealth(s.lv);
    s.lv=level;s.atk=utpr::baseAttack(level);
    s.maxhp=std::clamp(utpr::baseHealth(level)+shift,1,999);
    return true;
}

bool hasBattleSprite(lua_State* L,const char* name) { return lookup(state(L),name)!=nullptr; }

void setOverworldSpriteAngles(lua_State* L,int spriteIndex,double x,double y,double z) {
    auto& h=handle(L,spriteIndex);
    if(!h.node || !h.node->active) return;
    setWorldRotation(*h.node,euler(x,y,z));
}
std::array<double,3> overworldSpriteAngles(lua_State* L,int spriteIndex) {
    const auto rotation=worldRotation(*handle(L,spriteIndex).node);
    const auto& m=rotation.m;
    const double cosX=std::hypot(m[1][0],m[1][1]);
    const bool singular=cosX<1e-7;
    const double x=std::atan2(-m[1][2],cosX);
    const double y=singular?std::atan2(-m[2][0],m[0][0]):std::atan2(m[0][2],m[2][2]);
    const double z=singular?0:std::atan2(m[1][0],m[1][1]);
    auto angle=[](double radians) {
        double value=radians*180/pi;
        // Remove matrix roundoff before deciding how many four-degree frames to play.
        if(std::abs(value-std::round(value))<1e-10) value=std::round(value);
        return degrees(value);
    };
    return {angle(x),angle(y),angle(z)};
}
void clearOverworldLayerSprites(lua_State* L) {
    auto& s=state(L);
    const auto nodes=s.nodes;
    for(const auto& node:nodes)
        if(node->active && !node->mapSprite && node->parent.expired()) removeNode(L,s,node);
}
void bindOverworldEventSprite(lua_State* L,int spriteIndex,bool drawOnMap,const std::array<double,4>& tint,const EventPose& pose) {
    auto& n=*handle(L,spriteIndex).node;
    n.eventSprite=true;
    n.mapSprite=drawOnMap;
    n.color=tint;
    n.scenePose=pose;
    setWorldRotation(n,euler(0,0,pose.angle));
}
void createOverworldCanvas(lua_State* L) {
    static const TextureData dimensions{640,480,{}};
    spawn(L,state(L),Kind::Sprite,"empty",{"Default"},{320,240});
    auto& canvas=*handle(L,-1).node;
    canvas.mapSprite=true;
    canvas.texture=&dimensions;
}
void createScreenEffectSprite(lua_State* L,int canvasIndex) {
    static const TextureData dimensions{1000,800,{}};
    auto parent=handle(L,canvasIndex).node;
    spawn(L,state(L),Kind::Sprite,"empty",{"Default"},absolute(*parent));
    auto& effect=*handle(L,-1).node;
    effect.image.clear(); // A plain UI rectangle uses the renderer's white texture.
    effect.texture=&dimensions;
    setParent(effect,parent);
}
void setMapSpriteImage(lua_State* L,int idx,const std::filesystem::path& path,Texture2D& texture,
                       const std::string& name,double width,double height,double px,double py) {
    auto& n=*handle(L,idx).node;
    n.imported=std::make_unique<ImportedSprite>();
    auto& image=*n.imported;
    image.path=path;image.name=name;image.texture=&texture;
    // Width and height exposed to Lua belong to the texture, independent of scene scale.
    Image source{};
    if(std::filesystem::is_regular_file(path)) source=loadSpriteImage(path);
    const auto& pose=n.scenePose;
    double verticalLength=std::hypot(pose.scaleY,pose.shear);
    image.drawnSize={pose.scaleX!=0?width/std::abs(pose.scaleX):source.width,
                     verticalLength!=0?height/verticalLength:source.height};
    image.dimensions.width=source.data?source.width:static_cast<int>(std::round(image.drawnSize.x));
    image.dimensions.height=source.data?source.height:static_cast<int>(std::round(image.drawnSize.y));
    if(source.data) UnloadImage(source);
    n.image=name;n.texture=&image.dimensions;n.pivot={px,py};
}
MapSpriteState mapSpriteState(lua_State* L,int idx) {
    const auto& n=*handle(L,idx).node;
    bool original=n.imported && n.texture==&n.imported->dimensions;
    return {original?"":n.image,n.anchor.x,n.anchor.y,n.pivot.x,n.pivot.y};
}
bool getMapSpriteTransform(lua_State* L,int idx,MapSpriteTransform& result) {
    const auto& n=*handle(L,idx).node;
    if(!n.active) return false;
    auto t=transform(n);
    result={t.x,t.y,absoluteDepth(n),std::abs(n.scale.x),std::abs(n.scale.y),
            {t.a,t.b,t.c,t.d},n.texture?n.texture->height:0};
    return true;
}
void restoreMapSprite(lua_State* L,int idx,const MapSpriteState& saved) {
    auto& n=*handle(L,idx).node;
    if(!saved.replacement.empty() && lookup(state(L),saved.replacement)) changeImage(state(L),n,saved.replacement);
    n.anchor={saved.anchorX,saved.anchorY};
    n.pivot={saved.pivotX,saved.pivotY};
}
void visitMapSprite(lua_State* L,int spriteIndex,void (*image)(const BattleSpriteView&),MaskPainter mask,ParticlePainter particles) {
    auto& node=handle(L,spriteIndex).node;
    if(node->parent.expired()) walkScene(state(L),node,image,mask,particles);
}


void attachFightMeter(lua_State* L,int targetIndex,int reticleIndex,double startX) {
    auto& s=state(L);
    auto target=handle(L,targetIndex).node;
    setAbsolute(*target,center(s.current));
    auto& reticle=*handle(L,reticleIndex).node;
    setParent(reticle,target);
    reticle.pos={startX,0};
    s.fightMeter=target;
}

void bindMonsterSprite(lua_State* L,int index,bool bound,bool underArena) {
    auto& h=handle(L,index);
    auto& n=*h.node;
    if(!n.active) return;
    n.monsterSprite=true;
    setParent(n,nullptr);
    const auto plane=bound?EnemyPlane::Bound:(underArena?EnemyPlane::UnderArena:EnemyPlane::OverArena);
    n.layer={"specialEnemyLayer",false,plane};
}
int attachSpeechBubble(lua_State* L,int index,Vector2 offset,std::function<void(const BattleSpriteView&)> paint) {
    auto parent=handle(L,index).node;
    if(!parent->active) return LUA_NOREF;
    spawn(L,state(L),Kind::Sprite,"empty",parent->layer,{});
    auto& bubble=*handle(L,-1).node;
    setParent(bubble,parent);
    bubble.pos={offset.x,offset.y};
    bubble.paintContent=std::move(paint);
    return luaL_ref(L,LUA_REGISTRYINDEX);
}
void showMonsterDefeat(lua_State* L,int index,bool killed) {
    auto& n=*handle(L,index).node;
    if(!n.active)return;
    if(killed)emitDust(state(L),n);
    else emitSpareSmoke(state(L),n);
}

double pushBattleSlash(lua_State* L,double x,double y) {
    auto& s=state(L); auto frames=s.slashFrames;
    if(frames.empty()) {
        for(int i=0;i<6;++i) frames.push_back("UI/Battle/spr_slice_o_"+std::to_string(i));
        if(!lookup(s,frames[0])) frames={"empty"};
    }
    for(const auto& frame:frames) if(!lookup(s,frame))
        throw std::runtime_error("missing attack animation frame: "+frame);
    spawn(L,s,Kind::Sprite,frames[0].c_str(),{"Top"},{x,y});
    auto& n=*handle(L,-1).node;
    n.frames=std::move(frames);n.frameTime=s.slashPeriod;n.loop="ONESHOTEMPTY";animate(L,s,n,0);
    return n.frames.size()*s.slashPeriod;
}
