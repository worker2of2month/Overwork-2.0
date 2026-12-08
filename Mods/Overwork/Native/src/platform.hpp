#pragma once
#include <filesystem>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <utility>
struct lua_State;
const std::filesystem::path& applicationDirectory();
void registerPlatform(lua_State*, bool wave);
void updateInput(lua_State*, bool window);
int inputState(lua_State*,const char* name);
// The Cancel state that slows the heart in a fight: X alone. Shift, also part of
// Cancel, is the SOULs' action there (Libraries/SoulAction.lua). With neither key
// physically down this is Input.Cancel, so scripts and replays can still set it.
int slowWalkState(lua_State*);
double advanceClock(lua_State*, double elapsed);
std::function<void()> suspendClock();
std::function<void()> suspendDisplay();
enum class AudioTransition { pause, battle, shop };
std::function<void()> suspendAudio(AudioTransition transition=AudioTransition::pause);
std::function<void()> stopMusicForRevival();
void showScene(lua_State*, const std::filesystem::path& mod, const std::filesystem::path& defaults,bool battle,bool encounter,bool shop);
void resetWaveClock(bool active);
double waveElapsedSeconds();
void registerDialogue(lua_State*);
void stepDialogue(lua_State*,double);
struct SceneLayer;
void drawDialogueLayer(lua_State*,const SceneLayer&);
void registerDisplay(lua_State*,bool overworld,bool shop);
std::pair<double,double> overworldCameraPosition(lua_State*);
void moveOverworldCamera(lua_State*,double dx,double dy);
void resetOverworldCamera(lua_State*);
bool displayClosed();
double battleViewTop();
void fillBattleViewAbove(double y);
void beginView();
void beginDisplayFrame();
void finishDisplayFrame();
std::pair<double,double> resetSceneCamera();
void endView(lua_State*);
int logicalMouseX();
int logicalMouseY();
int absoluteMouseX();
int absoluteMouseY();
bool mouseInGameView();
void registerFiles(lua_State*,const std::filesystem::path&);
void registerPersistentGlobals(lua_State*);
void changeModRoot(lua_State*,const std::filesystem::path&);
void changeAudioMod(const std::filesystem::path&);
void openModLibraries(lua_State*,const std::filesystem::path&,const std::filesystem::path&);
void setScriptRoots(lua_State*,const std::filesystem::path&,const std::filesystem::path&);
void releaseTextures();
void registerAudio(lua_State*, const std::filesystem::path& mod, const std::filesystem::path& defaults, bool audible);
void advanceAudio(double elapsed);
void renderAudioFrames(void* destination,unsigned frames);
using SoundDictionary=std::map<std::string,std::string>;
const SoundDictionary& soundDictionary();
void restoreSoundDictionary(SoundDictionary saved);
void playEngineSound(const char* channelBase,const char* sound,bool restart=false);
void playGameOverSound(const char* sound);
void playGameOverMusic(const std::string& name,double volume);
void fadeGameOverMusic(double volume);
void stopGameOverAudio();
void enterMapMusic(bool kept,const std::string& track);
void closeAudio();
void registerOverworld(lua_State*);
void prepareOverworldEvent(lua_State*, const char*);
void startOverworldEvent(lua_State*);
void startOverworldMap(lua_State*,const char*,const std::optional<std::string>& newPlayerName);
void drawOverworld(lua_State*);
void drawMapSprite(lua_State*,int spriteIndex,double cameraLeft,double cameraBottom);
void drawOverworldOverlay(lua_State*);
void drawOverworldHeart(lua_State*,int x,int y);
void stepOverworld(lua_State*, double);
