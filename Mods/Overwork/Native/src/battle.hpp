#pragma once
#include <filesystem>
#include <algorithm>
#include <array>
#include <functional>
#include <memory>
#include <string>
#include <string_view>
#include <raylib.h>
struct lua_State;
struct ShaderHandle;

inline unsigned char spriteColorByte(double value) {
    return static_cast<unsigned char>(std::clamp(static_cast<float>(value),0.f,1.f)*255.f);
}

enum class SpriteMask { Off, Box, Sprite, Stencil, InvertedSprite, InvertedStencil, OpenArena };
enum class EnemyPlane { None, UnderArena, Bound, OverArena };
struct SceneLayer {
    std::string name;
    bool projectile=false;
    EnemyPlane enemies=EnemyPlane::None;
    bool hud=false;
    bool operator==(const SceneLayer& other) const {
        return projectile==other.projectile && enemies==other.enemies && hud==other.hud && name==other.name;
    }
};
struct BattleSpriteView {
    const char* image;
    double x, y, width, height, xscale, yscale, rotation, xpivot, ypivot;
    double r, g, b, alpha;
    bool isPlayer, isProjectile;
    ShaderHandle* shader=nullptr;
    std::array<double,4> basis{1,0,0,1};
    const std::filesystem::path* atlas=nullptr;
    Texture2D* atlasTexture=nullptr;
    Rectangle region{};
    int pixelOutlineWidth=0;
};

struct LetterSprites;
struct TextContainer;
Vector2 textContainerPosition(lua_State*,const TextContainer&,bool absolute);
void moveTextContainer(lua_State*,TextContainer&,Vector2 position,bool absolute);
void anchorTextContainer(TextContainer&,Vector2 anchor);
void resetTextContainerScale(TextContainer&);
std::array<float,4> textContainerAxes(const TextContainer&);
void parentTextContainer(lua_State*,int parentIndex,std::shared_ptr<TextContainer>&,Vector2 position,
                         Vector2 anchor,const std::shared_ptr<LetterSprites>&,std::function<void(lua_State*)> onRemove={});
bool textLayerExists(lua_State*,const char* name);
void showTextContainer(lua_State*,TextContainer&,const std::string& layer,
                       std::function<void(const BattleSpriteView&)> paint);
void hideTextContainer(lua_State*,TextContainer&);
bool hasTextPainter(const TextContainer&);
void reorderTextContainer(lua_State*,TextContainer&,const TextContainer& other,bool above);
using LetterTint = std::array<double,4>;
struct LetterLayout {
    const std::filesystem::path& atlas;
    Texture2D& texture;
    Rectangle source;
    Vector2 bottomLeft;
    float scale;
    LetterTint color;
};
using LetterOrigin=std::function<std::shared_ptr<TextContainer>(lua_State*,Vector2&,Vector2&)>;
std::shared_ptr<LetterSprites> makeLetterSprites(LetterOrigin,bool hudText);
void setLetterLayout(lua_State*,LetterSprites&,size_t,const LetterLayout&);
void recolorLetters(LetterSprites&,const LetterTint& oldTint,const LetterTint& newTint);
void trimLetterSprites(lua_State*,LetterSprites&,size_t count);
void pushLetterList(lua_State*,const LetterSprites&);
void setLetterAppearance(LetterSprites&,size_t,bool visible,Vector2 effectOffset);
void visitLetterSprites(lua_State*,const LetterSprites&,void (*draw)(const BattleSpriteView&));
void drawLetterSprites(lua_State*,const LetterSprites&);

void registerBattle(lua_State*,bool debugInvincible);
int createHudGroup(lua_State*);
int setHudLayer(lua_State*);
int copySpriteParent(lua_State*);
std::filesystem::path relativeSpriteFile(std::string_view name);
void pushBattlePlayer(lua_State*);
Color battleHeartColor(lua_State*);
BattleSpriteView deathSoulView(lua_State*,float x,float y);
void beginBattleWave(lua_State*, double width, double height);
void enterEncounterArena(lua_State*,double width,double height,bool defending);
void attachFightMeter(lua_State*,int targetIndex,int reticleIndex,double startX);
double arenaResizeProgress(lua_State*);
Vector2 battleTextAnchor(lua_State*);
void removeWaveProjectiles(lua_State*);
void resetEncounterArena(lua_State*,bool immediate=false);
void bindProjectileFactories(lua_State*,int environment);
void freezeBattleControls(lua_State*,bool frozen);
void stepBattle(lua_State*, double dt);
using ArenaPainter=void (*)(double,double,double,double,const std::array<double,4>&,bool border);
using MaskPainter=void (*)(const BattleSpriteView&,SpriteMask,bool entering);
struct BattleParticle {float x,y,size;Color color;};
using ParticlePainter=void (*)(const char* texture,const BattleParticle*,size_t);
void visitBattleScene(lua_State*, ArenaPainter arena,
                      void (*image)(const BattleSpriteView&), MaskPainter mask=nullptr,
                      const std::function<void(const SceneLayer&)>& afterLayer={},ParticlePainter particles=nullptr);
void showMonsterDefeat(lua_State*,int spriteIndex,bool killed);
void visitParentSpriteMasks(lua_State*,int spriteIndex,MaskPainter mask,bool entering);
void visitBattle(lua_State*, void (*arena)(double, double, double, double),
                 void (*player)(double, double), void (*bullet)(const char*, double, double));
void registerOverworldSprites(lua_State*,bool shop=false);
void clearOverworldLayerSprites(lua_State*);
void setOverworldSpriteAngles(lua_State*,int spriteIndex,double x,double y,double z);
std::array<double,3> overworldSpriteAngles(lua_State*,int spriteIndex);
struct EventPose {
    double scaleX=1,scaleY=1,angle=0,shear=0;
};
void bindOverworldEventSprite(lua_State*,int spriteIndex,bool drawOnMap,const std::array<double,4>& tint,const EventPose&);
void createOverworldCanvas(lua_State*);
void createScreenEffectSprite(lua_State*,int canvasIndex);
struct MapSpriteState {
    std::string replacement;
    double anchorX=.5,anchorY=.5,pivotX=.5,pivotY=.5;
};
void setMapSpriteImage(lua_State*,int,const std::filesystem::path&,Texture2D&,const std::string&,
                       double width,double height,double pivotX,double pivotY);
MapSpriteState mapSpriteState(lua_State*,int);
struct MapSpriteTransform {
    double x,y,z,xscale,yscale;
    std::array<double,4> basis;
    int textureHeight;
};
bool getMapSpriteTransform(lua_State*,int,MapSpriteTransform&);
void restoreMapSprite(lua_State*,int,const MapSpriteState&);
void visitMapSprite(lua_State*,int spriteIndex,void (*image)(const BattleSpriteView&),MaskPainter,ParticlePainter);
void changeSpriteMod(lua_State*,const std::filesystem::path&);
void showBattleHeart(lua_State*,bool visible);

bool hasBattleSprite(lua_State*,const char*);
void bindMonsterSprite(lua_State*,int spriteIndex,bool bound,bool underArena);
int attachSpeechBubble(lua_State*,int monsterIndex,Vector2 offset,std::function<void(const BattleSpriteView&)> paint);
double pushBattleSlash(lua_State*,double x,double y);
bool addBattleRewards(lua_State*,int experience,int gold);
