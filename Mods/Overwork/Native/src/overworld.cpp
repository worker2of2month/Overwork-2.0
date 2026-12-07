#include "items.hpp"
#include "png_image.hpp"
#include "settings.hpp"
#include "presence.hpp"
#include "death.hpp"
#include "battle_stats.hpp"
#include "asgore_checkpoint.hpp"
#include "battle_message.hpp"
#include "battle.hpp"
#include "script.hpp"
#include "text_render.hpp"
#include "ow_collision.hpp"
#include "platform.hpp"
#include <lua.hpp>
#include "travel.hpp"
#include "profile.hpp"
#include <raylib.h>
#include <rlgl.h>

#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <limits>
#include <sstream>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstring>
#include <deque>
#include <map>
#include <new>
#include <optional>
#include <stdexcept>
#include <string>
#include <type_traits>
#include <vector>

void changeModRoot(lua_State*, const std::filesystem::path&);
void pushOverworldTextConstructor(lua_State*,int portraitsIndex,bool decorated=false,bool choiceQuestion=false);
namespace {
using utpr::Item;
using utpr::item;

using utpr::thresholds;

struct PlayerData {
    int level = 1, exp = 0, gold = 0, maxShift = 0, defense = 10;
    double hp = 20;
    std::string name = "Rhenao";
    const Item *weapon = item("Stick"), *armor = item("Bandage");
    std::vector<const Item *> bag;
    bool canMove = true, allowMoveDuringPage = false;
    int baseHP() const { return utpr::baseHealth(level); }
    int maxHP() const { return baseHP() + maxShift; }
    void equipFromBag(std::vector<const Item*>::iterator slot) {
        const Item* next=*slot;
        auto& current=next->weapon ? weapon : armor;
        bag.erase(slot);
        bag.push_back(current);
        current=next;
    }
    void changeLevel(int lv) {
        level = lv;
        maxShift = std::clamp(maxShift, 1 - baseHP(), 999 - baseHP());
    }
};

struct MapInfo {
    const char *saveName;
    std::string music, mod;
    bool kept, noRandom, visited = false;
    const char* russianSaveName = nullptr;
    bool epilogue = false;
};

struct ActorClip {
    double seconds=0;
    std::vector<std::string> frames;
};
struct Actor {
    double x = 0, y = 0, destX = 0, destY = 0, speed = 3;
    double initialZ=0;
    EventPose scenePose;
    std::array<double,4> tint{1,1,1,1};
    utpr::ow::Vector moveStart;
    int dir = 2, page = 1, sprite = LUA_NOREF;
    std::array<double,3> angles{}, destinationAngles{}, rotationDelta{};
    double rotationSpan=0, rotationRemaining=0;
    bool rotating=false;
    unsigned rotationVersion=0, movementVersion=0;
    bool removed = false, moving = false, manual = false, ignoreCollision = false, wallPass = false;
    bool hasAnimator=false;
    std::string header;
    utpr::ow::Box box{};
    bool hasBox=false;
    std::map<std::string,ActorClip> clips;
    std::string playing, initial;
    double lastX=0,lastY=0;
    int movingFrames=0;
};

struct SceneActor : Actor {
    std::string script;
    std::map<int,int> triggers;
    int environment = LUA_NOREF;
    int autoPage = -1;
    std::optional<int> parallelPage;
    bool hasBoxRecord=false, touchTrigger=false, playerInside=false;
};
struct SavedEvent {
    int page=1;
    bool hasProperties=false,ignoreCollision=false;
    std::string header;
    std::optional<MapSpriteState> sprite;
};

struct Segment { double x1, y1, x2, y2; };
struct Portal : Segment { std::string map; double x, y; int dir; bool noFadeIn=false, noFadeOut=false; };
struct MapImage {
    std::string name, file, spriteName;
    double x, y, width, height, px, py;
    int order;
    double depth=std::numeric_limits<double>::infinity();
    double parallaxWidth=0,parallaxHeight=0;
    std::array<double,4> tint{1,1,1,1};
    Color drawColor() const {
        return {spriteColorByte(tint[0]),spriteColorByte(tint[1]),spriteColorByte(tint[2]),spriteColorByte(tint[3])};
    }
};
struct Transition { std::string map; double x = 0, y = 0; int dir = 2; bool noFadeIn=false,noFadeOut=false; };
enum class Wait { none, frames, motion, rotation, confirm, dialog, tone, flash, camera, modal, fadeBGM, stop };
enum class ParallelExit { none, removed, sceneChange };
enum class Modal { none, choice, box, save, saved, death };
enum class PlayerMenu { closed, main, items, itemAction, stats, itemMessage, message };

using MapCatalogue=std::map<std::string,MapInfo>;
// The player prefab is 30 by 20 world pixels, with its origin at the feet.
constexpr utpr::ow::Box playerCollider{{0,10},{15,0},{0,10}};
const MapCatalogue& baseMapCatalogue() {
    static const MapCatalogue maps={
        {"test2", {"Hotland - Crossroads", "mus_anothermedium", "Examples", false, false, true, "Хотленд - Перекрёсток"}},
        {"test", {"Snowdin - Big boy map", "mus_snowy", "Examples 2", false, false, false, "Сноудин - Большая карта"}},
        {"test4", {"The Core - Bridge", "mus_core", "@OverWorld Test", true, false, false, "Ядро - Мост"}},
        {"test5", {"Snowdin - Cooler bridge", "mus_snowy", "Examples 2", false, false, false, "Сноудин - Мост покруче"}},
        {"test-1", {"How did you find this one?", "bastards", "Mionn 2.1", false, false, false, "Как ты сюда попал?"}},
        {"BasicOWScene", {nullptr, "mus_core", "Encounter Skeleton", true, false}},
        {"newhome1", {nullptr, "mus_undertale", "@0.5.0_SEE_CRATE", true, true}},
        {"newhome2", {nullptr, "mus_undertale", "@0.5.0_SEE_CRATE", true, true}},
        {"newhome3", {nullptr, "mus_undertale", "@0.5.0_SEE_CRATE", true, true}},
        {"last_corridor", {"Last Corridor", "SmallShock", "Overwork", true, true, false, "Последний коридор"}},
        {"castle_antechamber", {"New Home - Antechamber", "SmallShock", "Overwork", true, true, false, "Новый Дом - Предзал"}},
        {"throne_ruins", {"Ruined Throne Room", "mus_toomuch", "Overwork", true, true, false, "Разрушенный тронный зал", true}},
        {"broken_gallery", {"Broken Gallery", "mus_toomuch", "Overwork", true, true, false, "Разрушенная галерея", true}},
        {"barrier_overlook", {"Barrier Overlook", "mus_toomuch", "Overwork", true, true, false, "Зал у барьера", true}},
        {"castle_buttress_walk", {"Buttress Walk", "mus_toomuch", "Overwork", true, true, false, "Галерея контрфорсов", true}},
        {"castle_upper_landing", {"Upper Landing", "mus_toomuch", "Overwork", true, true, false, "Верхняя площадка", true}},
        {"castle_bell_balcony", {"Bell Balcony", "mus_toomuch", "Overwork", true, true, false, "Колокольный балкон", true}},
        {"castle_spillway", {"Aqueduct", "mus_toomuch", "Overwork", true, true, false, "Акведук", true}},
        {"castle_sluice_hall", {"Sluice Hall", "mus_toomuch", "Overwork", true, true, false, "Шлюзовый зал", true}},
        {"castle_drain_stair", {"Drain Stair", "mus_toomuch", "Overwork", true, true, false, "Водоотводная лестница", true}},
        {"castle_lower_cistern", {"Empty Cistern", "mus_toomuch", "Overwork", true, true, false, "Опустевшая цистерна", true}},
        {"castle_cold_boilerhouse", {"Cold Boilerhouse", "mus_toomuch", "Overwork", true, true, false, "Остывшая котельная", true}},
        {"castle_lift_shaft", {"Lift Shaft", "mus_toomuch", "Overwork", true, true, false, "Шахта подъёмника", true}},
        {"castle_quartermaster_store", {"Supply Store", "mus_toomuch", "Overwork", true, true, false, "Склад припасов", true}},
        {"castle_refuge_yard", {"Shelter Yard", "mus_toomuch", "Overwork", true, true, false, "Двор-убежище", true}},
        {"castle_lower_spillway", {"Foundation Spillway", "mus_toomuch", "Overwork", true, true, false, "Водосброс у фундамента", true}},
        {"castle_soul_vestibule", {"Soul Vestibule", "mus_toomuch", "Overwork", true, true, false, "Преддверие душ", true}},
        {"castle_counterweight_stair", {"Counterweight Stair", "mus_toomuch", "Overwork", true, true, false, "Лестница противовесов", true}},
        {"castle_infirmary", {"Infirmary", "mus_toomuch", "Overwork", true, true, false, "Лазарет", true}},
        {"castle_seal_approach", {"Seal Approach", "mus_toomuch", "Overwork", true, true, false, "Подступы к печати", true}},
        {"castle_barrier_chamber", {"The Barrier", "mus_toomuch", "Overwork", true, true, false, "Барьер", true}},
        {"Secret", {nullptr, "mus_st_him", "RTLGeno", false, false}},
        {"Void", {"The final map...?", "none", "@0.5.0_SEE_CRATE", false, true, false, "Последняя карта...?"}}
    };
    return maps;
}
struct World {
    enum class Slot { ordinary, epilogue, practice } slotKind=Slot::ordinary;
    bool saveRoomEntry=false;
    PlayerData player;
    std::string profileName;
    SavePreview slot;
    double playSeconds=0;
    std::string map = "test2", scriptMap, event;
    MapCatalogue maps=baseMapCatalogue();
    Actor avatar, npc;
    utpr::ow::Box playerContact=playerCollider;
    std::optional<utpr::ow::Box> restoredPlayerBox;
    utpr::ow::Vector lastMove{0,1};
    lua_State *thread = nullptr;
    int threadRef = LUA_NOREF, activePage = -1;
    Wait wait = Wait::none;
    lua_Integer frames = 0;
    std::string waitActorName;
    unsigned waitVersion = 0;
    bool parallel = false;
    ParallelExit parallelExit = ParallelExit::none;
    lua_State* parallelThread = nullptr;
    bool imported = false;
    std::filesystem::path assets, defaults;
    std::map<std::string, SceneActor> actors;
    std::vector<std::string> actorOrder;
    struct ParallelEvent { size_t slot; std::string name; };
    std::vector<ParallelEvent> parallelEvents;
    std::vector<size_t> freeParallelSlots;
    std::deque<std::string> initializationPages;
    std::map<std::string, Actor> images;
    Actor imageCanvas;
    std::map<std::string, std::map<std::string, SavedEvent>> savedEvents;
    std::vector<MapImage> art;
    std::vector<Segment> walls;
    std::vector<Portal> portals;
    std::map<std::string, Texture2D> textures;
    Transition transfer;
    std::optional<double> battleEntryTime;
    std::string pausedMapMusic;
    double mapBlack=0;
    bool revealMapInstantly=false;
    using Channels=std::array<int,4>;
    struct ToneTransition {
        std::string event;
        unsigned id;
        Channels from,to;
        double distance,progress;
    };
    struct Flash {
        Actor image;
        std::string event;
        unsigned id;
        int frames,elapsed,alpha;
        bool stopped=false;
    };
    std::vector<ToneTransition> tones;
    std::vector<Flash> flashes;
    unsigned nextEffect=0;
    double camX = 0, camY = 0, targetCamX = 0, targetCamY = 0, cameraSpeed = 5;
    bool straightCamera = false, cameraMoving = false;
    double sceneWidth = 640, sceneHeight = 480, walkTime = 0;
    struct CameraBounds { double left, bottom, right, top; };
    std::optional<CameraBounds> cameraBounds;
    double playerCameraOffsetY = 0;
    Modal modal = Modal::none;
    PlayerMenu menu = PlayerMenu::closed;
    int menuRow = 0, itemRow = 0, actionRow = 0;
    bool menuUpperMessage = false, randomBattle = false;
    int stepsUntilEncounter = GetRandomValue(300, 999);
    std::array<int,2> choiceRows{};
    bool choiceReady = false;
    int cursor = 0, column = 0;
    std::vector<const Item *> box;
    double fadeFrames = 0, fadeRemaining = 0, fadeVolume = 0;
    std::string fadeChannel;
    int dialogue = LUA_NOREF;
    bool dialogTop = false;
    ~World() {
        if (IsWindowReady()) for (auto &pair : textures) if (pair.second.id) UnloadTexture(pair.second);
    }
    bool npcPresent() const { return map == scriptMap && !event.empty() && !npc.removed && npc.page != -1; }
    void startParallel(const std::string& name, SceneActor& actor) {
        actor.parallelPage=actor.page;
        if(freeParallelSlots.empty()) {
            parallelEvents.push_back({parallelEvents.size(),name});
            return;
        }
        // The original event dictionary enumerates by slot and reuses the last slot freed.
        size_t slot=freeParallelSlots.back();
        freeParallelSlots.pop_back();
        auto at=std::lower_bound(parallelEvents.begin(),parallelEvents.end(),slot,
            [](const ParallelEvent& event,size_t index){return event.slot<index;});
        parallelEvents.insert(at,{slot,name});
    }
    void stopParallel(const std::string& name, SceneActor& actor) {
        if(!actor.parallelPage) return;
        auto it=std::find_if(parallelEvents.begin(),parallelEvents.end(),
            [&](const ParallelEvent& event){return event.name==name;});
        freeParallelSlots.push_back(it->slot);
        parallelEvents.erase(it);
        actor.parallelPage.reset();
    }
    void bagSlotRemoved(int row) {
        if(menu!=PlayerMenu::items && menu!=PlayerMenu::itemAction) return;
        if(row<itemRow) --itemRow;
        else if(row==itemRow) menu=PlayerMenu::items;
    }
};

char registryKey;

World &world(lua_State *L) {
    lua_rawgetp(L, LUA_REGISTRYINDEX, &registryKey);
    auto *w = static_cast<World *>(lua_touserdata(L, -1));
    lua_pop(L, 1);
    return *w;
}

int gcWorld(lua_State *L) {
    static_cast<World *>(lua_touserdata(L, 1))->~World();
    return 0;
}

double number(lua_State *L, int i) {
    double value = luaL_checknumber(L, i);
    luaL_argcheck(L, std::isfinite(value), i, "expected a finite number");
    return value;
}

bool boolean(lua_State *L, int i) {
    luaL_checktype(L, i, LUA_TBOOLEAN);
    return lua_toboolean(L, i) != 0;
}

bool optionalBool(lua_State *L, int i, bool fallback) {
    return lua_isnoneornil(L, i) ? fallback : boolean(L, i);
}

int result(lua_State *L, double v) { lua_pushnumber(L, v); return 1; }
int result(lua_State *L, int v) { lua_pushinteger(L, v); return 1; }
int result(lua_State *L, bool v) { lua_pushboolean(L, v); return 1; }
int result(lua_State *L, const std::string &v) { lua_pushlstring(L, v.data(), v.size()); return 1; }
int result(lua_State *L, const char *v) { lua_pushstring(L, v); return 1; }

template<auto Field>
int playerField(lua_State *L) { return result(L, world(L).player.*Field); }

int setLevel(lua_State *L) {
    auto &p = world(L).player;
    p.changeLevel(static_cast<int>(std::clamp<lua_Integer>(luaL_checkinteger(L, 1), 1, 99)));
    p.defense = utpr::baseDefense(p.level);
    p.hp = std::min<double>(p.hp,p.maxHP());
    p.exp = p.level == 1 ? 0 : thresholds[std::min(p.level, 20) - 2];
    return 0;
}
int setExp(lua_State *L) {
    auto &p = world(L).player;
    p.exp = static_cast<int>(std::clamp<lua_Integer>(luaL_checkinteger(L, 1), -2147483647 - 1, 99999));
    if (p.level <= 20)
        p.changeLevel(utpr::levelFromExperience(p.exp));
    return 0;
}
int setGold(lua_State *L) {
    world(L).player.gold = static_cast<int>(std::clamp<lua_Integer>(luaL_checkinteger(L, 1), -2147483647 - 1, 99999));
    return 0;
}
int setName(lua_State *L) {
    size_t len;
    const char *s = luaL_checklstring(L, 1, &len);
    // The original name field is nine UTF-16 code units wide.
    size_t pos = 0, units = 0;
    while (pos < len) {
        const unsigned char lead = static_cast<unsigned char>(s[pos]);
        const size_t width = lead < 0x80 ? 1 : lead < 0xe0 ? 2 : lead < 0xf0 ? 3 : 4;
        units += width == 4 ? 2 : 1;
        if (units > 9 || len - pos < width) break;
        pos += width;
    }
    world(L).player.name.assign(s, pos);
    return 0;
}
int getMax(lua_State *L) { return result(L, world(L).player.maxHP()); }
int gameOver(lua_State *L);
void setPlayerMaxHP(PlayerData& p,int maximum) {
    if(maximum==p.maxHP()) return;
    p.maxShift=maximum-p.baseHP();
    if(p.hp>maximum) p.hp=maximum;
    else playEngineSound("CollisionSoundChannel","healsound");
}
int setMax(lua_State *L) {
    const auto value = luaL_checkinteger(L, 1);
    if (value <= 0) {lua_settop(L,0);return gameOver(L);}
    setPlayerMaxHP(world(L).player,static_cast<int>(std::min<lua_Integer>(value,999)));
    return 0;
}
int resetMax(lua_State *L) {
    auto &p = world(L).player;
    setPlayerMaxHP(p,p.baseHP());
    return 0;
}
void setLivingHP(PlayerData& p, double value, bool allowOverheal) {
    // Setting the current HP again is neither a hit nor a heal.
    if(value!=p.hp) playEngineSound("CollisionSoundChannel",value>p.hp?"healsound":"hurtsound");
    const double limit = allowOverheal ? 999.0 : std::max<double>(p.maxHP(), p.hp);
    p.hp = std::nearbyint(std::min(value, limit) * 100000) / 100000;
}
template<bool Force>
int setHP(lua_State *L) {
    const double value = number(L, 1);
    if (value <= 0) {lua_settop(L,0);return gameOver(L);}
    setLivingHP(world(L).player,value,Force);
    return 0;
}
template<bool Heal>
int healthChange(lua_State *L) {
    const double amount = static_cast<double>(luaL_checkinteger(L, 1));
    auto &p = world(L).player;
    playEngineSound("HurtSound",(Heal ? amount : -amount)>0?"healsound":"hurtsound");
    const double next=p.hp+(Heal ? amount : -amount);
    p.hp=next<=0 ? 1. : std::min(next,static_cast<double>(p.maxHP()));
    return 0;
}
int getWeapon(lua_State *L) { return result(L, world(L).player.weapon->name); }
int getArmor(lua_State *L) { return result(L, world(L).player.armor->name); }
int getWeaponATK(lua_State *L) { return result(L, world(L).player.weapon->weapon); }
int getArmorDEF(lua_State *L) { return result(L, world(L).player.armor->armor); }
int getATK(lua_State *L) { return result(L, utpr::baseAttack(world(L).player.level)); }
int canMove(lua_State *L) {
    auto &w = world(L);
    w.player.canMove = boolean(L, 1);
    w.player.allowMoveDuringPage = w.player.canMove && w.thread == L;
    return 0;
}

template<bool Weapon>
int equip(lua_State *L) {
    const char *name = luaL_checkstring(L, 1);
    auto &w = world(L);
    auto &p = w.player;
    auto *spec = item(name);
    if (!spec || !(Weapon ? spec->weapon : spec->armor))
        return luaL_error(L, "'%s' cannot be equipped in this slot", name);
    auto it = std::find(p.bag.begin(), p.bag.end(), spec);
    if (it == p.bag.end()) return luaL_error(L, "'%s' is missing from the inventory", name);
    const int row=static_cast<int>(it-p.bag.begin());
    p.equipFromBag(it);
    w.bagSlotRemoved(row);
    return 0;
}
template<bool ToBox>
int addItem(lua_State *L) {
    const char *name = luaL_checkstring(L, 1);
    auto &w = world(L);
    auto &bag = ToBox ? w.box : w.player.bag;
    if (bag.size() >= (ToBox ? 10 : 8)) return result(L, false);
    auto *spec = item(name);
    if (!spec) return luaL_error(L, "unknown inventory item '%s'", name);
    bag.push_back(spec);
    return result(L, true);
}
int removeItemFromBox(lua_State *L) {
    auto *spec = item(luaL_checkstring(L, 1));
    auto &box = world(L).box;
    auto it = std::find(box.begin(), box.end(), spec);
    if (it != box.end()) box.erase(it);
    return 0;
}
int removeItem(lua_State *L) {
    auto id = luaL_checkinteger(L, 1);
    auto &w = world(L);
    auto &bag = w.player.bag;
    if (id >= 1 && id <= static_cast<lua_Integer>(bag.size())) {
        bag.erase(bag.begin() + (id - 1));
        w.bagSlotRemoved(static_cast<int>(id-1));
    }
    return 0;
}
int itemId(lua_State *L) {
    auto *spec = item(luaL_checkstring(L, 1));
    auto &bag = world(L).player.bag;
    auto it = std::find(bag.begin(), bag.end(), spec);
    return it == bag.end() ? -1 : 1 + static_cast<int>(it - bag.begin());
}
int getItemID(lua_State *L) { return result(L, itemId(L)); }
int hasItem(lua_State *L) { return result(L, itemId(L) != -1); }
int itemExists(lua_State *L) { return result(L, item(luaL_checkstring(L, 1)) != nullptr); }
int itemCount(lua_State *L) { return result(L, static_cast<int>(world(L).player.bag.size())); }

MapInfo &mapInfo(lua_State *L, const char *name) {
    auto &maps = world(L).maps;
    auto it = maps.find(name);
    if (it == maps.end()) luaL_error(L, "unknown overworld map '%s'", name);
    return it->second;
}
template<auto Field, bool Named, bool Set>
int mapProperty(lua_State *L) {
    auto &map = Named ? mapInfo(L, luaL_checkstring(L, 1)) : world(L).maps.at(world(L).map);
    auto &value = map.*Field;
    if constexpr (Set) {
        if constexpr (std::is_same_v<decltype(value), bool &>) value = boolean(L, Named ? 2 : 1);
        else value = luaL_checkstring(L, Named ? 2 : 1);
        return 0;
    } else {
        if (!map.visited) return luaL_error(L, "the player has not visited this map yet");
        return result(L, value);
    }
}
int mapName(lua_State *L) { return result(L, world(L).map); }
int mapSaveName(lua_State *L) {
    auto &maps = world(L).maps;
    auto it = maps.find(luaL_checkstring(L, 1));
    return result(L, it == maps.end() ? nullptr : it->second.saveName);
}
int visited(lua_State *L) {
    auto &maps = world(L).maps;
    auto it = maps.find(luaL_checkstring(L, 1));
    return result(L, it != maps.end() && it->second.visited);
}

Actor *findActor(World &w, const char *name) {
    if (std::strcmp(name, "Player") == 0) return &w.avatar;
    auto it = w.actors.find(name);
    if (it != w.actors.end() && !it->second.removed) return &it->second;
    auto im = w.images.find(name);
    if (im != w.images.end() && !im->second.removed) return &im->second;
    if (!w.imported && w.event == name && w.npcPresent()) return &w.npc;
    return nullptr;
}
Actor &actor(lua_State *L) {
    const char *name = luaL_checkstring(L, 1);
    auto *a = findActor(world(L), name);
    if (!a) luaL_error(L, "unknown overworld event '%s'", name);
    return *a;
}
int direction(lua_State *L, int index) {
    auto dir = luaL_checkinteger(L, index);
    luaL_argcheck(L, dir == 2 || dir == 4 || dir == 6 || dir == 8, index, "expected direction 2, 4, 6 or 8");
    return static_cast<int>(dir);
}
void syncScreenCanvas(lua_State*,World&);
void setPosition(lua_State *L, Actor &a, double x, double y) {
    if (a.sprite != LUA_NOREF) {
        lua_rawgeti(L, LUA_REGISTRYINDEX, a.sprite);
        lua_getfield(L, -1, "MoveToAbs");
        lua_pushnumber(L, x);
        lua_pushnumber(L, y);
        lua_call(L, 2, 0);
        lua_pop(L, 1);
    }
    a.x = x;
    a.y = y;
    auto& w=world(L);
    if(&a==&w.avatar) syncScreenCanvas(L,w);
}
void spriteAngles(lua_State *L,Actor &a);
void pushActorSprite(lua_State *L,Actor& a) {
    if (a.sprite == LUA_NOREF) {
        lua_getglobal(L, "CreateSprite");
        lua_pushliteral(L, "empty");
        lua_call(L, 1, 1);
        bindOverworldEventSprite(L,-1,world(L).imported,a.tint,a.scenePose);
        if(a.initialZ!=0) {
            lua_pushnumber(L,a.initialZ);lua_setfield(L,-2,"absz");
        }
        a.sprite = luaL_ref(L, LUA_REGISTRYINDEX);
        setPosition(L, a, a.x, a.y);
        if(a.angles[0]!=0 || a.angles[1]!=0 || a.angles[2]!=a.scenePose.angle) spriteAngles(L,a);
    }
    lua_rawgeti(L, LUA_REGISTRYINDEX, a.sprite);
}
int eventSprite(lua_State *L) {
    pushActorSprite(L,actor(L));
    return 1;
}
bool activeImage(lua_State* L,const Actor& a) {
    if(a.sprite==LUA_NOREF) return false;
    lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
    lua_getfield(L, -1, "isactive");
    const bool active = lua_toboolean(L, -1) != 0;
    lua_pop(L,2);
    return active;
}
void discardSprite(lua_State *L, Actor &a) {
    if (a.sprite == LUA_NOREF) return;
    if (activeImage(L,a)) {
        lua_rawgeti(L, LUA_REGISTRYINDEX, a.sprite);
        lua_getfield(L, -1, "Remove");
        lua_call(L, 0, 0);
        lua_pop(L, 1);
    }
    luaL_unref(L, LUA_REGISTRYINDEX, a.sprite);
    a.sprite = LUA_NOREF;
}
int finishMainPage(lua_State *L) {
    auto &w = world(L);
    if (w.thread != L) return luaL_error(L, "Event.Stop requires an active event page");
    w.wait = Wait::stop;
    return lua_yield(L, 0);
}
int stopEvent(lua_State *L) {
    auto &w = world(L);
    auto it=w.actors.find(w.event);
    if(it!=w.actors.end() && it->second.parallelPage) {
        w.stopParallel(it->first,it->second);
        return 0;
    }
    return finishMainPage(L);
}
int teleportPlayer(lua_State *L) {
    auto &w = world(L);
    const char *name = luaL_checkstring(L, 1);
    auto &map = mapInfo(L, name);
    const double x = number(L, 2), y = number(L, 3);
    const int dir = luaL_optinteger(L, 4, 0) == 0 ? 0 : direction(L, 4);
    bool noFadeIn=optionalBool(L,5,false),noFadeOut=optionalBool(L,6,false);
    if (w.imported) {
        w.transfer = {name, x, y, dir, noFadeIn, noFadeOut};
        w.mapBlack=0;
        return w.thread == L ? finishMainPage(L) : 0;
    }
    discardSprite(L, w.npc);
    w.npc.removed = false;
    w.npc.moving = false;
    w.map = name;
    map.visited = true;
    w.avatar.dir = dir;
    w.avatar.moving = false;
    setPosition(L, w.avatar, x, y);
    return w.thread == L ? finishMainPage(L) : 0;
}

int eventExists(lua_State *L) {
    auto& w=world(L);
    const char* name=luaL_checkstring(L,1);
    return result(L,findActor(w,name)!=nullptr || (std::strcmp(name,"flash")==0 && !w.flashes.empty()));
}
int eventName(lua_State *L) { return result(L, world(L).event); }
double syncActorPosition(lua_State* L,Actor& a) {
    double z=a.initialZ;
    if(a.sprite!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
        MapSpriteTransform t;
        if(getMapSpriteTransform(L,-1,t)) {
            a.x=t.x;a.y=t.y;z=t.z;
            auto& w=world(L);
            if(&a==&w.avatar) {
                w.playerCameraOffsetY=std::nearbyint(t.textureHeight*.5);
                const double halfX=playerCollider.horizontal.x, halfY=playerCollider.vertical.y;
                // Movement and talk use an axis-aligned BoxCast. Trigger contacts
                // and other actors see the player's actual rotated collider.
                a.box={{0,halfY*t.yscale},{halfX*t.xscale,0},{0,halfY*t.yscale}};
                utpr::ow::Vector horizontal{halfX*t.basis[0],halfX*t.basis[1]};
                utpr::ow::Vector vertical{halfY*t.basis[2],halfY*t.basis[3]};
                w.playerContact={vertical,horizontal,vertical};
                syncScreenCanvas(L,w);
            }
        }
        lua_pop(L,1);
    }
    return z;
}
void recordPlayerPosition(lua_State* L,World& w) {
    double z=syncActorPosition(L,w.avatar);
    setRealGlobal("PlayerPosX",w.avatar.x);
    setRealGlobal("PlayerPosY",w.avatar.y);
    setRealGlobal("PlayerPosZ",z);
}
void recordOriginMap(World& w) {
    auto label=w.maps.at(w.map).saveName;
    setRealGlobal("PlayerMap",label?std::string(label):w.map);
}
int eventPos(lua_State *L) {
    auto &a = actor(L);
    double z=syncActorPosition(L,a);
    lua_createtable(L,3,0);
    int i=0;
    for(double v:{a.x,a.y,z}) {
        lua_pushnumber(L,std::nearbyint(v*1000)/1000);lua_rawseti(L,-2,++i);
    }
    return 1;
}
int teleportEvent(lua_State *L) {
    auto &a = actor(L);
    double x = number(L, 2), y = number(L, 3);
    auto& w=world(L);
    if(&a==&w.avatar && (x!=a.x || y!=a.y)) w.restoredPlayerBox.reset();
    setPosition(L, a, x, y);
    return 0;
}
Actor& animatedActor(lua_State* L) {
    auto& a=actor(L);
    if(!a.hasAnimator) luaL_error(L,"event '%s' has no animator",lua_tostring(L,1));
    return a;
}
int getDir(lua_State *L) { return result(L, animatedActor(L).dir); }
int setDir(lua_State *L) { auto &a = animatedActor(L); a.dir = direction(L, 2); return 0; }
int getHeader(lua_State *L) { return result(L, animatedActor(L).header); }
int setHeader(lua_State *L) {
    auto& a=animatedActor(L);
    const char* header=luaL_checkstring(L,2);
    if(!a.clips.empty() && !a.clips.count(a.header)) a.dir=2;
    a.header=header;
    return 0;
}
int getSpeed(lua_State *L) { return result(L, actor(L).speed); }
int setSpeed(lua_State *L) {
    auto &a = actor(L);
    a.speed = number(L, 2);
    return 0;
}
int isMoving(lua_State *L) { auto &a = actor(L); return result(L, a.moving || a.manual); }
int ignoreCollision(lua_State *L) { actor(L).ignoreCollision = boolean(L, 2); return 0; }
Actor &npc(lua_State *L) {
    auto &a = actor(L);
    if (&a == &world(L).avatar) luaL_error(L, "the Player is not a scripted event");
    return a;
}
void rememberEvent(lua_State* L,World& w,const std::string& name,const SceneActor& a) {
    if(name.find("Image")!=name.npos || name.find("Tone")!=name.npos) return;
    auto& saved=w.savedEvents[w.map][name];
    saved.page=a.page;saved.hasProperties=true;saved.ignoreCollision=a.ignoreCollision;saved.header=a.header;
    if(a.sprite!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
        saved.sprite=mapSpriteState(L,-1);lua_pop(L,1);
        if(a.hasAnimator) saved.sprite->replacement.clear();
    }
}
void removeSceneActor(lua_State *L,World& w,const std::string& name,SceneActor& actor) {
    rememberEvent(L,w,name,actor);
    w.stopParallel(name,actor);
    discardSprite(L,actor);
    actor.removed=true;
    actor.moving=false;
    auto at=std::find(w.actorOrder.begin(),w.actorOrder.end(),name);
    if(at!=w.actorOrder.end()) w.actorOrder.erase(at);
}
int removeEvent(lua_State *L) {
    auto& w=world(L);
    const char* name=luaL_checkstring(L,1);
    auto* actor=findActor(w,name);
    if(actor==&w.avatar) return luaL_error(L,"the Player is not a scripted event");
    if(actor) {
        auto it=w.actors.find(name);
        if(it!=w.actors.end()) removeSceneActor(L,w,it->first,it->second);
        else {
            discardSprite(L,*actor);
            actor->removed=true;
            actor->moving=false;
        }
    } else {
        TraceLog(LOG_WARNING,"Event.Remove: event '%s' does not exist",name);
    }
    if(w.parallel && w.parallelThread==L && !w.thread && !w.actors.at(w.event).parallelPage) {
        w.parallelExit=ParallelExit::removed;
        return lua_yield(L,0);
    }
    return 0;
}
int eventPage(lua_State *L) { return result(L, npc(L).page); }
int setPage(lua_State *L) {
    auto &a = npc(L);
    auto p = luaL_checkinteger(L, 2);
    luaL_argcheck(L, p >= std::numeric_limits<int>::min() && p <= std::numeric_limits<int>::max(), 2, "invalid event page");
    auto& w=world(L);
    auto it=w.actors.find(lua_tostring(L,1));
    if(it!=w.actors.end()) it->second.autoPage=-1;
    a.page = static_cast<int>(p);
    if (p == -1 && it==w.actors.end()) {
        discardSprite(L, a);
        a.moving = false;
    }
    return 0;
}

void requireRunningPage(lua_State *L) {
    auto &w = world(L);
    if (w.thread != L || w.activePage <= 0)
        luaL_error(L, "this command requires a running event page after initialization");
}
void advanceMovement(lua_State*,World&,Actor&);
int moveTo(lua_State *L) {
    auto &w = world(L);
    auto &a = actor(L);
    const double x = number(L, 2), y = number(L, 3);
    const bool wallPass = optionalBool(L, 4, false), waitEnd = optionalBool(L, 5, true);
    if (waitEnd) requireRunningPage(L);
    ++a.movementVersion;
    syncActorPosition(L,a);
    a.moveStart = {a.x, a.y};
    a.destX = x;
    a.destY = y;
    a.wallPass = wallPass;
    a.moving = a.x != x || a.y != y;
    if (a.hasAnimator) {
        const double dx = x-a.x, dy = y-a.y;
        if(std::hypot(dx,dy)<.00001) a.dir=0;
        else a.dir = std::abs(dx) >= std::abs(dy) ? (dx < 0 ? 4 : 6) : (dy < 0 ? 2 : 8);
    }
    if (!waitEnd || !a.moving) return 0;
    advanceMovement(L,w,a);
    if(!a.moving) return 0;
    w.wait = Wait::motion;
    w.waitActorName = lua_tostring(L,1);
    w.waitVersion = a.movementVersion;
    return lua_yield(L, 0);
}
void spriteAngles(lua_State *L,Actor &a) {
    if(a.sprite==LUA_NOREF) return;
    lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
    setOverworldSpriteAngles(L,-1,a.angles[0],a.angles[1],a.angles[2]);
    lua_pop(L,1);
}
void advanceRotation(lua_State *L, Actor &a) {
    a.angles=a.destinationAngles;
    a.rotating=std::abs(a.rotationRemaining)>=4;
    if(a.rotating) {
        // The original starts on the far side of the target for a positive dominant axis.
        const double fraction=a.rotationRemaining/a.rotationSpan;
        for(size_t i=0;i<3;++i) a.angles[i]+=fraction*a.rotationDelta[i];
        a.rotationRemaining-=std::copysign(4.,a.rotationRemaining);
    }
    spriteAngles(L,a);
}
int eventRotate(lua_State *L) {
    auto &w=world(L);
    const char* name=luaL_checkstring(L,1);
    std::array<double,3> target{number(L,2),number(L,3),number(L,4)};
    bool animate=optionalBool(L,5,true), wait=optionalBool(L,6,true);
    if(wait) requireRunningPage(L);
    auto* found=findActor(w,name);
    if(!found) {
        if(!animate) return luaL_error(L,"unknown overworld event '%s'",name);
        TraceLog(LOG_WARNING,"Event.Rotate: event '%s' does not exist",name);
        return 0;
    }
    Actor& a=*found;
    pushActorSprite(L,a);
    if(!animate) setOverworldSpriteAngles(L,-1,target[0],target[1],target[2]);
    auto start=overworldSpriteAngles(L,-1);
    lua_pop(L,1);
    ++a.rotationVersion;
    a.destinationAngles=target;
    for(size_t i=0;i<3;++i) a.rotationDelta[i]=target[i]-start[i];
    const auto& delta=a.rotationDelta;
    double dominant=std::abs(delta[0])>std::abs(delta[1])?delta[0]:delta[1];
    if(std::abs(delta[2])>std::abs(dominant)) dominant=delta[2];
    a.rotationSpan=std::abs(dominant);
    a.rotationRemaining=dominant;
    advanceRotation(L,a);
    if(!a.rotating || !wait) return 0;
    w.wait=Wait::rotation;
    w.waitActorName=name; w.waitVersion=a.rotationVersion;
    return lua_yield(L,0);
}
int isRotating(lua_State *L) { return result(L,actor(L).rotating); }
int stopCoroutine(lua_State *L) {
    auto &w=world(L);
    const char *name=luaL_optstring(L,1,"thisevent");
    if(std::strcmp(name,"thisevent")==0) name=w.event.c_str();
    auto it=w.actors.find(name);
    if(it==w.actors.end() || it->second.removed || it->second.environment==LUA_NOREF) {
        if(!w.imported && w.event==name) return 0;
        return luaL_error(L,"unknown scripted event '%s'",name);
    }
    w.stopParallel(it->first,it->second);
    return 0;
}
int waitFrames(lua_State *L) {
    requireRunningPage(L);
    auto n = luaL_checkinteger(L, 1);
    if (n <= 0) return 0;
    auto &w = world(L);
    w.wait = Wait::frames;
    w.frames = n;
    return lua_yield(L, 0);
}
int input(lua_State *L, const char *key) {
    lua_getglobal(L, "Input");
    if (lua_isnoneornil(L, -1)) { lua_pop(L, 1); return 0; }
    lua_getfield(L, -1, key);
    int v = static_cast<int>(lua_tointeger(L, -1));
    lua_pop(L, 2);
    return v;
}
int waitInput(lua_State *L) {
    requireRunningPage(L);
    if(input(L,"Confirm")==1) return 0;
    world(L).wait = Wait::confirm;
    return lua_yield(L, 0);
}

const luaL_Reg playerFunctions[] = {
    {"GetLevel", playerField<&PlayerData::level>}, {"SetLevel", setLevel},
    {"GetEXP", playerField<&PlayerData::exp>}, {"SetEXP", setExp},
    {"GetHP", playerField<&PlayerData::hp>}, {"SetHP", setHP<false>}, {"ForceHP", setHP<true>},
    {"GetMaxHP", getMax}, {"SetMaxHP", setMax}, {"ResetMaxHP", resetMax},
    {"Hurt", healthChange<false>}, {"Heal", healthChange<true>},
    {"GetGold", playerField<&PlayerData::gold>}, {"SetGold", setGold},
    {"GetName", playerField<&PlayerData::name>}, {"SetName", setName},
    {"GetWeapon", getWeapon}, {"GetWeaponATK", getWeaponATK}, {"SetWeapon", equip<true>},
    {"GetArmor", getArmor}, {"GetArmorDEF", getArmorDEF}, {"SetArmor", equip<false>},
    {"GetATK", getATK}, {"GetDEF", playerField<&PlayerData::defense>}, {"CanMove", canMove}, {"Teleport", teleportPlayer}, {}
};
int spawnBox(lua_State *L);
const luaL_Reg inventoryFunctions[] = {
    {"SpawnBoxMenu", spawnBox},
    {"AddItem", addItem<false>}, {"AddItemToBox", addItem<true>}, {"RemoveItemFromBox", removeItemFromBox},
    {"RemoveItem", removeItem}, {"GetItemID", getItemID},
    {"GetItemCount", itemCount}, {"ItemExists", itemExists}, {"IsItemInTheInventory", hasItem},
    {"SetWeapon", equip<true>}, {"SetArmor", equip<false>}, {}
};
#define MAP_PROPERTY(name, member) \
    {"Get" name, mapProperty<&MapInfo::member, false, false>}, \
    {"Set" name, mapProperty<&MapInfo::member, false, true>}, \
    {"Get" name "Map", mapProperty<&MapInfo::member, true, false>}, \
    {"Set" name "Map", mapProperty<&MapInfo::member, true, true>}
const luaL_Reg mapFunctions[] = {
    {"GetName", mapName}, {"GetSaveName", mapSaveName}, {"HasPlayerBeenInMap", visited},
    MAP_PROPERTY("Music", music), MAP_PROPERTY("ModToLoad", mod),
    MAP_PROPERTY("MusicKept", kept), MAP_PROPERTY("NoRandomEncounter", noRandom), {}
};
#undef MAP_PROPERTY
int centerCamera(lua_State *L);
const luaL_Reg eventFunctions[] = {
    {"CenterOnCamera", centerCamera},
    {"GetName", eventName}, {"Exists", eventExists}, {"GetPosition", eventPos},
    {"GetSprite", eventSprite}, {"SetDirection", setDir}, {"GetDirection", getDir},
    {"SetSpeed", setSpeed}, {"GetSpeed", getSpeed}, {"GetAnimHeader", getHeader}, {"SetAnimHeader", setHeader},
    {"Teleport", teleportEvent}, {"SetPage", setPage}, {"GetPage", eventPage}, {"Remove", removeEvent},
    {"MoveToPoint", moveTo}, {"isMoving", isMoving}, {"IsMoving", isMoving},
    {"IgnoreCollision", ignoreCollision}, {"Stop", stopEvent}, {"StopCoroutine", stopCoroutine},
    {"Rotate",eventRotate}, {"isRotating",isRotating}, {"IsRotating",isRotating}, {}
};
int displayImage(lua_State *L);
int removeImage(lua_State *L);
int setTone(lua_State *L);
int flashScreen(lua_State *L);
int moveCamera(lua_State *L);
int resetCamera(lua_State *L);
int centerCamera(lua_State *L);
int setDialog(lua_State *L);
int endDialog(lua_State *L);
int setChoice(lua_State *L);
int saveGame(lua_State *L);
int saveAt(lua_State *L);
int gameOver(lua_State *L);
int playSound(lua_State *L);
int playMusic(lua_State *L);
int stopMusic(lua_State *L);
const luaL_Reg generalFunctions[] = {{"Wait", waitFrames}, {"WaitForInput", waitInput},
    {"SetDialog", setDialog}, {"EndDialog", endDialog}, {"SetChoice",setChoice},
    {"Save",saveGame}, {"SaveAt",saveAt}, {"GameOver",gameOver}, {"PlayBGM", playMusic},
    {"PlaySound", playSound}, {"StopBGM", stopMusic}, {}};
const luaL_Reg screenFunctions[] = {{"DispImg", displayImage}, {"SupprImg", removeImage},
    {"SetTone", setTone}, {"Flash", flashScreen}, {"MoveCamera", moveCamera},
    {"ResetCameraPosition", resetCamera}, {"CenterEventOnCamera", centerCamera}, {}};

void module(lua_State *L, const char *name, const luaL_Reg *methods) {
    lua_newtable(L);
    luaL_setfuncs(L, methods, 0);
    lua_setglobal(L, name);
}

void endPage(lua_State *L, World &w) {
    luaL_unref(L, LUA_REGISTRYINDEX, w.threadRef);
    w.threadRef = LUA_NOREF;
    w.thread = nullptr;
    w.wait = Wait::none;
    w.activePage = -1;
    w.player.allowMoveDuringPage = false;
}

void resumePage(lua_State *L, World &w) {
    w.wait = Wait::none;
    const int status = lua_resume(w.thread, L, 0);
    if (status == LUA_YIELD && w.wait != Wait::stop) return;
    if (status != LUA_OK && status != LUA_YIELD) {
        const char *reason = lua_tostring(w.thread, -1);
        luaL_traceback(L, w.thread, reason ? reason : "event failed", 1);
        std::string trace = lua_tostring(L, -1);
        lua_pop(L, 1);
        endPage(L, w);
        throw std::runtime_error(trace);
    }
    endPage(L, w);
}

bool pushEventPage(lua_State *L, const World &w, const std::string& name, int page) {
    std::string fn = "EventPage" + std::to_string(page);
    if (w.imported) {
        auto it = w.actors.find(name);
        if (it == w.actors.end() || it->second.environment == LUA_NOREF) return false;
        lua_rawgeti(L, LUA_REGISTRYINDEX, it->second.environment);
        lua_getfield(L, -1, fn.c_str());
        lua_remove(L, -2);
    } else lua_getglobal(L, fn.c_str());
    if (lua_isfunction(L, -1)) return true;
    const bool absent=lua_isnil(L,-1);
    lua_pop(L,1);
    if (!w.imported && absent) return false;
    throw std::runtime_error(w.map + " / " + name + ": " + fn +
        (absent ? " is missing" : " must be a function"));
}

void startPage(lua_State *L, World &w, int page) {
    if(!pushEventPage(L,w,w.event,page)) return;
    w.thread = lua_newthread(L);
    w.threadRef = luaL_ref(L, LUA_REGISTRYINDEX);
    lua_xmove(L, w.thread, 1);
    w.activePage = page;
    resumePage(L, w);
}

enum class SaveTrigger { automatic, player };
void save(lua_State*,World&,SaveTrigger trigger=SaveTrigger::automatic,const Transition* spawn=nullptr);
bool epilogueRoom(const std::string& name) {
    const auto& maps=baseMapCatalogue();
    const auto it=maps.find(name);
    return it!=maps.end() && it->second.epilogue;
}
const char* worldSaveKey(const World& w) {
    if(w.slotKind==World::Slot::practice) return practiceEpilogueSaveKey;
    return w.slotKind==World::Slot::ordinary?overworldSaveKey:asgoreEpilogueSaveKey;
}
void runNextInitializationPage(lua_State *L, World &w) {
    while (!w.initializationPages.empty()) {
        auto name = std::move(w.initializationPages.front());
        w.initializationPages.pop_front();
        const auto &actor = w.actors.at(name);
        if (actor.removed) continue;
        w.event = std::move(name);
        startPage(L, w, 0);
        if (w.thread) {
            endPage(L, w);
            throw std::runtime_error(w.event + ": EventPage0 cannot suspend");
        }
        break;
    }
    w.event.clear();
    if (w.initializationPages.empty() && w.revealMapInstantly) {
        w.mapBlack = 0;
        w.revealMapInstantly = false;
    }
    if(w.initializationPages.empty() && w.saveRoomEntry) {
        save(L,w);
        w.saveRoomEntry=false;
    }
}

bool sceneMove(lua_State *L,World &w, Actor &a, double dx, double dy, bool walls);
enum class MapEntry { transition, direct, restore };
void enterMap(lua_State*,World&,const Transition&,MapEntry=MapEntry::transition,const MapSpriteState* savedPlayerSprite=nullptr);
bool move(lua_State *L, World &w, Actor &a, utpr::ow::Vector direction, bool walls) {
    if (&a == &w.avatar && (direction.x || direction.y)) w.lastMove = direction;
    double dx = direction.x * a.speed, dy = direction.y * a.speed;
    if (dx == 0 && dy == 0) return true;
    if(w.imported && walls && &a!=&w.avatar) syncActorPosition(L,w.avatar);
    // Script-file mode has point actors and no imported Unity wall geometry.
    auto &other = &a == &w.avatar ? w.npc : w.avatar;
    const bool unobstructed = !w.imported || sceneMove(L,w, a, dx, dy, walls);
    if (!unobstructed) {
        if(w.transfer.map.empty() && dx && dy && sceneMove(L,w,a,dx,0,walls)) dy=0;
        else if(w.transfer.map.empty() && dx && dy && sceneMove(L,w,a,0,dy,walls)) dx=0;
        else return false;
    }
    if (!w.imported && walls && w.npcPresent() && !other.ignoreCollision && !a.ignoreCollision) {
        double squared = dx * dx + dy * dy;
        double t = std::clamp(((other.x - a.x) * dx + (other.y - a.y) * dy) / squared, 0.0, 1.0);
        if (t > 0 && std::hypot(a.x + t * dx - other.x, a.y + t * dy - other.y) < 0.000001) {
            return false;
        }
    }
    setPosition(L, a, a.x + dx, a.y + dy);
    return unobstructed;
}
void advanceMovement(lua_State *L, World &w, Actor &a) {
    const double dx = a.destX-a.moveStart.x, dy = a.destY-a.moveStart.y;
    const double distance = std::hypot(dx,dy);
    const double divisor = std::max(1.0,distance);
    const bool unobstructed = move(L,w,a,{dx/divisor,dy/divisor},!a.wallPass);
    if (std::hypot(a.x-a.moveStart.x,a.y-a.moveStart.y) >= distance) {
        setPosition(L,a,a.destX,a.destY);
        a.moving = false;
    } else if (!unobstructed && !a.wallPass) a.moving = false;
}
void updateActor(lua_State *L, World &w, Actor &a) {
    syncActorPosition(L,a);
    if (a.rotating) advanceRotation(L,a);
    if (a.moving) advanceMovement(L,w,a);
}

} // namespace

