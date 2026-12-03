#include "script.hpp"
#include "platform.hpp"
#include "input.hpp"
#include "battle.hpp"
#include "encounter.hpp"
#include "shop.hpp"
#include "travel.hpp"
#include "ui.hpp"
#include "shaders.hpp"
#include "launcher.hpp"
#include "settings.hpp"
#include "profile.hpp"
#include "presence.hpp"
#include <cstdlib>
#include "death.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <charconv>
#include <fstream>
#include <iostream>
#include <iterator>
#include <limits>
#include <memory>
#include <stdexcept>
#include <string_view>
#include <algorithm>
#include <random>
#include <vector>

namespace fs = std::filesystem;
namespace {
#ifdef _WIN32
// raylib passes UTF-8 paths to this callback, including names from Lua.
unsigned char* loadResourceBytes(const char* filename,int* size) {
    *size=0;
    try {
        std::ifstream file(fs::u8path(filename),std::ios::binary | std::ios::ate);
        if(!file) return nullptr;
        const auto length=file.tellg();
        if(length<=0 || length>std::numeric_limits<int>::max()) return nullptr;
        const int count=static_cast<int>(length);
        auto* bytes=static_cast<unsigned char*>(MemAlloc(count));
        if(!bytes) return nullptr;
        file.seekg(0);
        if(!file.read(reinterpret_cast<char*>(bytes),count)) {MemFree(bytes);return nullptr;}
        *size=count;
        return bytes;
    } catch(const std::exception&) {return nullptr;}
}
#endif
struct Options {
    bool battle = true, encounter = false, map = false, shop = false, resume=false;
    bool window = false, launcher=false, instantBattleEntry=false;
    int frames = -1;
    fs::path script, mod, defaults;
    std::string selectedWave;
    std::string practicePhase;
    bool invincible=false;
    bool resumeBattle=false, debugBattle=false, castleBattle=false;
    std::optional<int> practiceTier;
    std::optional<std::string> playerName;
};

Options parse(int argc, char** argv) {
    const auto& exeDir=applicationDirectory();
    auto packagedGame=exeDir;
    while(packagedGame!=packagedGame.root_path() &&
          !(fs::is_directory(packagedGame/"Mods/Overwork/Lua") &&
            fs::is_directory(packagedGame/"Resources/Default")))
        packagedGame=packagedGame.parent_path();
    const bool packaged=packagedGame!=packagedGame.root_path();
    if (argc==1 || (argc==2 && std::string_view(argv[1])=="--menu")) {
        if(packaged) {
            Options opt;
            opt.launcher=true;opt.window=true;
            opt.mod=packagedGame/"Mods/Overwork";
            opt.defaults=packagedGame/"Resources/Default";
            return opt;
        }
        auto dir=exeDir;
        while(dir!=dir.root_path()) {
            if(fs::is_directory(dir/"Lua/Encounters")) {
                Options opt;
                opt.launcher=true; opt.window=true;
                opt.mod=dir; opt.defaults=dir.parent_path().parent_path()/"Default";
                return opt;
            }
            dir=dir.parent_path();
        }
    }
    if (argc < 3)
        throw std::runtime_error("usage: UTPRmaster battle|encounter|overworld|shop SCRIPT_OR_MAP [--window] [--frames N] [--mod DIR] [--default DIR]");
    Options opts;
    std::string_view mode(argv[1]);
    opts.encounter = mode == "encounter";
    opts.shop = mode == "shop";
    opts.battle = opts.encounter || mode == "battle";
    if (!opts.battle && !opts.shop && mode != "overworld") throw std::runtime_error("unknown mode");
    opts.script = fs::absolute(fs::u8path(argv[2]));
    opts.map = mode=="overworld" && !opts.script.has_extension();
    opts.resume = mode=="overworld" && std::string_view(argv[2])=="--continue";
    for (int i = 3; i < argc; i++) {
        std::string_view arg(argv[i]);
        if (arg == "--window") opts.window = true;
        else if (arg == "--attack-tier" && opts.encounter && i+1<argc) {
            std::string_view tier(argv[++i]);
            if(tier.size()!=1 || tier[0]<'1' || tier[0]>'5') throw std::runtime_error("--attack-tier must be 1 through 5");
            opts.practiceTier=tier[0]-'0';
        }
        else if (arg == "--attack" && opts.encounter && i+1<argc) opts.selectedWave=argv[++i];
        else if (arg == "--phase" && opts.encounter && i+1<argc) {
            opts.practicePhase=argv[++i];
            if(opts.practicePhase!="1" && opts.practicePhase!="1.5" && opts.practicePhase!="2")
                throw std::runtime_error("--phase must be 1, 1.5 or 2");
            opts.debugBattle=true;
        } else if (arg == "--invincible" && opts.battle) opts.invincible=true;
        else if (arg == "--frames" && i+1 < argc) {
            std::string_view count(argv[++i]);
            auto result = std::from_chars(count.data(), count.data()+count.size(), opts.frames);
            if (result.ec != std::errc() || result.ptr != count.data()+count.size() || opts.frames < 0)
                throw std::runtime_error("expected non-negative frame count");
        } else if (arg == "--mod" && i+1 < argc) opts.mod = fs::absolute(fs::u8path(argv[++i]));
        else if (arg == "--default" && i+1 < argc) opts.defaults = fs::absolute(fs::u8path(argv[++i]));
        else throw std::runtime_error("invalid option: " + std::string(arg));
    }
    if (opts.frames < 0 && !opts.window) opts.frames = 600;
    bool inferMod=opts.mod.empty();
    if (inferMod) {
        auto dir = opts.script.parent_path();
        while (dir != dir.root_path() && !fs::is_directory(dir/"Lua")) dir = dir.parent_path();
        if(fs::is_directory(dir/"Lua")) opts.mod=dir;
        else opts.mod=packaged?packagedGame/"Mods/Overwork":opts.script.parent_path();
    }
    if(opts.practiceTier && opts.selectedWave.empty()) throw std::runtime_error("--attack-tier requires --attack");
    if(!opts.practicePhase.empty() && !opts.selectedWave.empty()) throw std::runtime_error("choose either --phase or --attack");
    if (opts.defaults.empty()) {
        const auto root=opts.mod.parent_path().parent_path();
        if(fs::is_directory(root/"Resources/Default")) opts.defaults=root/"Resources/Default";
        else if(packaged && !fs::is_directory(root/"Default")) opts.defaults=packagedGame/"Resources/Default";
        else opts.defaults=root/"Default";
    }
    if(inferMod && opts.map && !opts.resume) {
        const auto mod=overworldMapMod(opts.script.filename().u8string().c_str());
        if(!mod.empty()) opts.mod=overworldModRoot(opts.defaults,mod);
    }
    return opts;
}

void setString(lua_State* L, const char* key, const std::string& value) {
    lua_pushlstring(L, value.data(), value.size());
    lua_setglobal(L, key);
}

int trace(lua_State* L) {
    const char* reason = lua_tostring(L, 1);
    luaL_traceback(L, L, reason ? reason : "Lua error", 1);
    return 1;
}

void call(lua_State* L) {
    int index = lua_gettop(L);
    lua_pushcfunction(L, trace);
    lua_insert(L, index);
    if (lua_pcall(L, 0, 0, index) != LUA_OK) throw std::runtime_error(lua_tostring(L, -1));
    lua_remove(L, index);
}

void optionalCallback(lua_State* L, const char* name) {
    lua_getglobal(L, name);
    if (lua_isnil(L, -1)) lua_pop(L, 1);
    else call(L);
}

char endRequested;
int endWave(lua_State* L) {
    lua_pushboolean(L, true);
    lua_rawsetp(L, LUA_REGISTRYINDEX, &endRequested);
    return 0;
}

void loadScript(lua_State* L,const fs::path& path) {
    std::ifstream file(path,std::ios::binary);
    if (!file) throw std::runtime_error("cannot open " + path.u8string());
    std::string source{std::istreambuf_iterator<char>(file),{}};
    if (source.compare(0,3,"\xef\xbb\xbf") == 0) source.erase(0,3);
    normalizeNotEqual(source);
    if (luaL_loadbufferx(L,source.data(),source.size(),("@"+path.u8string()).c_str(),"t") != LUA_OK)
        throw std::runtime_error(lua_tostring(L,-1));
    call(L);
}

bool listsAttack(lua_State* L,const char* list,const std::string& name) {
    lua_getglobal(L,list);
    bool found=false;
    if(lua_istable(L,-1)) {
        const auto count=lua_rawlen(L,-1);
        for(size_t i=1;i<=count && !found;++i) {
            lua_geti(L,-1,i);
            found=lua_isstring(L,-1) && name==lua_tostring(L,-1);
            lua_pop(L,1);
        }
    }
    lua_pop(L,1);
    return found;
}

struct Trip {
    bool pending=false, shop=false, noFlee=false;
    std::string name;
    BattleEntry entry=BattleEntry::normal;
    bool instantShop=false;
};
int requestTrip(lua_State* L) {
    auto* trip=static_cast<Trip*>(lua_touserdata(L,lua_upvalueindex(1)));
    bool shop=lua_toboolean(L,lua_upvalueindex(2));
    const char* name=shop?luaL_checkstring(L,1):luaL_optstring(L,1,"");
    if(!lua_isyieldable(L)) return luaL_error(L,"scene changes require an active event page");
    if(shop) {
        if(isParallelOverworldPage(L)) return luaL_error(L,"shops cannot be entered from a parallel event");
        if(!lua_isnoneornil(L,2)) luaL_checktype(L,2,LUA_TBOOLEAN);
        beginShopEntry(L);
        trip->instantShop=lua_toboolean(L,2);
    } else {
        std::string_view mode=TextToLower(luaL_optstring(L,2,"normal"));
        if(mode=="normal") trip->entry=BattleEntry::normal;
        else if(mode=="fast") trip->entry=BattleEntry::fast;
        else if(mode=="instant") trip->entry=BattleEntry::instant;
        else return luaL_argerror(L,2,"expected normal, fast or instant");
    }
    trip->name=name; trip->shop=shop; trip->noFlee=!shop && lua_toboolean(L,3); trip->pending=true;
    return stopOverworldEvent(L);
}
fs::path sceneFile(const fs::path& mod,const Trip& trip) {
    auto folder=mod/"Lua"/(trip.shop?"Shops":"Encounters");
    if(trip.name.empty() && !trip.shop) {
        std::vector<fs::path> choices;
        for(auto& entry:fs::directory_iterator(folder))
            if(entry.is_regular_file() && entry.path().extension()==".lua" && entry.path().filename().u8string().front()!='#')
                choices.push_back(entry.path());
        if(choices.empty()) throw std::runtime_error("no encounters in "+folder.u8string());
        std::mt19937 rng(std::random_device{}());
        return choices[std::uniform_int_distribution<size_t>(0,choices.size()-1)(rng)];
    }
    auto name=fs::u8path(trip.name);
    if(name.has_root_path() || std::find(name.begin(),name.end(),"..")!=name.end())
        throw std::runtime_error("invalid script name");
    if(!trip.shop && name.extension()==".lua") return folder/name;
    return folder/(name.u8string()+".lua");
}
enum class Navigation { playing, title, restoreSave, quit };
int goToTitle(lua_State* L) {
    *static_cast<Navigation*>(lua_touserdata(L,lua_upvalueindex(1)))=Navigation::title;
    return lua_isyieldable(L)?stopOverworldEvent(L):0;
}
int run(const Options& opt, Navigation& nav, Traveler* traveler=nullptr,ShopReturn* destination=nullptr) {
    Trip trip;
    std::unique_ptr<lua_State, decltype(&lua_close)> state(luaL_newstate(), lua_close);
    if (!state) throw std::bad_alloc();
    lua_State* L = state.get();
    openModLibraries(L,opt.mod,opt.defaults);
    setString(L,"UTPRModRoot", opt.mod.u8string());
    lua_pushboolean(L,opt.resumeBattle); lua_setglobal(L,"resumeAsgoreCheckpoint");
    lua_pushboolean(L,opt.castleBattle); lua_setglobal(L,"fromCastleAudience");
    lua_pushboolean(L,opt.debugBattle); lua_setglobal(L,"debugBattle");
    if(!opt.practicePhase.empty()) setString(L,"practicePhase",opt.practicePhase);
    setString(L,"UTPRDefaultRoot", opt.defaults.u8string());
    setString(L,"UTPREncounterName",opt.script.stem().u8string());
    registerPlatform(L, opt.battle && !opt.encounter);
    registerDisplay(L,!opt.battle,opt.shop);
    registerShaders(L);
    registerFiles(L,opt.mod);
    registerPersistentGlobals(L);
    registerDiscord(L);
    if(opt.battle) setPresenceScene("Playing Mod: "+opt.mod.filename().u8string(),opt.script.stem().u8string(),true);
    else if(!opt.shop) setPresenceScene("In the Overworld","",false);
    registerAudio(L,opt.mod,opt.defaults,opt.window);
    if (opt.battle) {
        registerBattle(L,opt.invincible);
        registerDialogue(L);
        registerBattleUI(L);
        if(traveler) enterWithPlayer(L,*traveler);
        if(opt.encounter) prepareEncounter(L);
        else { lua_register(L,"EndWave",endWave); beginBattleWave(L,155,130); }
    } else {
        registerOverworldSprites(L,opt.shop);
        registerOverworld(L);
        registerDialogue(L);
        if(traveler) writeWorldPlayer(L,*traveler);
        if(opt.shop) prepareShop(L);
        else {
            lua_getglobal(L,"General");
            lua_pushlightuserdata(L,&nav); lua_pushcclosure(L,goToTitle,1);
            lua_setfield(L,-2,"TitleScreen");
            for(bool shop:{false,true}) {
                lua_pushlightuserdata(L,&trip); lua_pushboolean(L,shop); lua_pushcclosure(L,requestTrip,2);
                lua_setfield(L,-2,shop?"EnterShop":"SetBattle");
            }
            lua_pop(L,1);
            if(!opt.map) prepareOverworldEvent(L,opt.script.stem().u8string().c_str());
        }
    }
    if(opt.resume) loadOverworldSave(L);
    else if(opt.map) startOverworldMap(L,opt.script.filename().u8string().c_str(),opt.playerName);
    else {
        loadScript(L,opt.script);
        if(opt.encounter) {
            if(!opt.selectedWave.empty()) {
                if(!listsAttack(L,"possible_attacks",opt.selectedWave) && !listsAttack(L,"practice_attacks",opt.selectedWave))
                    throw std::runtime_error("Attack not listed by encounter: "+opt.selectedWave);
                if(opt.practiceTier) {
                    lua_pushinteger(L,*opt.practiceTier); lua_setglobal(L,"practiceTier");
                }
                lua_createtable(L,1,0); lua_pushstring(L,opt.selectedWave.c_str()); lua_seti(L,-2,1); lua_setglobal(L,"possible_attacks");
            }
            startEncounter(L);
            if(!opt.selectedWave.empty()) {
                lua_getglobal(L,"State"); lua_pushliteral(L,"ENEMYDIALOGUE");
                if(lua_pcall(L,1,0,0)!=LUA_OK)throw std::runtime_error(lua_tostring(L,-1));
            }
        }
        else if(opt.shop) {
            startShop(L);
            if(opt.window) showScene(L,opt.mod,opt.defaults,false,false,true);
        }
        else if(!opt.battle) startOverworldEvent(L);
    }

    if(opt.instantBattleEntry) playEngineSound("BattleIntro","BeginBattle3");
    int frames = 0;
    while ((opt.frames < 0 || frames < opt.frames) && nav==Navigation::playing && !displayClosed()) {
        tickDiscord(activeSettings().discordVisibility);
        if(opt.window && WindowShouldClose()) { nav=Navigation::quit;break; }
        if(opt.window && IsKeyPressed(KEY_ESCAPE)) {
            auto restore=suspendAudio();
            auto resumeClock=suspendClock();
            auto choice=showPause(opt.mod,opt.defaults);
            restore(); resumeClock();
            if(refreshSpellingMode(L) && opt.battle) updateBattleSpelling(L);
            lua_pushboolean(L,activeSettings().safeMode);lua_setglobal(L,"safe");
            if(choice!=PauseChoice::resume) nav=choice==PauseChoice::title?Navigation::title:Navigation::quit;
            continue;
        }
        if(opt.encounter && encounterDone(L)) break;
        if(opt.shop && shopDone(L)) break;
        if(trip.pending) {
            double elapsed=opt.window?GetFrameTime():1./60.;
            bool ready=trip.shop ? trip.instantShop || advanceSceneFade(L,true,elapsed)
                                 : advanceBattleEntry(L,trip.entry,elapsed);
            if(!ready) {
                advanceOverworldTime(L,elapsed);advanceClock(L,elapsed);advanceAudio(elapsed);
                finishDisplayFrame();
                if(opt.window) showScene(L,opt.mod,opt.defaults,false,false,false);
                ++frames;
                continue;
            }
            trip.pending=false;
            Options next=opt;
            if(opt.map) {
                lua_getglobal(L,"Map"); lua_getfield(L,-1,"GetModToLoad"); lua_remove(L,-2);
                if(lua_pcall(L,0,1,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
                if(const char* mod=lua_tostring(L,-1); mod && *mod) next.mod=overworldModRoot(opt.defaults,mod);
                lua_pop(L,1);
            }
            next.script=sceneFile(next.mod,trip);
            next.castleBattle=opt.map && !trip.shop && next.mod.filename()=="Overwork" &&
                             next.script.filename()=="Encounter Asgore.lua";
            if(!trip.shop) {
                recordBattleOrigin(L,next.mod.filename().u8string());
                if(trip.noFlee) setRealGlobal("ForceNoFlee",true);
            }
            next.map=false; next.resume=false; next.shop=trip.shop; next.encounter=next.battle=!trip.shop;
            next.instantBattleEntry=!trip.shop && trip.entry==BattleEntry::instant;
            next.frames=opt.frames<0?-1:opt.frames-frames;
            auto player=readWorldPlayer(L);
            auto clock=suspendClock(),display=suspendDisplay(),audio=suspendAudio(trip.shop?AudioTransition::shop:AudioTransition::battle);
            releaseTextures();
            ShopReturn exit;
            frames+=run(next,nav,&player,&exit);
            releaseTextures();
            audio(); display(); clock();
            lua_getglobal(L,"UTPRModRoot");
            registerFiles(L,fs::u8path(lua_tostring(L,-1)));
            lua_pop(L,1);
            if(next.castleBattle && nav==Navigation::playing && (opt.frames<0 || frames<opt.frames))
                nav=Navigation::title;
            if(nav==Navigation::restoreSave) {
                nav=Navigation::playing;
                loadOverworldSave(L);
                continue;
            }
            writeWorldPlayer(L,player);
            if((opt.frames>=0 && frames>=opt.frames) || displayClosed() || nav!=Navigation::playing) break;
            if(!exit.map.empty()) returnFromShop(L,exit.map.c_str(),exit.x,exit.y,exit.direction);
            else returnToOverworld(L);
            continue;
        }
        if (opt.battle && !opt.encounter) {
            lua_rawgetp(L,LUA_REGISTRYINDEX,&endRequested);
            bool ended = lua_toboolean(L,-1);
            lua_pop(L,1);
            if (ended) break;
        }
        double elapsed = opt.window ? GetFrameTime() : 1.0/60.0;
        if(!opt.battle) advanceOverworldTime(L,elapsed);
        else if(traveler) traveler->playSeconds+=elapsed;
        double dt = advanceClock(L, elapsed);
        advanceAudio(elapsed);
        updateInput(L,opt.window);
        if((opt.encounter || opt.shop) && deathScreenActive(L)) {
            if(opt.encounter) stepEncounter(L,0);
            if(stepDeathScreen(L,dt) && !finishBattleRevival(L))
                nav=traveler && !opt.castleBattle && hasOverworldSave()?Navigation::restoreSave:Navigation::title;
            finishDisplayFrame();
            if(opt.window)showScene(L,opt.mod,opt.defaults,opt.battle,opt.encounter,opt.shop);
            ++frames;
            continue;
        }
        if(opt.encounter) advanceRevivalFade(L,dt);
        stepBattle(L,dt);
        if(!deathScreenActive(L))stepDialogue(L,dt);
        if(opt.encounter) stepEncounter(L,dt);
        else if(opt.battle) optionalCallback(L,"Update");
        else if(opt.shop) {
            if(!deathScreenActive(L)) stepShop(L,dt);
        }
        else {
            stepOverworld(L,dt);
            if(!trip.pending && takeRandomOverworldBattle(L)) { trip={true,false,false,{}}; }
        }
        if(opt.battle) stepBattleUI(L,dt,opt.encounter && encounterPaused(L));
        finishDisplayFrame();
        if (opt.window && !(trip.pending && trip.shop && trip.instantShop))
            showScene(L,opt.mod,opt.defaults,opt.battle,opt.encounter,opt.shop);
        ++frames;
    }
    if (opt.battle && !opt.encounter && nav==Navigation::playing) {
        optionalCallback(L,"EndingWave");
        removeWaveProjectiles(L);
    }
    if(displayClosed() && opt.window) nav=Navigation::quit;
    std::cout << opt.script.filename().u8string() << " | " << frames << " frames\n";
    if(traveler) {
        if(opt.battle) leaveWithPlayer(L,*traveler);
        else *traveler=readWorldPlayer(L);
    }
    if(opt.shop && destination && shopDone(L)) *destination=shopDestination(L);
    return frames;
}
}

int application(int argc, char** argv) {
    SetTraceLogLevel(LOG_WARNING);
#ifdef _WIN32
    SetLoadFileDataCallback(loadResourceBytes);
#endif
    int status = 0;
    try {
        auto options = parse(argc,argv);
        if (options.window) {
            openDiscord(std::getenv("UTPR_DISCORD_APP_ID"));
            utpr::input::configureJoysticks();
            InitWindow(640,480,"UTPRmaster");
            if (!IsWindowReady()) throw std::runtime_error("cannot create game window");
            SetTargetFPS(60);
            SetExitKey(KEY_NULL);
        }
        applySettings(loadSettings());
        Navigation nav=Navigation::playing;
        bool menu=options.launcher;
        std::string error;
        while(true) {
            Options scene=options;
            if(menu) {
                applySettings(activeSettings());
                SetWindowTitle("UTPRmaster");
                auto choice=showLauncher(options.mod,options.defaults,error);
                if(choice.action==LaunchAction::quit)break;
                scene=Options{};
                scene.window=true; scene.mod=options.mod; scene.defaults=options.defaults;
                scene.resumeBattle=choice.action==LaunchAction::resumeBattle;
                scene.debugBattle=choice.action==LaunchAction::debugBattle;
                scene.battle=scene.encounter=choice.action==LaunchAction::battle || scene.resumeBattle || scene.debugBattle;
                scene.map=!scene.battle; scene.resume=choice.action==LaunchAction::resume;
                scene.script=scene.battle?choice.encounter:fs::path(choice.action==LaunchAction::castle?"last_corridor":"test2");
                scene.selectedWave=choice.wave;
                scene.practicePhase=choice.phase;
                scene.invincible=choice.invincible;
                if(!choice.wave.empty()) scene.practiceTier=choice.practiceTier;
                if(choice.action==LaunchAction::world) scene.playerName=choice.playerName;
                if(scene.battle)scene.mod=scene.script.parent_path().parent_path().parent_path();
                error.clear();
            }
            nav=Navigation::playing;
            try {
                if(menu && scene.map && !scene.resume)
                    scene.mod=overworldModRoot(scene.defaults,overworldMapMod(scene.script.u8string().c_str()));
                run(scene,nav);
            } catch(const std::exception& ex) {
                if(!menu)throw;
                error=ex.what();
                std::cerr<<error<<'\n';
            }
            closeAudio();
            if(scene.window)releaseTextures();
            if(nav==Navigation::quit || !scene.window || (!menu && nav!=Navigation::title))break;
            menu=true;
        }
    } catch (const std::exception& ex) {
        std::cerr << ex.what() << '\n';
        status = 1;
    }
    closeAudio();
    closeDiscord();
    if (IsWindowReady()) { releaseTextures(); CloseWindow(); }
    return status;
}
#ifdef _WIN32
int wmain(int argc,wchar_t** argv) {
    std::vector<std::string> strings;
    strings.reserve(argc);
    for(int i=0;i<argc;++i) strings.push_back(fs::path(argv[i]).u8string());
    std::vector<char*> arguments;
    for(auto& s:strings) arguments.push_back(s.data());
    return application(argc,arguments.data());
}
#else
int main(int argc,char** argv) { return application(argc,argv); }
#endif