void registerOverworld(lua_State *L) {
    auto *storage = lua_newuserdata(L, sizeof(World));
    auto* w=new (storage) World();
    w->avatar.hasAnimator=w->npc.hasAnimator=true;
    luaL_newmetatable(L, "UTPRmaster.Overworld");
    lua_pushcfunction(L, gcWorld);
    lua_setfield(L, -2, "__gc");
    lua_setmetatable(L, -2);
    lua_rawsetp(L, LUA_REGISTRYINDEX, &registryKey);
    module(L, "Player", playerFunctions);
    module(L, "Inventory", inventoryFunctions);
    module(L, "Map", mapFunctions);
    module(L, "Event", eventFunctions);
    module(L, "General", generalFunctions);
    module(L, "Screen", screenFunctions);
}

void prepareOverworldEvent(lua_State *L, const char *name) {
    auto &w = world(L);
    if (!name || !*name || std::strcmp(name, "Player") == 0)
        throw std::runtime_error("invalid event name for standalone script");
    w.scriptMap = w.map;
    w.event = name;
}
void startOverworldEvent(lua_State *L) {
    auto &w = world(L);
    startPage(L, w, 0);
    if (w.thread) {
        endPage(L, w);
        throw std::runtime_error("EventPage0 cannot suspend");
    }
    if (w.npcPresent() && w.npc.page > 0) startPage(L, w, w.npc.page);
}
namespace { void updateScreenEffects(lua_State*,World&); }
void updateOverworldScene(lua_State *L, double dt, bool menuHandledInput, bool initializing=false);
bool updatePlayerMenu(lua_State *L, World &w);
void stepOverworld(lua_State *L, double dt) {
    auto &w = world(L);
    if(w.modal==Modal::death) {
        if(stepDeathScreen(L,dt)) finishOverworldDeath(L);
        return;
    }
    updateScreenEffects(L,w);
    // The camera's black overlay moves through its full opacity range in 1/3 s.
    if(!w.transfer.map.empty()) {
        w.avatar.manual=false;
        if(w.transfer.noFadeIn) w.mapBlack=1.;
        else advanceSceneFade(L,true,dt);
        if(w.mapBlack>=1.) {
            Transition to=std::move(w.transfer);
            w.transfer={};
            if(w.thread) endPage(L,w);
            enterMap(L,w,to);
        }
        return;
    }
    if (!w.initializationPages.empty()) {
        w.avatar.manual = false;
        updateActor(L,w,w.avatar);
        updateOverworldScene(L,dt,false,true);
        runNextInitializationPage(L,w);
        return;
    }
    advanceSceneFade(L,false,dt);
    const bool menuHandledInput = w.mapBlack==0 && updatePlayerMenu(L,w);
    w.avatar.manual = false;
    if (w.modal == Modal::death) return;
    const bool scripted = w.avatar.moving;
    updateActor(L, w, w.avatar);
    if (w.npcPresent()) updateActor(L, w, w.npc);
    if (menuHandledInput) {
        const auto& bag = w.player.bag;
        const Item* selected = w.menu == PlayerMenu::itemAction ? bag.at(w.itemRow) : nullptr;
        updateOverworldScene(L, dt, true);
        if (w.menu == PlayerMenu::items || w.menu == PlayerMenu::itemAction) {
            if (bag.empty()) w.menu = PlayerMenu::main;
            else {
                w.itemRow = std::min(w.itemRow, static_cast<int>(bag.size()) - 1);
                if (selected && bag[w.itemRow] != selected) w.menu = PlayerMenu::items;
            }
        }
        return;
    }
    if (!scripted && w.mapBlack==0 && w.modal==Modal::none && w.dialogue==LUA_NOREF &&
        w.player.canMove && (!w.thread || w.player.allowMoveDuringPage)) {
        const int right=input(L,"Right"), left=input(L,"Left"), up=input(L,"Up"), down=input(L,"Down");
        const double dx = (right > 0) - (left > 0), dy = (up > 0) - (down > 0);
        const auto& clip=w.avatar.playing;
        auto facing=[&](const char* suffix,int dir) {
            return clip.empty()?w.avatar.dir==dir:clip.find(suffix)!=std::string::npos;
        };
        const bool released = (facing("Right",6) && right<=0) || (facing("Left",4) && left<=0) ||
                              (facing("Up",8) && up<=0) || (facing("Down",2) && down<=0);
        if (released && dx) w.avatar.dir = dx < 0 ? 4 : 6;
        else if (released && dy) w.avatar.dir = dy < 0 ? 2 : 8;
        else if (up==1) w.avatar.dir = 8;
        else if (right==1) w.avatar.dir = 6;
        else if (left==1) w.avatar.dir = 4;
        else if (down==1) w.avatar.dir = 2;
        else if (w.avatar.dir==0) {
            if(up>0) w.avatar.dir=8;
            else if(down>0) w.avatar.dir=2;
            else if(right>0) w.avatar.dir=6;
            else if(left>0) w.avatar.dir=4;
        }
        if (dx || dy) {
            double oldX = w.avatar.x, oldY = w.avatar.y;
            w.avatar.manual = move(L, w, w.avatar, {dx,dy}, true);
            if (w.imported && !w.thread && w.transfer.map.empty() && (w.avatar.x != oldX || w.avatar.y != oldY)) {
                if (--w.stepsUntilEncounter == 0) {
                    w.stepsUntilEncounter = GetRandomValue(300, 999);
                    w.randomBattle = !w.maps.at(w.map).noRandom;
                }
            }
        }
    }
    if (w.randomBattle) return;
    updateOverworldScene(L, dt, false);
    if (!w.thread) return;
    if (w.wait == Wait::modal && w.modal != Modal::none) return;
    if (w.wait == Wait::fadeBGM && w.fadeRemaining > 0) return;
    if (w.wait == Wait::dialog && w.dialogue != LUA_NOREF) return;
    if (w.wait == Wait::camera && w.cameraMoving) return;
    auto waiting=[&](const auto& effect){return effect.id==w.waitVersion;};
    if (w.wait==Wait::flash && std::any_of(w.flashes.begin(),w.flashes.end(),waiting)) return;
    if (w.wait==Wait::tone && std::any_of(w.tones.begin(),w.tones.end(),waiting)) return;
    if (w.wait == Wait::frames && --w.frames > 0) return;
    if (w.wait == Wait::motion || w.wait == Wait::rotation) {
        auto *a=findActor(w,w.waitActorName.c_str());
        if (a && w.wait == Wait::motion && a->moving && w.waitVersion==a->movementVersion) return;
        if (a && w.wait == Wait::rotation && a->rotating && w.waitVersion==a->rotationVersion) return;
    }
    if (w.wait == Wait::confirm && input(L, "Confirm") != 1) return;
    resumePage(L, w);
}



namespace {
namespace fs = std::filesystem;

void function(lua_State *L, const char *object, const char *name) {
    lua_getglobal(L, object);
    lua_getfield(L, -1, name);
    lua_remove(L, -2);
}
int screenInteger(lua_State* L,int index,int fallback) {
    auto value=luaL_optinteger(L,index,fallback);
    luaL_argcheck(L,value>=std::numeric_limits<int>::min() && value<=std::numeric_limits<int>::max(),
                  index,"expected a 32-bit integer");
    return static_cast<int>(value);
}
World::Channels screenColor(lua_State* L,int first,int alpha,bool checkRGB) {
    World::Channels color{};
    for(int i=0;i<4;++i) {
        color[i]=screenInteger(L,first+i,i==3?alpha:255);
        if(checkRGB && i<3) luaL_argcheck(L,color[i]>=0 && color[i]<=255,first+i,"expected color from 0 to 255");
    }
    return color;
}
void pushScreenColor(lua_State* L,const World::Channels& color) {
    lua_createtable(L,4,0);
    for(int i=0;i<4;++i) {
        lua_pushinteger(L,static_cast<unsigned char>(color[i]));
        lua_rawseti(L,-2,i+1);
    }
}
double cameraLeft(const World&);
double cameraBottom(const World&);
void syncScreenCanvas(lua_State* L,World& w) {
    auto& canvas=w.imageCanvas;
    if(canvas.sprite==LUA_NOREF) return;
    double x=cameraLeft(w)+320,y=cameraBottom(w)+240;
    if(canvas.x!=x || canvas.y!=y) setPosition(L,canvas,x,y);
}
void ensureImageCanvas(lua_State* L,World& w) {
    if(w.imageCanvas.sprite==LUA_NOREF) {
        createOverworldCanvas(L);
        w.imageCanvas.sprite=luaL_ref(L,LUA_REGISTRYINDEX);
        w.imageCanvas.x=320;
        w.imageCanvas.y=240;
    }
    syncScreenCanvas(L,w);
}
int displayImage(lua_State *L) {
    auto &w = world(L);
    const char *path = luaL_checkstring(L, 1);
    auto id = luaL_checkinteger(L, 2);
    double x = number(L, 3), y = number(L, 4);
    auto color=screenColor(L,5,255,true);
    if(!hasBattleSprite(L,path)) return luaL_error(L,"Screen.DispImg: missing sprite '%s'",path);
    ensureImageCanvas(L,w);
    auto& a=w.images["Image"+std::to_string(id)];
    if(!activeImage(L,a)) discardSprite(L,a);
    if(a.sprite==LUA_NOREF) {
        a=Actor{};
        lua_getglobal(L,"CreateSprite");
        lua_pushstring(L,path);
        lua_call(L,1,1);
        lua_getfield(L,-1,"SetParent");
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.imageCanvas.sprite);
        lua_call(L,1,0);
        lua_pushvalue(L,-1);
        a.sprite=luaL_ref(L,LUA_REGISTRYINDEX);
    } else {
        lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
        lua_getfield(L,-1,"Set");
        lua_pushstring(L,path);
        lua_call(L,1,0);
    }
    if(color[3]>=0 && color[3]<=255) {
        pushScreenColor(L,color);
        lua_setfield(L,-2,"color32");
    }
    lua_pop(L,1);
    setPosition(L,a,cameraLeft(w)+x,cameraBottom(w)+y);
    return 0;
}
int removeImage(lua_State *L) {
    auto &images = world(L).images;
    auto it = images.find("Image" + std::to_string(luaL_checkinteger(L, 1)));
    if (it != images.end()) { discardSprite(L, it->second); images.erase(it); }
    return 0;
}
void createScreenRectangle(lua_State* L,World& w,Actor& a) {
    ensureImageCanvas(L,w);
    lua_rawgeti(L,LUA_REGISTRYINDEX,w.imageCanvas.sprite);
    createScreenEffectSprite(L,-1);
    a=Actor{};
    a.sprite=luaL_ref(L,LUA_REGISTRYINDEX);
    lua_pop(L,1);
    syncActorPosition(L,a);
}
void paintRectangle(lua_State* L,const Actor& actor,const World::Channels& color) {
    lua_rawgeti(L,LUA_REGISTRYINDEX,actor.sprite);
    pushScreenColor(L,color);
    lua_setfield(L,-2,"color32");
    lua_pop(L,1);
}
void advanceTone(lua_State* L,const Actor& a,World::ToneTransition& tween) {
    tween.progress=std::min(tween.progress+4,tween.distance);
    double remaining=1-tween.progress/tween.distance;
    auto color=tween.to;
    for(size_t i=0;i<color.size();++i)
        color[i]=static_cast<int>(tween.to[i]-std::nearbyint((double(tween.to[i])-tween.from[i])*remaining));
    paintRectangle(L,a,color);
}
int setTone(lua_State *L) {
    bool anim = boolean(L, 1), wait = boolean(L, 2);
    if (anim && wait) requireRunningPage(L);
    auto color=screenColor(L,3,128,true);
    auto& w=world(L);
    auto& a=w.images["Tone"];
    if(!activeImage(L,a)) {
        discardSprite(L,a);
        createScreenRectangle(L,w,a);
        paintRectangle(L,a,{color[0],color[1],color[2],0});
    }
    if(!anim) {
        paintRectangle(L,a,color);
        if(color[3]==0) {discardSprite(L,a);w.images.erase("Tone");}
        return 0;
    }
    w.tones.erase(std::remove_if(w.tones.begin(),w.tones.end(),[&](const auto& t){return t.event==w.event;}),w.tones.end());
    World::Channels from{};
    lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
    lua_getfield(L,-1,"color32");
    double distance=0;
    for(int i=0;i<4;++i) {
        if(i==3) lua_getfield(L,-2,"alpha32");
        else lua_rawgeti(L,-1,i+1);
        from[i]=static_cast<int>(lua_tointeger(L,-1));
        lua_pop(L,1);
        distance=std::max(distance,std::abs(double(color[i])-from[i]));
    }
    lua_pop(L,2);
    if(distance==0) return 0;
    auto& tween=w.tones.emplace_back(World::ToneTransition{w.event,++w.nextEffect,from,color,distance,0});
    advanceTone(L,a,tween);
    if(!wait) return 0;
    w.waitVersion=tween.id;
    w.wait = Wait::tone;
    return lua_yield(L, 0);
}
int flashScreen(lua_State *L) {
    luaL_checkinteger(L,1);
    int frames=screenInteger(L,1,0);
    auto color=screenColor(L,2,255,false);
    bool wait = optionalBool(L, 6, true);
    if(wait) requireRunningPage(L);
    auto &w = world(L);
    // Restarting the same event coroutine leaves its current flash on the canvas.
    for(auto& flash:w.flashes) if(flash.event==w.event) flash.stopped=true;
    if(frames<=0) return 0;
    auto& flash=w.flashes.emplace_back(World::Flash{{},w.event,++w.nextEffect,frames,0,color[3]});
    createScreenRectangle(L,w,flash.image);
    paintRectangle(L,flash.image,color);
    if(!wait) return 0;
    w.waitVersion=flash.id;
    w.wait = Wait::flash;
    return lua_yield(L, 0);
}
void updateScreenEffects(lua_State* L,World& w) {
    if(!w.tones.empty()) {
        auto tone=w.images.find("Tone");
        if(tone==w.images.end() || !activeImage(L,tone->second)) w.tones.clear();
        else {
            auto done=[](const auto& t){return t.progress>=t.distance;};
            w.tones.erase(std::remove_if(w.tones.begin(),w.tones.end(),done),w.tones.end());
            for(auto& t:w.tones) advanceTone(L,tone->second,t);
        }
    }
    for(auto& f:w.flashes) {
        if(f.stopped) continue;
        if(++f.elapsed>=f.frames) {discardSprite(L,f.image);continue;}
        auto alpha=f.alpha-static_cast<long long>(f.alpha)*f.elapsed/f.frames;
        lua_rawgeti(L,LUA_REGISTRYINDEX,f.image.sprite);
        lua_pushinteger(L,static_cast<unsigned char>(alpha));
        lua_setfield(L,-2,"alpha32");
        lua_pop(L,1);
    }
    auto finished=[](const auto& f){return f.image.sprite==LUA_NOREF;};
    w.flashes.erase(std::remove_if(w.flashes.begin(),w.flashes.end(),finished),w.flashes.end());
}
int camera(lua_State *L, double x, double y, int start) {
    auto &w = world(L);
    const double speed = luaL_optnumber(L, start, 5);
    luaL_argcheck(L, speed > 0 && std::isfinite(speed), start, "speed must be positive and finite");
    bool straight = optionalBool(L, start+1, false), wait = optionalBool(L, start+2, true);
    if (wait) requireRunningPage(L);
    w.targetCamX = x; w.targetCamY = y;
    w.cameraSpeed = speed; w.straightCamera = straight;
    w.cameraMoving = x != w.camX || y != w.camY;
    if (!wait || !w.cameraMoving) return 0;
    w.wait = Wait::camera;
    return lua_yield(L, 0);
}
int centerCamera(lua_State *L) {
    auto &w = world(L); auto &a = actor(L);
    syncActorPosition(L,a);
    syncActorPosition(L,w.avatar);
    return camera(L,std::trunc(a.x-w.avatar.x),std::trunc(a.y-w.avatar.y),2);
}
int moveCamera(lua_State *L) { return camera(L, number(L, 1), number(L, 2), 3); }
int resetCamera(lua_State *L) { return camera(L, 0, 0, 1); }
// The text constructor and page table are on the stack.
double cameraBottom(const World&);
bool autoDialogAtTop(const World& w) { return std::ceil(w.avatar.y-cameraBottom(w))<230; }
int dialogFrameY(bool top) { return top?12:322; }
void drawDialogFrame(bool top) {
    int y=dialogFrameY(top);
    DrawRectangle(20,y,600,150,WHITE);
    DrawRectangle(25,y+5,590,140,BLACK);
}
void openOverworldDialog(lua_State* L,World& w,bool top,const char* progress="manual",const char* layer="Top") {
    lua_createtable(L,2,0);
    lua_pushinteger(L,42); lua_rawseti(L,-2,1);
    lua_pushnumber(L,480-dialogFrameY(top)-10-battleFontTopInset(L,"uidialog")); lua_rawseti(L,-2,2);
    lua_pushinteger(L,552); lua_pushstring(L,layer);
    lua_call(L,4,1);
    lua_pushstring(L,progress); lua_setfield(L,-2,"progressmode");
    lua_getfield(L,-1,"HideBubble"); lua_call(L,0,0);
    w.dialogue = luaL_ref(L,LUA_REGISTRYINDEX);
    w.dialogTop = top;
}

int setDialog(lua_State *L) {
    requireRunningPage(L);
    auto &w = world(L);
    if (w.dialogue != LUA_NOREF) return luaL_error(L, "dialogue is already open");
    const bool table = lua_istable(L,1);
    if (!table) luaL_checktype(L,1,LUA_TSTRING);
    const size_t lines = table ? lua_rawlen(L,1) : 1;
    luaL_argcheck(L, lines > 0, 1, "empty dialogue");
    bool formatted = optionalBool(L, 2, true);
    const bool top = optionalBool(L, 4, autoDialogAtTop(w));
    pushOverworldTextConstructor(L,3,formatted);
    lua_createtable(L, static_cast<int>(lines), 0);
    for (size_t i = 0; i < lines; ++i) {
        if (table) lua_rawgeti(L, 1, i+1); else lua_pushvalue(L,1);
        const char *text = luaL_checkstring(L,-1);
        auto page="[font:uidialog]"+(formatted ? utpr::regularMessage(text) : std::string(text));
        lua_pushlstring(L,page.data(),page.size());
        lua_remove(L, -2);
        lua_rawseti(L,-2,i+1);
    }
    openOverworldDialog(L,w,top);
    w.wait = Wait::dialog;
    return lua_yield(L,0);
}
int endDialog(lua_State *L) {
    auto &w = world(L);
    if (w.dialogue != LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.dialogue);
        lua_getfield(L,-1,"Remove"); lua_call(L,0,0); lua_pop(L,1);
        luaL_unref(L,LUA_REGISTRYINDEX,w.dialogue);
        w.dialogue = LUA_NOREF;
    }
    return 0;
}
int playSound(lua_State *L) {
    const char *name = luaL_checkstring(L,1);
    double volume = std::clamp(luaL_optnumber(L,2,0.65),0.,1.);
    function(L,"Audio","PlaySound"); lua_pushstring(L,name); lua_pushnumber(L,volume);
    lua_call(L,2,0); return 0;
}
int playMusic(lua_State *L) {
    auto &w = world(L);
    const char *name = luaL_checkstring(L,1);
    double volume = std::clamp(number(L,2),0.,1.);
    const char *channel = w.maps.at(w.map).kept ? "StaticKeptAudio" : "src";
    function(L,"NewAudio","Exists"); lua_pushstring(L,channel); lua_call(L,1,1);
    bool exists = lua_toboolean(L,-1); lua_pop(L,1);
    if (!exists) {
        function(L,"NewAudio","CreateChannel"); lua_pushstring(L,channel); lua_call(L,1,0);
    }
    function(L,"NewAudio","PlayMusic");
    lua_pushstring(L,channel); lua_pushstring(L,name); lua_pushboolean(L,1); lua_pushnumber(L,volume);
    lua_call(L,4,0); return 0;
}
int stopMusic(lua_State *L) {
    auto &w = world(L);
    auto fade = luaL_optinteger(L,1,0);
    luaL_argcheck(L,fade>=0,1,"negative fade duration");
    bool wait=optionalBool(L,2,false);
    if(wait && fade) requireRunningPage(L);
    if(w.fadeRemaining>0) return luaL_error(L,"music is already fading");
    const char *channel=w.maps.at(w.map).kept?"StaticKeptAudio":"src";
    function(L,"NewAudio","isStopped"); lua_pushstring(L,channel);lua_call(L,1,1);
    if(lua_toboolean(L,-1)) return luaL_error(L,"no music is playing");
    lua_pop(L,1);
    if(!fade) {
        function(L,"NewAudio","Stop");lua_pushstring(L,channel);lua_call(L,1,0);return 0;
    }
    function(L,"NewAudio","GetVolume");lua_pushstring(L,channel);lua_call(L,1,1);
    w.fadeVolume=lua_tonumber(L,-1);lua_pop(L,1);w.fadeChannel=channel;
    w.fadeFrames=w.fadeRemaining=static_cast<double>(fade);
    if(!wait) return 0;
    w.wait=Wait::fadeBGM;return lua_yield(L,0);
}

utpr::ow::Box atActor(utpr::ow::Box box,const Actor& actor) {
    box.center.x+=actor.x; box.center.y+=actor.y;
    return box;
}
utpr::ow::Box actorBox(lua_State *L,const Actor& actor) {
    auto box=actor.box;
    if(actor.sprite==LUA_NOREF) return atActor(box,actor);
    MapSpriteTransform t;
    lua_rawgeti(L,LUA_REGISTRYINDEX,actor.sprite);
    const bool active=getMapSpriteTransform(L,-1,t);
    lua_pop(L,1);
    if(!active) return atActor(box,actor);
    const auto& basis=t.basis;
    for(auto* v:{&box.center,&box.horizontal,&box.vertical})
        *v={basis[0]*v->x+basis[2]*v->y,basis[1]*v->x+basis[3]*v->y};
    box.center.x+=t.x;box.center.y+=t.y;
    return box;
}
utpr::ow::Box segmentBox(const Segment& s) {
    return {{(s.x2+s.x1)/2,(s.y2+s.y1)/2},{(s.x2-s.x1)/2,(s.y2-s.y1)/2},{}};
}
bool insideRestoreObstacle(const utpr::ow::Box& player,const std::vector<utpr::ow::Vector>& outline) {
    bool inside=false;
    auto a=outline.back();
    for(auto b:outline) {
        if(utpr::ow::cast(player,{},segmentBox({a.x,a.y,b.x,b.y}),true)) return true;
        if((a.y>player.center.y)!=(b.y>player.center.y)) {
            double crossing=a.x+(player.center.y-a.y)*(b.x-a.x)/(b.y-a.y);
            if(player.center.x<crossing) inside=!inside;
        }
        a=b;
    }
    return inside;
}
bool sceneMove(lua_State *L,World &w, Actor &a, double dx, double dy, bool walls) {
    if(!a.hasBox) return true;
    auto box=&a==&w.avatar?atActor(a.box,a):actorBox(L,a);
    utpr::ow::Vector delta{dx,dy};
    double obstacle=2;
    bool insideRestoredObstacle=false;
    auto block=[&](const utpr::ow::Box& target) {
        auto hit=utpr::ow::cast(box,delta,target,true);
        if(!hit) return;
        // Older saves can place the corrected player collider inside a wall or NPC.
        // Allow leaving that overlap; the next approach collides normally.
        if(*hit==0 && &a==&w.avatar && w.restoredPlayerBox && utpr::ow::cast(box,{},target,true)
           && utpr::ow::cast(*w.restoredPlayerBox,{},target,true)) {
            insideRestoredObstacle=true;
            return;
        }
        obstacle=std::min(obstacle,*hit);
    };
    if(walls && !a.ignoreCollision) {
        for(const auto &wall:w.walls) block(segmentBox(wall));
        for(const auto &pair:w.actors) {
            const auto &other=pair.second;
            if(&other!=&a && other.hasBox && !other.ignoreCollision && !other.removed && other.page!=-1)
                block(actorBox(L,other));
        }
        if(&a!=&w.avatar && !w.avatar.ignoreCollision) block(atActor(w.playerContact,w.avatar));
        if(&a==&w.avatar && !insideRestoredObstacle) w.restoredPlayerBox.reset();
    }
    if(&a==&w.avatar && !w.thread && w.initializationPages.empty() && w.mapBlack==0 && w.player.canMove) {
        const auto contact=atActor(w.playerContact,a);
        const Portal* nearest=nullptr;
        for(const auto& tp:w.portals) {
            auto hit=utpr::ow::cast(contact,delta,segmentBox(tp),true);
            if(hit && *hit<=obstacle) {nearest=&tp;obstacle=*hit;}
        }
        if(nearest) w.transfer={nearest->map,nearest->x,nearest->y,nearest->dir,nearest->noFadeIn,nearest->noFadeOut};
    }
    return obstacle>1;
}
void cleanupScene(lua_State *L, World &w) {
    for (auto &entry : w.actors) {
        rememberEvent(L,w,entry.first,entry.second);
        discardSprite(L,entry.second);
        luaL_unref(L,LUA_REGISTRYINDEX,entry.second.environment);
    }
    for (auto &entry : w.images) discardSprite(L,entry.second);
    for(auto& flash:w.flashes) discardSprite(L,flash.image);
    w.flashes.clear();
    w.tones.clear();
    discardSprite(L,w.imageCanvas);
    clearSceneText(L);
    luaL_unref(L,LUA_REGISTRYINDEX,w.dialogue);
    w.dialogue=LUA_NOREF;
    clearOverworldLayerSprites(L);
    w.actors.clear(); w.images.clear(); w.art.clear(); w.portals.clear(); w.walls.clear();
    w.actorOrder.clear();
    w.parallelEvents.clear();
    w.freeParallelSlots.clear();
    w.initializationPages.clear();
}
fs::path assetsRoot() {
    const char *env = std::getenv("UTPR_OVERWORLD_ASSETS");
    return env && *env ? fs::u8path(env) : applicationDirectory()/"ow-assets";
}
fs::path defaultRoot(lua_State *L) {
    lua_getglobal(L,"UTPRDefaultRoot");
    auto p = fs::u8path(lua_isstring(L,-1) ? lua_tostring(L,-1) : "");
    lua_pop(L,1); return p;
}
void loadMapCatalogue(World &w) {
    w.assets=assetsRoot();
    for(const auto &file:fs::directory_iterator(w.assets)) {
        if(file.path().extension()!=".map" || !file.is_regular_file()) continue;
        auto name=file.path().stem().u8string();
        auto &settings=w.maps.try_emplace(name,MapInfo{nullptr,"","",false,false}).first->second;
        std::ifstream in(file.path());
        std::string tag;
        if(!(in>>tag>>std::quoted(settings.music)>>std::quoted(settings.mod)>>settings.kept>>settings.noRandom) || tag!="map")
            throw std::runtime_error("invalid map header: "+file.path().u8string());
    }
}
void loadNPC(lua_State *L, World &w, SceneActor &a) {
    if (a.script == "none") return;
    fs::path rel = fs::u8path(a.script);
    if(rel.extension()!=".lua") rel+=".lua";
    const auto modPath=overworldModRoot(w.defaults,w.maps.at(w.map).mod)/"Lua"/"Events"/rel;
    const auto defaultPath=w.defaults/"Lua"/"Events"/rel;
    const auto& path=fs::is_regular_file(modPath)?modPath:defaultPath;
    if (!fs::is_regular_file(path))
        throw std::runtime_error(w.map+" / "+w.event+": cannot load event script "+rel.u8string()+
                                 " (mod: "+modPath.u8string()+", default: "+defaultPath.u8string()+")");
    std::ifstream file(path, std::ios::binary);
    if(!file) throw std::runtime_error(w.map+" / "+w.event+": cannot read "+path.u8string());
    std::string text{std::istreambuf_iterator<char>(file),{}};
    normalizeNotEqual(text);
    auto tag = "@" + path.u8string();
    size_t offset = text.compare(0,3,"\xef\xbb\xbf") == 0 ? 3 : 0;
    if (luaL_loadbufferx(L,text.data()+offset,text.size()-offset,tag.c_str(),"t") != LUA_OK)
        throw std::runtime_error(lua_tostring(L,-1));
    lua_newtable(L);lua_pushvalue(L,-1);lua_setfield(L,-2,"_G");
    lua_newtable(L);
    lua_pushglobaltable(L); lua_setfield(L,-2,"__index");
    lua_setmetatable(L,-2);
    bindScriptFileLoaders(L,-1);
    lua_pushvalue(L,-1);
    a.environment = luaL_ref(L,LUA_REGISTRYINDEX);
    lua_setupvalue(L,-2,1);
    if (lua_pcall(L,0,0,0) != LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
}
void playActorClip(lua_State* L,Actor& a,const std::string& name) {
    auto clip=a.clips.find(name);
    if(clip==a.clips.end() || a.playing==name) return;
    bool initial=a.playing.empty();
    pushActorSprite(L,a);
    if(initial) {
        lua_getfield(L,-1,"SetPivot");lua_pushnumber(L,.5);lua_pushnumber(L,0);lua_call(L,2,0);
    }
    lua_getfield(L,-1,"SetAnimation");
    const auto& frames=clip->second.frames;
    lua_createtable(L,static_cast<int>(frames.size()),0);
    for(size_t i=0;i<frames.size();++i) {lua_pushstring(L,frames[i].c_str());lua_rawseti(L,-2,i+1);}
    lua_pushnumber(L,clip->second.seconds);
    if(lua_pcall(L,2,0,0)!=LUA_OK) throw std::runtime_error("animation "+name+": "+lua_tostring(L,-1));
    lua_pop(L,1);
    a.playing=name;
}
void updateActorClip(lua_State* L,Actor& a) {
    if(a.clips.empty()) return;
    bool moved=a.x!=a.lastX || a.y!=a.lastY;
    a.lastX=a.x;a.lastY=a.y;
    if(moved) a.movingFrames=3;
    if(a.clips.count(a.header)) playActorClip(L,a,a.header);
    else {
        const char* facing=a.dir==4?"Left":a.dir==6?"Right":a.dir==8?"Up":"Down";
        if(a.dir==0) {
            facing="";
            for(auto* suffix:{"Up","Right","Left","Down"})
                if(a.playing.find(suffix)!=std::string::npos) {facing=suffix;break;}
        }
        playActorClip(L,a,a.header+(moved || a.movingFrames ? "Moving" : "Stop")+facing);
    }
    if(!moved && a.movingFrames>0) --a.movingFrames;
}
void enterMap(lua_State *L, World &w, const Transition &to,MapEntry entry,const MapSpriteState* savedPlayerSprite) {
    std::ifstream file(w.assets / fs::u8path(to.map + ".map"));
    if (!file) throw std::runtime_error("imported map not found: " + to.map);
    cleanupScene(L,w);
    w.map = to.map;
    w.saveRoomEntry=w.slotKind==World::Slot::epilogue && entry!=MapEntry::restore && epilogueRoom(w.map);
    w.mapBlack=1;
    w.revealMapInstantly=to.noFadeOut;
    w.restoredPlayerBox.reset();
    w.menu = PlayerMenu::closed;
    w.randomBattle = false;
    const bool carryPlayer=entry==MapEntry::transition && activeImage(L,w.avatar);
    if(carryPlayer) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.avatar.sprite);
        lua_getfield(L,-1,"shader");lua_getfield(L,-1,"Revert");lua_call(L,0,0);lua_pop(L,2);
    } else {
        discardSprite(L,w.avatar);
        w.avatar.playing.clear();
    }
    w.avatar.clips.clear(); w.avatar.initial.clear();
    auto &settings = w.maps.at(w.map);
    setPresenceScene("In the Overworld",settings.saveName?settings.saveName:w.map,false);
    w.avatar.x=to.x; w.avatar.y=to.y; w.avatar.dir=to.dir; w.avatar.moving=false;
    // TransitionOverworld overrides the Player prefab collider to 0.30 x 0.20
    // with a +0.10 Y offset, at 100 world pixels per unit.
    w.avatar.hasBox=true; w.avatar.box=w.playerContact=playerCollider;
    w.camX=w.camY=0; w.cameraMoving=false; w.sceneWidth=640; w.sceneHeight=480;
    w.cameraBounds.reset();
    std::optional<utpr::ow::Vector> backgroundSize;
    Transition roomEntry=to;
    bool restoreAtEntry=false;
    std::string row;
    while (std::getline(file,row)) {
        std::istringstream in(row);
        auto hasField=[&]{return !in.eof() && (in>>std::ws) && !in.eof();};
        std::string kind;
        if(!(in>>kind)) continue;
        if (kind=="map") {
            std::string music,mod; bool kept,safe;
            in >> std::quoted(music) >> std::quoted(mod) >> kept >> safe;
            // Runtime overrides already live in MapInfo; imported values are read on first start.
        } else if(kind=="bounds") {
            auto& size=backgroundSize.emplace();
            in>>size.x>>size.y;
        } else if(kind=="camera-bounds") {
            auto& box=w.cameraBounds.emplace();
            in>>box.left>>box.bottom>>box.right>>box.top;
            if(!(box.right-box.left>=640 && box.top-box.bottom>=480))
                in.setstate(std::ios::failbit);
        } else if(kind=="entry") {
            in>>roomEntry.x>>roomEntry.y>>roomEntry.dir;
        } else if(kind=="restore-obstacle" && entry==MapEntry::restore) {
            // A map revision can place new solid rubble over an old save's position.
            int count=0;
            in>>count;
            std::vector<utpr::ow::Vector> outline;
            for(int i=0;i<count && in;++i) {
                utpr::ow::Vector vertex;
                in>>vertex.x>>vertex.y;
                outline.push_back(vertex);
            }
            if(count<3) in.setstate(std::ios::failbit);
            if(in && insideRestoreObstacle(atActor(playerCollider,w.avatar),outline)) restoreAtEntry=true;
        } else if (kind=="actor") {
            std::string name; int count;
            in >> std::quoted(name);
            auto [it,inserted] = w.actors.try_emplace(name);
            if(inserted) w.actorOrder.push_back(name);
            auto &a = it->second;
            in >> std::quoted(a.script) >> a.x >> a.y >> a.page >> a.speed >> count;
            for (int i=0;i<count;++i) { int page=0,trigger=0; in>>page>>trigger; a.triggers[page]=trigger; }
            if(hasField()) in>>a.initialZ;
        } else if(kind=="actorbox") {
            std::string name; int layer;
            in>>std::quoted(name)>>layer;
            auto& a=w.actors.at(name);
            auto& box=a.box;
            in>>a.touchTrigger>>box.center.x>>box.center.y>>box.horizontal.x>>box.horizontal.y
              >>box.vertical.x>>box.vertical.y;
            a.hasBoxRecord=true;
            a.hasBox=std::hypot(box.horizontal.x,box.horizontal.y)>0 && std::hypot(box.vertical.x,box.vertical.y)>0;
            a.ignoreCollision=layer!=21;
        } else if(kind=="actortransform") {
            std::string name;
            in>>std::quoted(name);
            auto& a=w.actors.at(name);
            auto& p=a.scenePose;
            in>>p.scaleX>>p.scaleY>>p.angle>>p.shear;
            a.angles[2]=p.angle;
            a.box={};
            in>>a.box.center.x>>a.box.center.y>>a.box.horizontal.x>>a.box.vertical.y;
            a.hasBox=a.box.horizontal.x!=0 && a.box.vertical.y!=0;
        } else if(kind=="animator" || kind=="clip") {
            std::string name;in>>std::quoted(name);
            Actor& a=name=="Player"?w.avatar:static_cast<Actor&>(w.actors.at(name));
            if(kind=="animator") {
                if(name!="Player") w.actors.at(name).hasAnimator=true;
                int dir;std::string header;
                in>>dir>>std::quoted(a.initial)>>std::quoted(header);
                if(name!="Player") {
                    a.header=header;
                    a.dir=dir;
                }
            } else {
                std::string clip;int count=0;in>>std::quoted(clip);
                auto& anim=a.clips[clip];
                in>>anim.seconds>>count;
                for(int i=0;i<count && in;++i) {std::string frame;in>>std::quoted(frame);anim.frames.push_back(frame);}
            }
        } else if(kind=="image") {
            MapImage i{};
            in>>std::quoted(i.name)>>std::quoted(i.file)>>i.x>>i.y>>i.width>>i.height>>i.px>>i.py>>i.order;
            if(hasField()) in>>std::quoted(i.spriteName);
            if(hasField()) in>>i.depth;
            if(hasField()) in>>i.parallaxWidth>>i.parallaxHeight;
            if(hasField()) for(auto& channel:i.tint) in>>channel;
            w.sceneWidth=std::max(w.sceneWidth,i.x+i.width*(1-i.px));
            w.sceneHeight=std::max(w.sceneHeight,i.y+i.height*(1-i.py));
            w.art.push_back(i);
        } else if(kind=="wall") {
            Segment s{}; in>>s.x1>>s.y1>>s.x2>>s.y2; w.walls.push_back(s);
        } else if(kind=="portal") {
            Portal p{};
            in>>p.x1>>p.y1>>p.x2>>p.y2>>std::quoted(p.map)>>p.x>>p.y>>p.dir;
            if(in && !in.eof()) {
                in>>std::ws;
                if(!in.eof()) in>>p.noFadeIn>>p.noFadeOut;
            }
            w.portals.push_back(p);
        }
        if (!in) throw std::runtime_error("malformed "+to.map+".map record: "+row);
    }
    if(backgroundSize) {
        w.sceneWidth=std::max(640.,std::round(backgroundSize->x));
        w.sceneHeight=std::max(480.,std::round(backgroundSize->y));
    }
    if(entry==MapEntry::direct || restoreAtEntry) {
        w.avatar.x=roomEntry.x;
        w.avatar.y=roomEntry.y;
        w.avatar.dir=roomEntry.dir;
        if(restoreAtEntry && w.slotKind==World::Slot::epilogue) w.saveRoomEntry=true;
    }
    std::stable_sort(w.art.begin(),w.art.end(),[&](const MapImage &a,const MapImage &b){
        bool ae=w.actors.count(a.name),be=w.actors.count(b.name);
        if(ae!=be) return !ae;
        if(a.order!=b.order) return a.order<b.order;
        return a.y>b.y;
    });
    settings.visited=true;
    if(w.slotKind!=World::Slot::ordinary) {
        const int dir=w.avatar.dir;
        w.lastMove={dir==4?-1.:dir==6?1.:0.,dir==2?-1.:dir==8?1.:0.};
    }
    const auto modRoot=overworldModRoot(w.defaults,settings.mod);
    if(settings.mod=="Overwork") {
        if(auto gear=utpr::asgoreStartingGear(w.player.weapon->name)) w.player.weapon=gear;
        if(auto gear=utpr::asgoreStartingGear(w.player.armor->name)) w.player.armor=gear;
    }
    changeModRoot(L,modRoot);
    setRealGlobal("ModFolder",settings.mod);
    if(entry==MapEntry::direct || restoreAtEntry) {
        recordPlayerPosition(L,w);
        recordOriginMap(w);
    }
    enterMapMusic(settings.kept,settings.music);
    auto initializeClip=[&](Actor& actor) {
        actor.lastX=actor.x;actor.lastY=actor.y;actor.movingFrames=0;
        playActorClip(L,actor,actor.initial);
        updateActorClip(L,actor);
    };
    if(carryPlayer) {
        setPosition(L,w.avatar,w.avatar.x,w.avatar.y);
        updateActorClip(L,w.avatar);
    } else initializeClip(w.avatar);
    if(savedPlayerSprite) {
        pushActorSprite(L,w.avatar);restoreMapSprite(L,-1,*savedPlayerSprite);lua_pop(L,1);
    }
    w.playerCameraOffsetY=0;
    syncActorPosition(L,w.avatar);
    if(entry==MapEntry::restore) w.restoredPlayerBox=atActor(w.avatar.box,w.avatar);
    auto& savedEvents=w.savedEvents[w.map];
    for(const auto& image:w.art) {
        auto it=w.actors.find(image.name);
        if(it==w.actors.end()) continue;
        it->second.tint=image.tint;
        if(it->second.hasAnimator) continue;
        auto path=w.assets/fs::u8path(image.file);
        auto name=image.spriteName.empty()?path.stem().u8string():image.spriteName;
        pushActorSprite(L,it->second);
        setMapSpriteImage(L,-1,path,w.textures[path.u8string()],name,image.width,image.height,image.px,image.py);
        lua_pop(L,1);
    }
    // Top-level Lua can remove another event while its scene is being loaded.
    const auto loadingOrder=w.actorOrder;
    for (const auto &name : loadingOrder) {
        auto& actor=w.actors.at(name);
        if(actor.removed) continue;
        auto saved=savedEvents.find(name);
        if(saved!=savedEvents.end()) {
            actor.page=saved->second.page;
            if(saved->second.hasProperties) {
                actor.ignoreCollision=saved->second.ignoreCollision;
                actor.header=saved->second.header;
            }
        }
        if(actor.page!=-1) {
            const auto& pose=actor.scenePose;
            if(actor.sprite==LUA_NOREF && (pose.scaleX!=1 || pose.scaleY!=1 || pose.angle!=0 || pose.shear!=0)) {
                pushActorSprite(L,actor);lua_pop(L,1);
            }
            initializeClip(actor);
            if(saved!=savedEvents.end() && saved->second.sprite) {
                pushActorSprite(L,actor);restoreMapSprite(L,-1,*saved->second.sprite);lua_pop(L,1);
            }
        }
        w.event=name;
        loadNPC(L,w,actor);
        if(actor.triggers.count(0)) w.initializationPages.push_back(name);
    }
    for(auto& [name,actor]:w.actors)
        if(!actor.removed && actor.page==-1) removeSceneActor(L,w,name,actor);
    runNextInitializationPage(L,w);
}

double cameraLeft(const World &w) {
    const double left=w.cameraBounds?w.cameraBounds->left:0.;
    const double right=w.cameraBounds?w.cameraBounds->right:w.sceneWidth;
    return std::clamp(w.avatar.x-320.,left,right-640.)+w.camX;
}
double cameraBottom(const World &w) {
    const double bottom=w.cameraBounds?w.cameraBounds->bottom:0.;
    const double top=w.cameraBounds?w.cameraBounds->top:w.sceneHeight;
    return std::clamp(w.avatar.y+w.playerCameraOffsetY-240.,bottom,top-480.)+w.camY;
}
void picture(World &w,const fs::path &path,double x,double y,double width,double height,double px,double py,const Actor *actor=nullptr,Color tint=WHITE) {
    auto key=path.u8string();
    auto [it,inserted]=w.textures.try_emplace(key);
    if(inserted && fs::is_regular_file(path)) it->second=loadSpriteTexture(path);
    Texture2D tex=it->second;
    if(!tex.id) return;
    if(width==0) width=tex.width;
    if(height==0) height=tex.height;
    rlPushMatrix();
    rlTranslatef(float(x-cameraLeft(w)),float(480-y+cameraBottom(w)),0);
    if(actor) {
        rlRotatef(float(-actor->angles[1]),0,1,0);
        rlRotatef(float(actor->angles[0]),1,0,0);
        rlRotatef(float(-actor->angles[2]),0,0,1);
    }
    Rectangle dest{float(-width*px),float(-height*(1-py)),float(width),float(height)};
    DrawTexturePro(tex,{0,0,float(tex.width),float(tex.height)},dest,{0,0},0,tint);
    rlPopMatrix();
}
} // namespace

void startOverworldMap(lua_State *L,const char *name,const std::optional<std::string>& newPlayerName) {
    auto &w=world(L);
    loadMapCatalogue(w);
    if(!w.maps.count(name)) throw std::runtime_error("unknown overworld map: "+std::string(name));
    w.playSeconds=2*60*60;
    if(newPlayerName) w.player.name=*newPlayerName;
    w.profileName=w.player.name;
    w.defaults=defaultRoot(L);
    w.imported=true;
    enterMap(L,w,{name,320,200,2},MapEntry::direct);
}
void startAsgoreEpilogue(lua_State* L,bool storeProgress) {
    auto& w=world(L);
    if(w.thread) endPage(L,w);
    if(!w.imported) loadMapCatalogue(w);
    w.defaults=defaultRoot(L);
    w.imported=true;
    w.profileName=w.player.name;
    w.slotKind=storeProgress?World::Slot::epilogue:World::Slot::practice;
    w.player.canMove=true;
    resetSceneCamera();
    enterMap(L,w,{"throne_ruins",320,200,2,false,true},MapEntry::direct);
}
void saveAsgoreEpilogueOnExit(lua_State* L) {
    auto& w=world(L);
    if(w.slotKind==World::Slot::epilogue && epilogueRoom(w.map) && w.mapBlack==0 &&
       !w.thread && w.initializationPages.empty() && w.transfer.map.empty() &&
       w.modal==Modal::none && w.player.canMove)
        save(L,w);
}
std::pair<double,double> overworldCameraPosition(lua_State* L) {
    const auto& w=world(L);
    return {cameraLeft(w),cameraBottom(w)};
}
void moveOverworldCamera(lua_State* L,double dx,double dy) {
    auto& w=world(L);
    w.camX+=dx;
    w.camY+=dy;
    syncScreenCanvas(L,w);
}
void resetOverworldCamera(lua_State* L) {
    auto& w=world(L);
    moveOverworldCamera(L,-w.camX,-w.camY);
}
void drawOverworld(lua_State *L) {
    auto &w=world(L);
    auto drawImages=[&] {
        if(w.imageCanvas.sprite==LUA_NOREF) return;
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.imageCanvas.sprite);
        drawMapSprite(L,-1,cameraLeft(w),cameraBottom(w));
        lua_pop(L,1);
    };
    if(!w.imported) {
        drawImages();
        if(w.dialogue!=LUA_NOREF && w.menu!=PlayerMenu::itemMessage) drawDialogFrame(w.dialogTop);
        return;
    }
    struct Drawable { Actor* actor; const MapImage* image; int order; double depth,y; };
    std::vector<Drawable> actors;
    auto enqueue=[&](Actor& actor,const MapImage* image) {
        double depth=actor.initialZ;
        if(actor.sprite!=LUA_NOREF) {
            lua_rawgeti(L,LUA_REGISTRYINDEX,actor.sprite);
            lua_getfield(L,-1,"isactive");
            const bool active=lua_toboolean(L,-1)!=0;
            lua_pop(L,1);
            if(!active) {lua_pop(L,1);return;}
            lua_getfield(L,-1,"absz");
            depth=lua_tonumber(L,-1);lua_pop(L,2);
        }
        actors.push_back({&actor,image,image?image->order:0,depth,actor.y});
    };
    for(const auto& image:w.art) {
        auto it=w.actors.find(image.name);
        if(it==w.actors.end()) actors.push_back({nullptr,&image,image.order,image.depth,image.y});
        else if(!it->second.removed && it->second.page!=-1) enqueue(it->second,&image);
    }
    for(auto& [name,actor]:w.actors) {
        if(actor.sprite==LUA_NOREF || actor.removed || actor.page==-1) continue;
        if(std::none_of(actors.begin(),actors.end(),[&](const Drawable& d){return d.actor==&actor;}))
            enqueue(actor,nullptr);
    }
    enqueue(w.avatar,nullptr);
    std::stable_sort(actors.begin(),actors.end(),[](const Drawable& a,const Drawable& b) {
        if(a.order!=b.order) return a.order<b.order;
        if(a.depth!=b.depth) return a.depth>b.depth;
        return a.y>b.y;
    });
    for(const auto& d:actors) {
        if(!d.actor) {
            const auto& i=*d.image;
            auto parallax=[](double original,double layer,double map,double view,double offset) {
                if(std::round(layer)<=view || map<=view) return original;
                return layer/2+(map-layer)*offset/(map-view);
            };
            double x=parallax(i.x,i.parallaxWidth,w.sceneWidth,640,cameraLeft(w));
            double y=parallax(i.y,i.parallaxHeight,w.sceneHeight,480,cameraBottom(w));
            picture(w,w.assets/fs::u8path(i.file),x,y,i.width,i.height,i.px,i.py,nullptr,i.drawColor());
            continue;
        }
        auto& a=*d.actor;
        if(a.sprite!=LUA_NOREF && (&a!=&w.avatar || !a.playing.empty())) {
            lua_rawgeti(L,LUA_REGISTRYINDEX,a.sprite);
            drawMapSprite(L,-1,cameraLeft(w),cameraBottom(w));
            lua_pop(L,1);
        } else if(d.image) {
            const auto& i=*d.image;
            picture(w,w.assets/fs::u8path(i.file),a.x,a.y,i.width,i.height,i.px,i.py,&a,i.drawColor());
        } else if(&a==&w.avatar) {
            int first=a.dir==2?0:a.dir==4?4:a.dir==6?8:12;
            int frame=first+(a.manual||a.moving?int(w.walkTime*8)%4:0);
            const char *folder=a.header=="Chara"?"CharaOW":a.header=="MK"?"MonsterKidOW":
                a.header=="Asriel"?"AsrielOW":a.header=="Booster"?"BoosterOW":"FriskUT";
            picture(w,w.defaults/"Sprites"/folder/(std::to_string(frame)+".png"),a.x,a.y,0,0,.5,0,&a);
        }
    }
    drawImages();
    if(w.dialogue!=LUA_NOREF && w.menu!=PlayerMenu::itemMessage) drawDialogFrame(w.dialogTop);
}
void drawModal(lua_State*,World&);
void drawPlayerMenu(lua_State *L, World &w);
namespace {
void menuHeart(lua_State*,World&,int,int);
void drawBattleEntry(lua_State* L,World& w,double time) {
    auto& player=w.avatar;
    double height=0;
    if(player.sprite!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,player.sprite);
        lua_getfield(L,-1,"height");height=lua_tonumber(L,-1);lua_pop(L,2);
    }
    if(time<0) {
        picture(w,applicationDirectory()/"assets/EncounterBubble.png",player.x,player.y+height+6,20,20,.5,0);
        return;
    }
    DrawRectangle(0,0,640,480,BLACK);
    constexpr double blinkTime=.3;
    if(time<blinkTime && player.sprite!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,player.sprite);
        drawMapSprite(L,-1,cameraLeft(w),cameraBottom(w));lua_pop(L,1);
    }
    if(time<blinkTime && int(time/.075)%2==1) return;
    double progress=std::clamp(time-blinkTime,0.,1.);
    double x=player.x-cameraLeft(w),y=player.y-cameraBottom(w)+height/2.5;
    menuHeart(L,w,int(std::round(x+(48-x)*progress)),480-int(std::round(y+(25-y)*progress)));
}
}
void drawOverworldOverlay(lua_State *L) {
    auto &w=world(L);
    drawModal(L,w);
    drawPlayerMenu(L,w);
    if(w.menu==PlayerMenu::itemMessage && w.dialogue!=LUA_NOREF) {
        drawDialogFrame(w.dialogTop);
        drawOnlyText(L,w.dialogue);
    }
    if(w.battleEntryTime) drawBattleEntry(L,w,*w.battleEntryTime);
}
void updateModal(lua_State*,World&);
void releaseFinishedDialog(lua_State* L,World& w) {
    if(w.dialogue!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.dialogue); lua_getfield(L,-1,"isactive");
        bool active=lua_toboolean(L,-1);lua_pop(L,2);
        if(!active) {luaL_unref(L,LUA_REGISTRYINDEX,w.dialogue);w.dialogue=LUA_NOREF;}
    }
}
bool runParallelPage(lua_State *L, World& w, const std::string& name, const SceneActor& actor) {
    if(!pushEventPage(L,w,name,*actor.parallelPage)) return true;

    auto mainEvent=std::move(w.event);
    w.event=name;
    w.parallel=true;
    if(!w.parallelThread) {
        w.parallelThread=lua_newthread(L);
        lua_rawsetp(L,LUA_REGISTRYINDEX,&w.parallelThread);
    }
    lua_xmove(L,w.parallelThread,1);
    w.parallelExit=ParallelExit::none;
    int status=lua_resume(w.parallelThread,L,0);
    w.event=std::move(mainEvent);
    w.parallel=false;
    if(status!=LUA_OK && status!=LUA_YIELD) {
        luaL_traceback(L,w.parallelThread,lua_tostring(w.parallelThread,-1),1);
        throw std::runtime_error(lua_tostring(L,-1));
    }
    if(status==LUA_YIELD && w.parallelExit==ParallelExit::none)
        throw std::runtime_error("parallel event cannot wait for this command");
    if(w.parallelExit!=ParallelExit::none) {
        // Discard the suspended Lua invocation before dispatching another event.
        w.parallelThread=nullptr;
        lua_pushnil(L);lua_rawsetp(L,LUA_REGISTRYINDEX,&w.parallelThread);
        return w.parallelExit==ParallelExit::removed && w.transfer.map.empty();
    }
    lua_settop(w.parallelThread,0);
    return w.transfer.map.empty();
}

bool runParallelEvents(lua_State *L, World& w) {
    // Removing a registration during a callback changes the remaining indices this frame.
    for(size_t i=0;i<w.parallelEvents.size();++i) {
        auto it=w.actors.find(w.parallelEvents[i].name);
        if(w.thread && w.event==it->first) continue;
        if(!runParallelPage(L,w,it->first,it->second)) return false;
    }
    // Event.Remove can shorten this list while the current page is running.
    for(size_t index=w.actorOrder.size();index>0 && index<=w.actorOrder.size();--index) {
        auto it=w.actors.find(w.actorOrder[index-1]);
        auto& actor=it->second;
        if(actor.parallelPage || actor.removed || actor.page==-1 || actor.environment==LUA_NOREF) continue;
        if(w.thread && w.event==it->first) continue;
        auto trigger=actor.triggers.find(actor.page);
        if(trigger!=actor.triggers.end() && trigger->second==3) {
            w.startParallel(it->first,actor);
            if(!runParallelPage(L,w,it->first,actor)) return false;
        }
    }
    return true;
}

void updateOverworldScene(lua_State *L,double dt,bool menuHandledInput,bool initializing) {
    auto &w=world(L);
    w.walkTime+=dt;
    if(w.fadeRemaining>0) {
        w.fadeRemaining=std::max(0.,w.fadeRemaining-1);
        function(L,"NewAudio","SetVolume");lua_pushstring(L,w.fadeChannel.c_str());
        lua_pushnumber(L,w.fadeVolume*w.fadeRemaining/w.fadeFrames);lua_call(L,2,0);
        if(!w.fadeRemaining) {
            function(L,"NewAudio","Stop");lua_pushstring(L,w.fadeChannel.c_str());lua_call(L,1,0);
        }
    }
    if(w.cameraMoving) {
        double dx=w.targetCamX-w.camX,dy=w.targetCamY-w.camY;
        double dist=w.straightCamera?std::hypot(dx,dy):std::max(std::abs(dx),std::abs(dy));
        double speed=w.cameraSpeed;
        if(dist<=speed) {w.camX=w.targetCamX;w.camY=w.targetCamY;w.cameraMoving=false;}
        else if(w.straightCamera) {w.camX+=dx*speed/dist;w.camY+=dy*speed/dist;}
        else {w.camX+=std::clamp(dx,-speed,speed);w.camY+=std::clamp(dy,-speed,speed);}
    }
    syncScreenCanvas(L,w);
    releaseFinishedDialog(L,w);
    updateModal(L,w);
    for (auto &entry:w.images) if(!entry.second.removed) updateActor(L,w,entry.second);
    if(!w.imported) return;
    if(!w.transfer.map.empty()) return;
    const bool confirm=!initializing && !menuHandledInput && w.mapBlack==0 && input(L,"Confirm")==1;
    updateActorClip(L,w.avatar);
    for(auto &pair:w.actors) {
        auto &a=pair.second;
        if(a.removed) continue;
        if(!initializing && a.page==-1) {
            removeSceneActor(L,w,pair.first,a);
            continue;
        }
        updateActor(L,w,a);
        updateActorClip(L,a);
    }
    if (initializing || !runParallelEvents(L,w) || menuHandledInput) return;
    syncActorPosition(L,w.avatar);
    const auto player=atActor(w.avatar.box,w.avatar);
    const auto contact=atActor(w.playerContact,w.avatar);
    // BoxCast uses the raw input to calculate reach and a unit vector for the ray.
    const double reach=2*std::hypot(w.avatar.box.horizontal.x*w.lastMove.x,w.avatar.box.vertical.y*w.lastMove.y);
    const double length=std::hypot(w.lastMove.x,w.lastMove.y);
    utpr::ow::Vector look{};
    if(length>0) look={reach*w.lastMove.x/length,reach*w.lastMove.y/length};
    const std::string *automatic=nullptr,*touch=nullptr,*talk=nullptr;
    double nearest=2;
    for(const auto& name:w.actorOrder) {
        auto& a=w.actors.at(name);
        if(a.removed || a.page==-1) continue;
        bool inside=a.hasBox && a.touchTrigger && utpr::ow::cast(contact,{},actorBox(L,a)).has_value();
        // Earlier map exports stored only the event origin.
        double distance=std::hypot(a.x-w.avatar.x,a.y-w.avatar.y);
        if(!a.hasBoxRecord) inside=distance<22;
        bool entered=inside && !a.playerInside;
        a.playerInside=inside;
        auto page=a.triggers.find(a.page);
        if(w.thread || w.modal!=Modal::none || a.environment==LUA_NOREF || a.page<=0 || page==a.triggers.end()) continue;
        if(page->second==2 && !automatic && a.autoPage!=a.page) automatic=&name;
        if(page->second==1 && entered && !touch) touch=&name;
        if(page->second!=0 || !confirm || a.ignoreCollision) continue;
        std::optional<double> hit;
        if(a.hasBox) hit=utpr::ow::cast(player,look,actorBox(L,a));
        else if(!a.hasBoxRecord && distance<60) hit=distance/60;
        if(hit && *hit<nearest) {nearest=*hit; talk=&name;}
    }
    const bool checkPages=!w.thread && w.modal==Modal::none && !automatic;
    const auto* chosen=automatic?automatic:touch?touch:talk;
    if(chosen) {
        auto& actor=w.actors.at(*chosen);
        if(chosen==automatic) actor.autoPage=actor.page;
        w.event=*chosen;
        startPage(L,w,actor.page);
    }
    if(checkPages) {
        for(size_t i=0;i<w.actorOrder.size();) {
            auto it=w.actors.find(w.actorOrder[i]);
            auto& actor=it->second;
            if(actor.page==-1) {
                removeSceneActor(L,w,it->first,actor);
                continue;
            }
            if(actor.page>=0 && !actor.triggers.empty() && !actor.triggers.count(actor.page))
                throw std::runtime_error(w.map+" / "+it->first+": no trigger for event page "+std::to_string(actor.page));
            ++i;
        }
    }
}



Traveler readWorldPlayer(lua_State *L) {
    auto &p=world(L).player;
    Traveler t;
    t.playSeconds=world(L).playSeconds;
    t.level=p.level; t.exp=p.exp; t.gold=p.gold; t.hp=p.hp; t.maxhp=p.maxHP();
    t.defense=p.defense;
    t.name=p.name; t.weapon=p.weapon->name; t.armor=p.armor->name;
    for(const auto *entry:p.bag) t.items.emplace_back(entry->name);
    auto& box=t.box.emplace();
    for(const auto* entry:world(L).box) box.emplace_back(entry->name);
    return t;
}
void writeWorldPlayer(lua_State *L,const Traveler &t) {
    world(L).playSeconds=t.playSeconds;
    auto &p=world(L).player;
    p.changeLevel(std::clamp(t.level,1,99));
    p.exp=t.exp; p.gold=t.gold; p.name=t.name;
    p.defense=t.defense;
    p.maxShift=static_cast<int>(std::clamp(t.maxhp,1.,999.))-p.baseHP();
    p.hp=std::clamp(t.hp,0.,999.);
    auto weapon=item(t.weapon.c_str()),armor=item(t.armor.c_str());
    p.weapon=weapon?weapon:item("Stick"); p.armor=armor?armor:item("Bandage");
    p.bag.clear();
    for(auto &name:t.items) if(auto *spec=item(name.c_str())) {
        if(p.bag.size()==8) break;
        p.bag.push_back(spec);
    }
    if(t.box) {
        auto& box=world(L).box;
        box.clear();
        for(const auto& name:*t.box) if(const auto* spec=item(name.c_str())) box.push_back(spec);
    }
}
void advanceOverworldTime(lua_State* L,double seconds) {world(L).playSeconds+=seconds;}
std::string overworldMapMod(const char *name) {
    std::ifstream f(assetsRoot()/fs::u8path(std::string(name)+".map"));
    std::string keyword,music,mod;
    if(!(f>>keyword>>std::quoted(music)>>std::quoted(mod)) || keyword!="map")
        throw std::runtime_error("cannot read imported overworld map: "+std::string(name));
    return mod;
}
fs::path overworldModRoot(const fs::path& defaults,const std::string& mod) {
    const auto resources=defaults.parent_path();
    const auto relative=fs::path("Mods")/fs::u8path(mod);
    if(resources.filename()=="Resources" && fs::is_directory(resources.parent_path()/relative))
        return resources.parent_path()/relative;
    return resources/relative;
}
bool isParallelOverworldPage(lua_State* L) {
    auto& w=world(L);
    return w.parallel && w.parallelThread==L;
}
int stopOverworldEvent(lua_State *L) {
    if(isParallelOverworldPage(L)) {
        world(L).parallelExit=ParallelExit::sceneChange;
        return lua_yield(L,0);
    }
    return finishMainPage(L);
}
void returnToOverworld(lua_State *L) {
    auto &w=world(L);
    beginSceneFade(L,false);
    const auto map=w.maps.find(w.map);
    setPresenceScene("In the Overworld",map!=w.maps.end() && map->second.saveName?map->second.saveName:w.map,false);
    w.randomBattle=false;
    w.stepsUntilEncounter=GetRandomValue(300,999);
    if(w.thread) endPage(L,w);
    if(!w.imported) { startPage(L,w,0); return; }
    // Battle suspends the loaded map. Its actor scripts are already initialized.
    w.player.name=w.profileName;
    w.event.clear();
}

void beginSceneFade(lua_State* L,bool toBlack) { world(L).mapBlack=toBlack?0.:1.; }
bool advanceSceneFade(lua_State* L,bool toBlack,double elapsed) {
    auto& alpha=world(L).mapBlack;
    alpha=std::clamp(alpha+(toBlack?3.:-3.)*elapsed,0.,1.);
    return alpha==(toBlack?1.:0.);
}
float sceneFadeOpacity(lua_State* L) { return static_cast<float>(world(L).mapBlack); }
void beginShopEntry(lua_State* L) {
    requireRunningPage(L);
    beginSceneFade(L,true);
}
void returnFromShop(lua_State *L,const char *name,double x,double y,int dir) {
    auto &w=world(L);
    if(!w.maps.count(name)) throw std::runtime_error("unknown shop return map: "+std::string(name));
    if(w.thread) endPage(L,w);
    beginSceneFade(L,false);
    function(L,"Misc","ResetCamera"); lua_call(L,0,0);
    w.lastMove={dir==4?-1.:dir==6?1.:0.,dir==2?-1.:dir==8?1.:0.};
    if(w.imported) {
        w.player.name=w.profileName;
        enterMap(L,w,{name,x,y,dir});
    }
    else {
        w.map=name;w.maps.at(name).visited=true;
        w.avatar.dir=dir;w.avatar.moving=false;
        setPosition(L,w.avatar,x,y);
        if(w.npcPresent()) startPage(L,w,0);
    }
}


void recordBattleOrigin(lua_State* L,const std::string& mod) {
    auto& w=world(L);
    recordPlayerPosition(L,w);
    recordOriginMap(w);
    setRealGlobal("ModFolder",mod);
}
void drawCaption(lua_State*,const char*,int,int,int);
namespace {
void writeBag(std::ostream &out,const std::vector<const Item*> &items) {
    out<<items.size();
    for(const auto *entry:items) out<<' '<<std::quoted(entry->name);
    out<<'\n';
}
std::vector<const Item*> readBag(std::istream &in,size_t capacity) {
    size_t n=0;
    if(!(in>>n) || n>capacity) throw std::runtime_error("invalid save inventory length");
    std::vector<const Item*> items;
    for(size_t i=0;i<n;i++) {
        std::string name;in>>std::quoted(name);
        utpr::migrateSavedItemName(name);
        auto *entry=item(name.c_str());
        if(!entry) throw std::runtime_error("unknown saved item: "+name);
        items.push_back(entry);
    }
    return items;
}
struct FieldRange { std::streamoff start=0,end=0; };
bool readSaveHeader(std::istream& in,Transition& to,std::string& header,Traveler& p,FieldRange* nameField=nullptr) {
    std::string signature;
    in>>signature>>std::quoted(to.map)>>to.x>>to.y>>to.dir>>std::quoted(header)
      >>p.level>>p.exp>>p.gold>>p.hp>>p.maxhp>>std::ws;
    if(nameField) nameField->start=in.tellg();
    in>>std::quoted(p.name);
    if(nameField) nameField->end=in.tellg();
    in>>std::quoted(p.weapon)>>std::quoted(p.armor);
    p.defense=utpr::baseDefense(std::clamp(p.level,1,99));
    return in && signature=="UTPR1";
}
SavePreview slotPreview(const MapCatalogue& maps,const std::string& map,const std::string& name,int level,double seconds) {
    auto it=maps.find(map);
    if(it==maps.end() || !it->second.saveName) return {name,map,level,seconds};
    return {name,it->second.saveName,level,seconds,it->second.russianSaveName};
}
double readPlayTime(std::istream& in) {
    double seconds=0;
    if(!(in>>seconds) || !std::isfinite(seconds) || seconds<0 || seconds>1.e12)
        throw std::runtime_error("invalid elapsed time in overworld save");
    return seconds;
}
std::optional<SavePreview> decodePreview(std::istream& in,const MapCatalogue& maps) {
    Transition to;std::string header;Traveler p;
    if(!readSaveHeader(in,to,header,p)) return {};
    readBag(in,8);readBag(in,10);
    std::string tag;
    if(in>>tag && tag=="playtime") p.playSeconds=readPlayTime(in);
    return slotPreview(maps,to.map,p.name,p.level,p.playSeconds);
}
void readSavePreview(lua_State* L,World& w) {
    lua_getglobal(L,"GetAlMightyGlobal");lua_pushstring(L,worldSaveKey(w));
    if(lua_pcall(L,1,1,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    size_t len=0;const char* data=lua_tolstring(L,-1,&len);
    std::istringstream in(data?std::string(data,len):"");lua_pop(L,1);
    w.slot=decodePreview(in,w.maps).value_or(SavePreview{});
}
void save(lua_State *L,World &w,SaveTrigger trigger,const Transition* spawn) {
    if(trigger==SaveTrigger::automatic && currentCampaignDifficulty()==CampaignDifficulty::nightmare) return;
    if(w.slotKind!=World::Slot::ordinary && !epilogueRoom(w.map)) return;
    recordPlayerPosition(L,w);
    std::ostringstream out;
    const double x=spawn?spawn->x:w.avatar.x, y=spawn?spawn->y:w.avatar.y;
    out<<"UTPR1\n"<<std::setprecision(17)<<std::quoted(w.map)<<' '<<x<<' '<<y<<' '
       <<(spawn?spawn->dir:w.avatar.dir)<<' '<<std::quoted(w.avatar.header)<<'\n';
    auto &p=w.player;
    out<<p.level<<' '<<p.exp<<' '<<p.gold<<' '<<p.hp<<' '<<p.maxHP()<<' '<<std::quoted(p.name)
       <<' '<<std::quoted(p.weapon->name)<<' '<<std::quoted(p.armor->name)<<'\n';
    writeBag(out,p.bag);writeBag(out,w.box);
    out<<"playtime "<<w.playSeconds<<'\n';
    if(p.defense!=utpr::baseDefense(p.level)) out<<"defense "<<p.defense<<'\n';
    for(const auto& [key,value]:soundDictionary())
        out<<"sound "<<std::quoted(key)<<' '<<std::quoted(value)<<'\n';
    if(w.avatar.sprite!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.avatar.sprite);
        auto s=mapSpriteState(L,-1);lua_pop(L,1);
        out<<"player-layout "<<s.anchorX<<' '<<s.anchorY<<' '<<s.pivotX<<' '<<s.pivotY<<'\n';
    }
    for(const auto &pair:w.actors) rememberEvent(L,w,pair.first,pair.second);
    for(const auto &pair:w.maps) {
        auto &m=pair.second;
        out<<"map "<<std::quoted(pair.first)<<' '<<std::quoted(m.music)<<' '<<std::quoted(m.mod)
           <<' '<<m.kept<<' '<<m.noRandom<<' '<<m.visited<<'\n';
    }
    for(const auto& [map,events]:w.savedEvents) for(const auto& [name,event]:events) {
        out<<(event.hasProperties?"event ":"page ")<<std::quoted(map)<<' '<<std::quoted(name)<<' '<<event.page;
        if(event.hasProperties) {
            out<<' '<<event.ignoreCollision<<' '<<std::quoted(event.header)<<' '<<event.sprite.has_value();
            if(event.sprite) {
                const auto& s=*event.sprite;
                out<<' '<<std::quoted(s.replacement)<<' '<<s.anchorX<<' '<<s.anchorY<<' '<<s.pivotX<<' '<<s.pivotY;
            }
        }
        out<<'\n';
    }
    pushRealGlobals(L);lua_pushnil(L);
    while(lua_next(L,-2)) {
        size_t len;const char *key=lua_tolstring(L,-2,&len);
        out<<"global "<<std::quoted(std::string(key,len))<<' ';
        switch(lua_type(L,-1)) {
            case LUA_TBOOLEAN:out<<"b "<<bool(lua_toboolean(L,-1));break;
            case LUA_TNUMBER: {
                double value=lua_tonumber(L,-1);
                if(spawn && !std::strcmp(key,"PlayerPosX")) value=x;
                if(spawn && !std::strcmp(key,"PlayerPosY")) value=y;
                out<<"n "<<value;
                break;
            }
            case LUA_TSTRING:{const char *s=lua_tolstring(L,-1,&len);out<<"s "<<std::quoted(std::string(s,len));break;}
            default:throw std::runtime_error("unexpected real global type");
        }
        out<<'\n';lua_pop(L,1);
    }
    lua_pop(L,1);out<<"end\n";
    lua_getglobal(L,"SetAlMightyGlobal");lua_pushstring(L,worldSaveKey(w));
    auto data=out.str();lua_pushlstring(L,data.data(),data.size());
    if(lua_pcall(L,2,0,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    w.slot=slotPreview(w.maps,w.map,p.name,p.level,w.playSeconds);
}
int saveAt(lua_State *L) {
    auto& w=world(L);
    auto& star=actor(L);
    syncActorPosition(L,star);
    try {
        Transition spawn{w.map,star.x,star.y-30,8};
        save(L,w,SaveTrigger::automatic,&spawn);
        return 0;
    } catch(const std::exception& e) {lua_pushstring(L,e.what());}
    return lua_error(L);
}
int saveGame(lua_State *L) {
    bool forced=optionalBool(L,1,false);
    if(!forced) requireRunningPage(L);
    auto &w=world(L);
    if(forced) {
        try {save(L,w);return 0;}
        catch(const std::exception &e) {lua_pushstring(L,e.what());}
        return lua_error(L);
    }
    bool failed=false;
    try {
        if(w.map=="castle_antechamber" || w.map=="last_corridor")
            w.slot=slotPreview(w.maps,w.map,w.player.name,w.player.level,w.playSeconds);
        else readSavePreview(L,w);
    }
    catch(const std::exception& e) {lua_pushstring(L,e.what());failed=true;}
    if(failed) return lua_error(L);
    w.modal=Modal::save;w.cursor=0;w.wait=Wait::modal;
    return lua_yield(L,0);
}
void beginWorldDeath(lua_State* L,std::optional<std::vector<std::string>> pages,const char* track) {
    auto &w=world(L);
    if(w.modal==Modal::death) return;
    recordPlayerPosition(L,w);
    recordOriginMap(w);
    startOverworldDeathScreen(L,w.avatar.x-cameraLeft(w),w.avatar.y+16-cameraBottom(w),std::move(pages),track);
    w.player.hp=w.player.maxHP();
    w.modal=Modal::death;
}
int gameOver(lua_State *L) {
    auto &w=world(L);
    std::optional<std::vector<std::string>> pages;
    if(lua_istable(L,1)) {
        pages.emplace();
        for(size_t i=1;i<=lua_rawlen(L,1);++i) {
            lua_rawgeti(L,1,static_cast<lua_Integer>(i));
            if(!lua_isstring(L,-1)) return luaL_argerror(L,1,"expected a list of strings");
            pages->emplace_back(lua_tostring(L,-1));lua_pop(L,1);
        }
    } else if(!lua_isnoneornil(L,1)) pages.emplace(1,luaL_checkstring(L,1));
    const char *track=luaL_optstring(L,2,"");
    beginWorldDeath(L,std::move(pages),track);
    if(w.thread!=L) return 0;
    w.wait=Wait::modal;
    return lua_yield(L,0);
}
void pushChoicePage(lua_State* L,World& w,const char* questionText) {
    std::string question=questionText;
    std::array<std::vector<std::string>,2> options;
    int rows=2;
    for(int i=0;i<2;++i) {
        lua_rawgeti(L,1,i+1);
        std::string option=lua_tostring(L,-1);
        lua_pop(L,1);
        size_t start=0, end;
        do {
            end=option.find('\n',start);
            options[i].push_back(option.substr(start,end-start));
            start=end+1;
        } while(end!=std::string::npos);
        bool single=options[i].size()==1 && !question.empty();
        if(single) options[i].insert(options[i].begin(),"");
        if(options[i].size()==3) rows=3;
        w.choiceRows[i]=question.empty()?0:single?2:1;
    }
    std::string page="[font:uidialog][mugshot:null]";
    if(!question.empty()) page+="* "+question+"\n";
    for(int row=0;row<rows;++row) {
        if(row) page+='\n';
        for(int col=0;col<2;++col) {
            page+="[charspacing:8] [charspacing:2]";
            if(size_t(row)<options[col].size()) page+=options[col][row];
            if(col==0) page+='\t';
            page+="[charspacing:default]";
        }
    }
    pushOverworldTextConstructor(L,0,false,!question.empty());
    lua_createtable(L,1,0);
    lua_pushlstring(L,page.data(),page.size());lua_rawseti(L,-2,1);
}
int setChoice(lua_State *L) {
    requireRunningPage(L);
    auto &w=world(L);
    luaL_checktype(L,1,LUA_TTABLE);
    luaL_argcheck(L,lua_rawlen(L,1)==2,1,"exactly two choices required");
    if(w.dialogue!=LUA_NOREF) return luaL_error(L,"dialogue is already open");
    for(int i=1;i<=2;++i) {
        lua_rawgeti(L,1,i);
        luaL_argcheck(L,lua_type(L,-1)==LUA_TSTRING,1,"each choice must be a string");
        lua_pop(L,1);
    }
    const char* question=luaL_optstring(L,2,"");
    const bool top=lua_isboolean(L,3)?lua_toboolean(L,3):autoDialogAtTop(w);
    pushChoicePage(L,w,question);
    openOverworldDialog(L,w,top,"none");
    w.choiceReady=false;
    w.cursor=0;w.modal=Modal::choice;w.wait=Wait::modal;
    return lua_yield(L,0);
}
int spawnBox(lua_State *L) {
    requireRunningPage(L);
    auto &w=world(L);
    if(w.player.bag.empty() && w.box.empty()) {
        constexpr const char* words[]={"effort","time","feeling"};
        constexpr const char* russianWords[]={"сил","времени","чувств"};
        int roll=GetRandomValue(0,2);
        lua_settop(L,0);
        lua_pushfstring(L,uiText("You have no items.[w:10]\nYou put a little %s\rinto the box.",
                                 "У тебя нет вещей.[w:10]\nТы вложил в сундук\rнемного %s."),
                        uiText(words[roll],russianWords[roll]));
        return setDialog(L);
    }
    w.modal=Modal::box;w.column=w.cursor=0;w.wait=Wait::modal;
    return lua_yield(L,0);
}
} // namespace

void setWorldTextHealth(lua_State* L,double value) {
    if(value<=0) beginWorldDeath(L,{},"");
    else world(L).player.hp=std::nearbyint(value*100000.)/100000.;
}

SavePreview readTitleSlot() {
    std::istringstream in(readOverworldPayload());
    auto preview=decodePreview(in,baseMapCatalogue());
    if(!preview) throw std::runtime_error("Invalid saved game header");
    return *preview;
}
void restoreLegacyWorldBox(lua_State* L) {
    if(!hasOverworldSave()) return;
    // Older battle checkpoints only recorded the carried items.
    std::istringstream in(readOverworldPayload());
    Transition to; std::string header; Traveler player;
    if(!readSaveHeader(in,to,header,player)) throw std::runtime_error("Invalid saved game header");
    readBag(in,8);
    world(L).box=readBag(in,10);
}
void renameTitleSlot(const std::string& previousName,const std::string& name) {
    editOverworldPayload([&](std::string& payload) {
        std::istringstream in(payload);
        Transition to; std::string header; Traveler player; FieldRange field;
        if(!readSaveHeader(in,to,header,player,&field) || player.name!=previousName)
            throw std::runtime_error("The saved game changed while editing the name");
        std::ostringstream value;
        value<<std::quoted(name);
        payload.replace(static_cast<size_t>(field.start),static_cast<size_t>(field.end-field.start),value.str());
    });
}
void loadOverworldSave(lua_State *L) {
    auto &w=world(L);
    lua_getglobal(L,"GetAlMightyGlobal");lua_pushstring(L,worldSaveKey(w));
    if(lua_pcall(L,1,1,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    if(!lua_isstring(L,-1)) {lua_pop(L,1);throw std::runtime_error("no saved overworld game");}
    size_t len;const char *data=lua_tolstring(L,-1,&len);
    std::istringstream in(std::string(data,len));lua_pop(L,1);
    std::string header;
    Transition to;
    Traveler p;
    bool validHeader=readSaveHeader(in,to,header,p);
    if(!w.imported) loadMapCatalogue(w);
    if(!validHeader || !w.maps.count(to.map) || (w.slotKind!=World::Slot::ordinary && !epilogueRoom(to.map)) ||
       !std::isfinite(to.x) || !std::isfinite(to.y) ||
       !std::isfinite(p.hp) || !std::isfinite(p.maxhp) || p.maxhp<1 || p.maxhp>999)
        throw std::runtime_error("invalid overworld save");
    auto bag=readBag(in,8),box=readBag(in,10);
    for(auto *entry:bag) p.items.emplace_back(entry->name);
    auto maps=w.maps;
    decltype(w.savedEvents) events;
    std::optional<MapSpriteState> playerLayout;
    SoundDictionary sounds;
    std::string key,m,name;
    lua_newtable(L);
    // Earlier saves carry X and Y in the header without the Lua position globals.
    lua_pushnumber(L,to.x); lua_setfield(L,-2,"PlayerPosX");
    lua_pushnumber(L,to.y); lua_setfield(L,-2,"PlayerPosY");
    lua_pushinteger(L,0); lua_setfield(L,-2,"PlayerPosZ");
    while(in>>key) {
        if(key=="end") break;
        if(key=="playtime") {
            p.playSeconds=readPlayTime(in);
        } else if(key=="defense") {
            if(!(in>>p.defense)) throw std::runtime_error("invalid defense in overworld save");
        } else if(key=="sound") {
            std::string alias,target;
            in>>std::quoted(alias)>>std::quoted(target);
            sounds.emplace(std::move(alias),std::move(target));
        } else if(key=="player-layout") {
            auto& s=playerLayout.emplace();
            in>>s.anchorX>>s.anchorY>>s.pivotX>>s.pivotY;
            if(!std::isfinite(s.anchorX) || !std::isfinite(s.anchorY) || !std::isfinite(s.pivotX) || !std::isfinite(s.pivotY))
                throw std::runtime_error("invalid player transform in overworld save");
        } else if(key=="map") {
            in>>std::quoted(m);
            if(!maps.count(m)) throw std::runtime_error("unknown map in save");
            auto &v=maps.at(m);
            in>>std::quoted(v.music)>>std::quoted(v.mod)>>v.kept>>v.noRandom>>v.visited;
            // Older saves recorded the former soundtrack as a per-room override.
            if(v.epilogue && v.mod=="Overwork" && v.music=="SmallShock")
                v.music=w.maps.at(m).music;
        } else if(key=="page" || key=="event") {
            SavedEvent event;
            in>>std::quoted(m)>>std::quoted(name)>>event.page;
            if(key=="event") {
                bool hasSprite=false;
                in>>event.ignoreCollision>>std::quoted(event.header)>>hasSprite;
                event.hasProperties=true;
                if(hasSprite) {
                    auto& s=event.sprite.emplace();
                    in>>std::quoted(s.replacement)>>s.anchorX>>s.anchorY>>s.pivotX>>s.pivotY;
                    if(!std::isfinite(s.anchorX) || !std::isfinite(s.anchorY) || !std::isfinite(s.pivotX) || !std::isfinite(s.pivotY))
                        throw std::runtime_error("invalid event transform in overworld save");
                }
            }
            events[m][name]=std::move(event);
        } else if(key=="global") {
            char type;in>>std::quoted(name)>>type;
            lua_pushlstring(L,name.data(),name.size());
            if(type=='n') {double n=0;in>>n;lua_pushnumber(L,n);}
            else if(type=='b') {bool b=false;in>>b;lua_pushboolean(L,b);}
            else if(type=='s') {std::string s;in>>std::quoted(s);lua_pushlstring(L,s.data(),s.size());}
            else throw std::runtime_error("invalid saved global");
            lua_rawset(L,-3);
        } else throw std::runtime_error("unknown overworld save record");
        if(!in) throw std::runtime_error("corrupt overworld save");
    }
    if(key!="end") throw std::runtime_error("incomplete overworld save");
    if(w.thread) endPage(L,w);
    cleanupScene(L,w);
    resetSceneCamera();
    w.defaults=defaultRoot(L);w.assets=assetsRoot();w.imported=true;w.modal=Modal::none;
    w.maps=std::move(maps);w.savedEvents=std::move(events);w.box=std::move(box);
    w.avatar.header=header;writeWorldPlayer(L,p);
    w.profileName=p.name;
    lua_pushstring(L,to.map.c_str());lua_setfield(L,-2,"PlayerMap");
    restoreRealGlobals(L,-1);lua_pop(L,1);
    restoreSoundDictionary(std::move(sounds));
    enterMap(L,w,to,MapEntry::restore,playerLayout?&*playerLayout:nullptr);
}
void loadAsgoreEpilogue(lua_State* L,bool storeProgress) {
    world(L).slotKind=storeProgress?World::Slot::epilogue:World::Slot::practice;
    loadOverworldSave(L);
}

void updateModal(lua_State *L,World &w) {
    if(w.modal==Modal::none) return;
    const bool yes=input(L,"Confirm")==1,cancel=input(L,"Cancel")==1;
    const bool side=input(L,"Left")==1 || input(L,"Right")==1;
    if(w.modal==Modal::death) return;
    if(w.modal==Modal::box) {
        int count=w.column?10:8;
        const char* sound="menumove";
        if(yes) {
            auto &from=w.column?w.box:w.player.bag;
            auto &to=w.column?w.player.bag:w.box;
            size_t limit=w.column?8:10;
            if(size_t(w.cursor)<from.size() && to.size()<limit) {
                to.push_back(from[w.cursor]);from.erase(from.begin()+w.cursor);
                sound="menuconfirm";
            }
        } else if(input(L,"Up")==1) w.cursor=(w.cursor+count-1)%count;
        else if(input(L,"Down")==1) w.cursor=(w.cursor+1)%count;
        else if(side && w.cursor<8) w.column=1-w.column;
        else if(cancel && !side) w.modal=Modal::none;
        else return;
        playEngineSound("SeparateSound",sound);
        return;
    }
    if(w.modal==Modal::saved) {
        if(yes) w.modal=Modal::none;
        return;
    }
    if(w.modal==Modal::save) {
        if(side) w.cursor=1-w.cursor;
        else if(cancel || (yes && w.cursor==1)) w.modal=Modal::none;
        else if(yes) {
            save(L,w,SaveTrigger::player);
            playEngineSound("OverworldSave","saved");
            w.modal=Modal::saved;
        }
        return;
    }
    if(w.modal!=Modal::choice) return;
    if(w.dialogue==LUA_NOREF) {w.modal=Modal::none;return;}
    if(!w.choiceReady) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,w.dialogue);
        lua_getfield(L,-1,"lineComplete");
        w.choiceReady=lua_toboolean(L,-1);
        lua_pop(L,2);
        if(!w.choiceReady) return;
    }
    if(side) w.cursor=1-w.cursor;
    else if(yes) {
        lua_pushinteger(L,w.cursor);
        if(w.imported) {
            auto &a=w.actors.at(w.event);
            lua_rawgeti(L,LUA_REGISTRYINDEX,a.environment);lua_insert(L,-2);
            lua_setfield(L,-2,"lastChoice");lua_pop(L,1);
        } else lua_setglobal(L,"lastChoice");
        endDialog(L);
        w.modal=Modal::none;
        w.wait=Wait::frames;w.frames=2;
    }
}
void drawModal(lua_State *L,World &w) {
    if(w.modal==Modal::none) return;
    if(w.modal==Modal::box) {
        picture(w,applicationDirectory()/"assets/ItemBox.png",cameraLeft(w),cameraBottom(w),640,480,0,0);
        bool russian=activeSettings().language==Language::Russian;
        if(russian) {
            // The English panel has its headings and footer baked into the sprite.
            DrawRectangle(30,30,580,33,BLACK);
            DrawRectangle(30,405,580,37,BLACK);
            auto centered=[&](const char* text,int center,int y) {
                int width=measureCaptionFont(L,text,0,"uidialoglilspace");
                drawCaptionFont(L,text,center-width/2,y,0,"uidialoglilspace",WHITE);
            };
            centered("ИНВЕНТАРЬ",162,38);
            centered("СУНДУК",452,38);
            centered("Нажми [X], чтобы выйти",316,413);
        }
        for(int col=0;col<2;++col) {
            const auto &items=col?w.box:w.player.bag;
            for(int i=0;i<(col?10:8);++i) {
                const int x=col?384:92,y=70+i*32;
                if(size_t(i)<items.size()) {
                    const auto& entry=*items[i];
                    const char* label=entry.displayName(russian);
                    if(measureCaptionFont(L,label,0,"uidialoglilspace")>(col?240:228))
                        label=entry.menuLabel(russian);
                    drawCaptionFont(L,label,x-12,y+int(battleFontTopInset(L,"uidialoglilspace")),0,"uidialoglilspace",WHITE);
                } else DrawRectangle(x,y+24,190,1,Color{255,0,0,255});
            }
        }
        menuHeart(L,w,w.column?350:58,90+w.cursor*32);
    } else if(w.modal==Modal::save || w.modal==Modal::saved) {
        DrawRectangle(108,119,424,174,WHITE);
        DrawRectangle(115,126,410,160,BLACK);
        bool saved=w.modal==Modal::saved;
        const Color ink=saved?Color{255,255,0,255}:WHITE;
        auto label=[&](const std::string& text,int x,int y) {
            drawCaptionFont(L,text.c_str(),x,y+int(battleFontTopInset(L,"uidialog")),0,
                            "uidialog",ink,2);
        };
        const auto& slot=w.slot;
        const auto time=slot.timeLabel();
        int x=slot.level==0?450:500-measureCaptionFont(L,time.c_str(),0,"uidialog",2);
        label(slot.level==0?uiText("EMPTY","ПУСТО"):slot.name,140,136);
        label("LV"+std::to_string(slot.level),320,136);
        label(time,x,138);
        label(slot.locationLabel(activeSettings().language==Language::Russian),140,176);
        label(saved?uiText("File saved.","Сохранено."):uiText("Save","Сохранить"),170,226);
        if(!saved) {
            label(uiText("Return","Назад"),350,226);
            menuHeart(L,w,w.cursor==0?151:331,245);
        }
    } else if(w.modal==Modal::choice && w.choiceReady) {
        int y=overworldSelectionY(L,w.dialogue,w.choiceRows[w.cursor]);
        menuHeart(L,w,61+303*w.cursor,y);
    }
}

void finishOverworldDeath(lua_State *L) {
    auto& w=world(L);
    lua_getglobal(L,"GetAlMightyGlobal");lua_pushstring(L,worldSaveKey(w));
    if(lua_pcall(L,1,1,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    bool saved=lua_isstring(L,-1);lua_pop(L,1);
    if(saved) loadOverworldSave(L);
    else {
        function(L,"General","TitleScreen");
        if(lua_pcall(L,0,0,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    }
}



namespace {
int menuIndex(int index, int delta, int size) {
    return (index + size + delta) % size;
}
void menuSound(lua_State *L,const char *name) {
    function(L,"Audio","PlaySound");lua_pushstring(L,name);
    if(lua_pcall(L,1,0,0)!=LUA_OK) lua_pop(L,1);
}

void menuDialog(lua_State*,World&,const std::vector<std::string>&);
void useMenuItem(lua_State* L,World &w) {
    auto &p=w.player;
    const Item *entry=p.bag.at(w.itemRow);
    int choices=utpr::itemRollCount(entry->name);
    auto result=utpr::useItem(*entry,p.hp,p.maxHP(),true,choices>1 ? GetRandomValue(0,choices-1) : 0,
                              activeSettings().language==Language::Russian);
    if(entry->weapon || entry->armor) {
        p.equipFromBag(p.bag.begin()+w.itemRow);
    } else if(result.replacement) {
        p.bag[w.itemRow]=result.replacement;
    } else if(std::strcmp(entry->name,"Testing Dog") && std::strcmp(entry->name,"Stick")) {
        p.bag.erase(p.bag.begin()+w.itemRow);
    }
    if(result.newMaxHP) setPlayerMaxHP(p,result.newMaxHP);
    if(result.immediateHP) {
        const double next=p.hp+result.immediateHP;
        if(next<=0) {
            w.menu=PlayerMenu::closed;
            beginWorldDeath(L,{},"");
            return;
        }
        setLivingHP(p,next,false);
    }
    menuDialog(L,w,result.pages);
}

void menuDialog(lua_State* L,World& w,const std::vector<std::string>& pages) {
    pushOverworldTextConstructor(L,0,true);
    lua_createtable(L,static_cast<int>(pages.size()),0);
    for(size_t i=0;i<pages.size();++i) {
        auto page="[font:uidialog]"+utpr::regularMessage(pages[i]);
        lua_pushlstring(L,page.data(),page.size());
        lua_rawseti(L,-2,i+1);
    }
    bool itemMessage=w.menu==PlayerMenu::itemAction;
    openOverworldDialog(L,w,w.menuUpperMessage,"manual",itemMessage?"ItemMessage":"Top");
    w.menu=itemMessage?PlayerMenu::itemMessage:PlayerMenu::message;
}
void menuHeart(lua_State* L,World& w,int x,int y) {
    auto path=(w.defaults.empty()?defaultRoot(L):w.defaults)/"Sprites/ut-heart.png";
    auto& texture=w.textures[path.u8string()];
    if(!texture.id && fs::is_regular_file(path)) texture=loadSpriteTexture(path);
    if(texture.id) DrawTexturePro(texture,{0,0,float(texture.width),float(texture.height)},
                                  {float(x-8),float(y-8),16,16},{0,0},0,Color{255,0,0,255});
    else DrawText(">",x-6,y-8,16,RED);
}
} // namespace

void drawOverworldHeart(lua_State* L,int x,int y) {menuHeart(L,world(L),x,y);}
bool takeRandomOverworldBattle(lua_State *L) {
    auto &w = world(L);
    bool pending = w.randomBattle;
    w.randomBattle = false;
    return pending;
}
bool advanceBattleEntry(lua_State* L,BattleEntry mode,double elapsed) {
    if(mode==BattleEntry::instant) return true;
    auto& w=world(L);
    if(!w.battleEntryTime) {
        const char* channel=w.imported && w.maps.at(w.map).kept?"StaticKeptAudio":"src";
        function(L,"NewAudio","isStopped");lua_pushstring(L,channel);lua_call(L,1,1);
        bool playing=!lua_toboolean(L,-1);lua_pop(L,1);
        if(playing) {
            w.pausedMapMusic=channel;
            function(L,"NewAudio","Pause");lua_pushstring(L,channel);lua_call(L,1,0);
        }
        w.battleEntryTime=mode==BattleEntry::normal?-.5:0.;
        playEngineSound("BattleIntro",mode==BattleEntry::normal?"BeginBattle1":"BeginBattle2");
    }
    double prev=*w.battleEntryTime,next=prev+elapsed;
    for(double beat:{0.,.15,.3}) {
        if(prev<beat && next>=beat) playEngineSound("BattleIntro",beat==.3?"BeginBattle3":"BeginBattle2");
    }
    if(next<1.3) {w.battleEntryTime=next;return false;}
    w.battleEntryTime.reset();
    if(!w.pausedMapMusic.empty()) {
        function(L,"NewAudio","Unpause");lua_pushstring(L,w.pausedMapMusic.c_str());lua_call(L,1,0);
        w.pausedMapMusic.clear();
    }
    return true;
}

bool updatePlayerMenu(lua_State *L, World &w) {
    bool toggle = input(L,"Menu") == 1;
    if (w.menu == PlayerMenu::closed) {
        if (!toggle || w.thread || !w.player.canMove || w.modal != Modal::none ||
            w.dialogue != LUA_NOREF || !w.transfer.map.empty()) return false;
        w.menu = PlayerMenu::main;
        w.menuRow = 0;
        w.menuUpperMessage = autoDialogAtTop(w);
        menuSound(L,"menumove");
        return true;
    }
    if(w.menu==PlayerMenu::message || w.menu==PlayerMenu::itemMessage) {
        releaseFinishedDialog(L,w);
        if(w.dialogue==LUA_NOREF) w.menu=PlayerMenu::closed;
        return true;
    }
    if (toggle) { w.menu = PlayerMenu::closed; return true; }
    bool cancel = input(L,"Cancel") == 1, confirm = input(L,"Confirm") == 1;
    bool up=input(L,"Up")==1, down=input(L,"Down")==1;
    auto &bag = w.player.bag;
    switch (w.menu) {
    case PlayerMenu::main:
        if(up || down) w.menuRow=menuIndex(w.menuRow,up?-1:1,3);
        else if(confirm) {
            menuSound(L,"menuconfirm");
            if(w.menuRow==0 && !bag.empty()) { w.menu=PlayerMenu::items; w.itemRow=0; }
            else if(w.menuRow==1) w.menu=PlayerMenu::stats;
            else if(w.menuRow==2) menuDialog(L,w,{sceneSpellingMode(L)?"NO CELPLHONE ALOLWDE!!!":
                uiText("But you don't have a cellphone... [w:10]yet.","У тебя ещё нет телефона... [w:10]пока.")});
        } else if(cancel) w.menu=PlayerMenu::closed;
        break;
    case PlayerMenu::stats:
        if (confirm || cancel) { menuSound(L,"menuconfirm"); w.menu=PlayerMenu::main; }
        break;
    case PlayerMenu::items:
        if(bag.empty()) w.menu=PlayerMenu::main;
        else if(down || up) {
            w.itemRow=menuIndex(w.itemRow,down?1:-1,static_cast<int>(bag.size()));
            menuSound(L,"menumove");
        } else if(cancel) w.menu=PlayerMenu::main;
        else if(confirm) { menuSound(L,"menuconfirm"); w.menu=PlayerMenu::itemAction; w.actionRow=0; }
        break;
    case PlayerMenu::itemAction: {
        if (bag.empty() || w.itemRow>=static_cast<int>(bag.size())) { w.menu=PlayerMenu::main; break; }
        bool left=input(L,"Left")==1, right=input(L,"Right")==1;
        if(left || right) {
            w.actionRow=menuIndex(w.actionRow,left?-1:1,3);
            menuSound(L,"menumove");
        } else if (cancel) w.menu=PlayerMenu::items;
        else if (confirm) {
            menuSound(L,"menuconfirm");
            const auto* entry=bag[w.itemRow];
            bool russian=activeSettings().language==Language::Russian;
            std::string name=entry->displayName(russian);
            if(w.actionRow==0) useMenuItem(L,w);
            else if(w.actionRow==1) menuDialog(L,w,itemDescriptionPages(L,name,russian?entry->russianDescription:entry->description));
            else {
                bag.erase(bag.begin()+w.itemRow);
                menuDialog(L,w,{sceneSpellingMode(L)?"U DORPED TEH "+name+"!!!!!":
                    russian?"Предмет выброшен: "+name+".":"You dropped the "+name+"."});
            }
        }
        break;
    }
    default: break;
    }
    return true;
}

void drawPlayerMenu(lua_State *L,World &w) {
    if(w.menu==PlayerMenu::closed || w.menu==PlayerMenu::message) return;
    const auto &p=w.player;
    bool spelling=sceneSpellingMode(L);
    bool russian=activeSettings().language==Language::Russian;
    auto panel=[](int x,int y,int w,int h,int inset=6) {
        DrawRectangle(x,y,w,h,WHITE);
        DrawRectangle(x+inset,y+6,w-2*inset,h-12,BLACK);
    };
    auto label=[&](const std::string& text,int x,int y,const char* font="uidialog",Color color=WHITE) {
        int inset=static_cast<int>(battleFontTopInset(L,font)+fontLineSpacing(L,"uidialog")-fontLineSpacing(L,font));
        drawCaptionFont(L,text.c_str(),x,y+inset,0,font,color,std::strcmp(font,"menu")==0?-1:2);
    };
    int infoY=w.menuUpperMessage?322:52;
    panel(32,infoY,200,110);
    label(p.name,46,infoY+6);
    label("LV "+std::to_string(p.level),46,infoY+30,"menu");
    label((spelling?"PH ":"HP ")+std::to_string(static_cast<int>(p.hp))+"/"+std::to_string(p.maxHP()),46,infoY+48,"menu");
    label("G  "+std::to_string(p.gold),46,infoY+66,"menu");
    panel(32,168,200,148);
    const char *choices[]={uiText("ITEM","ВЕЩИ"),uiText("STAT","СТАТУС"),uiText("CELL","ТЕЛ.")};
    constexpr const char *alternateChoices[]={"TEM","TAST","LECL"};
    for (int i=0;i<3;++i) label(spelling?alternateChoices[i]:choices[i],84,186+36*i,"uidialog",
                                 i==0 && p.bag.empty()?Color{128,128,128,255}:WHITE);
    if(w.menu==PlayerMenu::main) menuHeart(L,w,65,205+w.menuRow*36);
    if(w.menu==PlayerMenu::stats) {
        panel(243,52,370,418);
        label("\""+p.name+"\"",271,82);
        label("LV "+std::to_string(p.level),271,142);
        std::ostringstream health;
        health<<"HP "<<p.hp<<"/"<<p.maxHP();
        label(health.str(),271,174);
        label((spelling?"TA ":"AT ")+std::to_string(utpr::baseAttack(p.level)+p.weapon->weapon)+" ("+std::to_string(p.weapon->weapon)+")",271,238);
        label("DF "+std::to_string(p.defense+p.armor->armor)+" ("+std::to_string(p.armor->armor)+")",271,270);
        label((spelling?"EPX: ":"EXP: ")+std::to_string(p.exp),439,238);
        auto next=std::upper_bound(std::begin(thresholds),std::end(thresholds),p.exp);
        label((spelling?"NETX: ":"NEXT: ")+std::to_string(next==std::end(thresholds)?0:*next-p.exp),439,270);
        auto equipmentLabel = [&](const char* prefix, const Item& entry, int y) {
            std::string line = std::string(prefix) + entry.displayName(russian);
            if (measureCaptionFont(L,line.c_str(),0,"uidialog",2) > 332)
                line = std::string(prefix) + entry.menuLabel(russian);
            label(line,271,y);
        };
        equipmentLabel(spelling?"WAEPON: ":uiText("WEAPON: ","ОРУЖИЕ: "),*p.weapon,330);
        equipmentLabel(spelling?"AROMR: ":uiText("ARMOR: ","БРОНЯ: "),*p.armor,362);
        label((spelling?"GLOD: ":"GOLD: ")+std::to_string(p.gold),271,402);
    } else if(w.menu==PlayerMenu::items || w.menu==PlayerMenu::itemAction) {
        DrawRectangle(243,52,345,362,WHITE);
        DrawRectangle(248,58,334,350,BLACK);
        for(size_t i=0;i<p.bag.size();++i) {
            const Item& entry=*p.bag[i];
            const char* name=entry.displayName(russian);
            const char* shorter=russian?entry.russianShortName:entry.shortName;
            if(shorter && measureCaptionFont(L,name,0,"uidialog",2)>288) name=shorter;
            label(name,286,78+int(i)*32);
        }
        if(w.menu==PlayerMenu::items) menuHeart(L,w,272,97+32*w.itemRow);
        const char *actions[]={uiText("USE","ИСП."),uiText("INFO","ИНФО"),uiText("DROP","БРОС.")};
        constexpr const char *alternateActions[]={"SUE","FINO","DORP"};
        constexpr int labelX[]={286,382,496},heartX[]={272,367,481};
        for(int i=0;i<3;++i) label(spelling?alternateActions[i]:actions[i],labelX[i],358);
        if(w.menu==PlayerMenu::itemAction) menuHeart(L,w,heartX[w.actionRow],377);
    }
}
