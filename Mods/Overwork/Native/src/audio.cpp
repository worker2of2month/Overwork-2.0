#include "platform.hpp"
#include "settings.hpp"
#include "script.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <algorithm>
#include <cmath>
#include <cstring>
#include <map>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>

namespace fs = std::filesystem;
namespace {
constexpr unsigned rate = 44100;
struct Clip {
    Wave wave{};
    ~Clip() { if (wave.data) UnloadWave(wave); }
};
enum class Playback { stopped, playing, paused };
struct Channel {
    std::shared_ptr<Clip> clip;
    std::string name, prefix;
    double frame = 0, pitch = 1, volume = .75;
    AudioCategory category = AudioCategory::sound;
    bool loop = false;
    Playback state = Playback::stopped;
    void stop() { state = Playback::stopped; frame = 0; }
};
std::map<std::string,Channel> channels;
std::vector<Channel> effects;
Channel gameOverMusic;
SoundDictionary aliases;
std::map<fs::path,std::weak_ptr<Clip>> clips;
fs::path modRoot, defaultRoot;
AudioStream stream{};
std::mutex mixer;
bool audible = false;
double fractionalFrames = 0;

std::string lowerKey(std::string s) {
    for(char& c:s) if(c>='A' && c<='Z') c=char(c+('a'-'A'));
    return s;
}
std::string soundName(const std::string& name) {
    auto found=aliases.find(lowerKey(name));
    return found==aliases.end()?name:found->second;
}

fs::path relativeAsset(const char* folder,const std::string& name) {
    std::string relative=name;
    std::replace(relative.begin(),relative.end(),'\\','/');
    relative.erase(0,relative.find_first_not_of('/'));
    const auto prefix=lowerKey(std::string(folder)+"/");
    if(lowerKey(relative).compare(0,prefix.size(),prefix)==0) relative.erase(0,prefix.size());
    const auto asset=fs::u8path(relative).lexically_normal();
    if(asset.has_root_path() || std::find(asset.begin(),asset.end(),"..")!=asset.end())
        throw std::runtime_error("invalid audio path: "+name);
    return asset;
}
bool audioExtension(const fs::path& asset) {
    const auto extension=lowerKey(asset.extension().u8string());
    return extension==".wav" || extension==".ogg";
}
std::string musicKey(const std::string& name) {
    auto asset=relativeAsset("Audio",name);
    if(audioExtension(asset)) asset.replace_extension();
    return lowerKey(asset.generic_u8string());
}
std::shared_ptr<Clip> load(const char* folder,const std::string& name,bool required=true) {
    const auto asset=relativeAsset(folder,name);
    const bool explicitExtension=audioExtension(asset);
    constexpr const char* extensions[]={".ogg",".wav"};
    for (int i=0;i<(explicitExtension?1:2);++i) {
        for (const auto* root : {&modRoot,&defaultRoot}) {
            auto path = *root/folder/asset;
            if(!explicitExtension) path+=extensions[i];
            if (!fs::is_regular_file(path)) continue;
            auto cached = clips[path].lock();
            if (cached) return cached;
            auto clip = std::make_shared<Clip>();
            clip->wave = LoadWave(path.u8string().c_str());
            if (!IsWaveValid(clip->wave)) throw std::runtime_error("cannot decode audio: "+path.u8string());
            WaveFormat(&clip->wave,rate,32,2);
            if (clip->wave.channels!=2 || clip->wave.sampleSize!=32 || clip->wave.sampleRate!=rate)
                throw std::runtime_error("audio conversion failed: "+path.u8string());
            clips[path]=clip;
            return clip;
        }
    }
    if(required) throw std::runtime_error("missing audio: "+name);
    return {};
}
void mix(Channel& channel,float* output,unsigned frames) {
    if (!channel.clip || channel.state!=Playback::playing) return;
    const double gain=channel.volume*categoryVolume(channel.category);
    auto& wave=channel.clip->wave;
    auto* pcm=static_cast<const float*>(wave.data);
    for (unsigned i=0;i<frames;i++) {
        if (channel.frame<0 || channel.frame>=wave.frameCount) {
            if (!channel.loop) { channel.stop(); return; }
            channel.frame=std::fmod(channel.frame,wave.frameCount);
            if (channel.frame<0) channel.frame+=wave.frameCount;
        }
        if (output) {
            const auto offset=static_cast<size_t>(channel.frame)*2;
            output[2*i]+=float(pcm[offset]*gain);
            output[2*i+1]+=float(pcm[offset+1]*gain);
        }
        channel.frame+=channel.pitch;
    }
}
enum class Op { create, destroy, exists, name, total, current, music, sound, voice, setPitch, getPitch, setVolume,
    getVolume, play, stop, pause, unpause, seek, stopped, stopAll, pauseAll, unpauseAll, effect, setAlias, getAlias,
    legacyRead, legacyWrite };
const char* str(lua_State* L,int idx) {
    if(lua_type(L,idx)!=LUA_TSTRING) throw std::runtime_error("expected string argument "+std::to_string(idx));
    return lua_tostring(L,idx);
}
double number(lua_State* L,int idx) {
    int ok=0;
    double v=lua_tonumberx(L,idx,&ok);
    if (!ok || !std::isfinite(v)) throw std::runtime_error("expected finite number");
    return v;
}
void control(Channel& c,Op op) {
    if (op==Op::stop || op==Op::stopAll) c.stop();
    if ((op==Op::pause || op==Op::pauseAll) && c.state==Playback::playing) c.state=Playback::paused;
    if ((op==Op::unpause || op==Op::unpauseAll) && c.state==Playback::paused) c.state=Playback::playing;
    if (op==Op::play && c.clip) { c.frame=0; c.state=Playback::playing; }
}
Channel& freeSoundChannel(const std::string& base,bool restart) {
    for(int i=1;;++i) {
        auto& channel=channels[base+std::to_string(i)];
        if(restart || channel.state!=Playback::playing) return channel;
    }
}
void startClip(Channel& c,std::shared_ptr<Clip> clip,std::string name,const char* prefix,bool loop,double volume) {
    c.clip=std::move(clip);
    c.name=lowerKey(std::move(name));
    c.prefix=prefix;
    c.loop=loop;
    c.volume=std::clamp(volume,0.,1.);
    // Text blips arrive as ordinary sounds named "Voices/...".
    c.category=c.prefix=="music:"?AudioCategory::music:
               (c.prefix=="voice:" || c.name.compare(0,7,"voices/")==0)?AudioCategory::voice:AudioCategory::sound;
    control(c,Op::play);
}
int findAudioMethod(lua_State* L) {
    if(lua_type(L,2)!=LUA_TSTRING) return 0;
    char spelling[64];
    auto name=resolveLuaMethod(lua_tostring(L,2),spelling,[L](std::string_view candidate) {
        lua_pushlstring(L,candidate.data(),candidate.size());lua_rawget(L,1);
        bool exists=lua_isfunction(L,-1);lua_pop(L,1);
        return exists;
    });
    if(name.empty()) return 0;
    lua_pushlstring(L,name.data(),name.size());lua_rawget(L,1);
    return 1;
}
int dispatch(lua_State* L) {
    const auto op=static_cast<Op>(lua_tointeger(L,lua_upvalueindex(1)));
    const bool legacy=lua_toboolean(L,lua_upvalueindex(2));
    if(op==Op::legacyRead && findAudioMethod(L)) return 1;
    const int arg=legacy?1:2;
    const bool group=op==Op::stopAll || op==Op::pauseAll || op==Op::unpauseAll;
    std::string id=(legacy || group)?"src":str(L,1);

    if (op==Op::music || op==Op::voice || op==Op::sound || op==Op::effect) {
        std::string name=str(L,arg);
        bool isMusic=op==Op::music, isVoice=op==Op::voice;
        auto clip=load(isMusic?"Audio":isVoice?"Sounds/Voices":"Sounds",isMusic||isVoice?name:soundName(name));
        double volume=isMusic?1:.65;
        int volArg=legacy?2:4;
        if (!lua_isnoneornil(L,volArg)) volume=number(L,volArg);
        bool loop=legacy?isMusic:lua_toboolean(L,3);
        std::lock_guard<std::mutex> lock(mixer);
        auto& channel=op==Op::effect?freeSoundChannel("MusicPlaySound",false):channels.at(id);
        startClip(channel,std::move(clip),name,isMusic?"music:":isVoice?"voice:":"sound:",loop,
                  legacy && isMusic?channel.volume:volume);
        return 0;
    }

    std::lock_guard<std::mutex> lock(mixer);
    if (op==Op::create) {
        auto [it,inserted]=channels.try_emplace(id);
        if(inserted) it->second.volume=1;
        return 0;
    }
    if (op==Op::exists) { lua_pushboolean(L,channels.count(id)!=0); return 1; }
    if (op==Op::destroy) {
        if (id=="src" || !channels.erase(id)) throw std::runtime_error("cannot destroy channel: "+id);
        return 0;
    }
    if (group) {
        for(auto& entry:channels) control(entry.second,op);
        if(legacy) {
            for(auto& effect:effects) control(effect,op);
            control(gameOverMusic,op);
        }
        return 0;
    }
    auto it=channels.find(id);
    if (it==channels.end()) throw std::runtime_error("unknown audio channel: "+id);
    auto& c=it->second;
    auto duration=c.clip?double(c.clip->wave.frameCount)/rate:0.;
    auto seek=[&](double t) { c.frame=std::clamp(t,0.,duration)*rate; };
    auto assign=[&](const std::string& key,int index) {
        if (key=="RESETDICTIONARY") aliases.clear();
        else aliases[lowerKey(key)]=str(L,index);
    };
    switch(op) {
    case Op::name: {
        bool prefix=lua_isnoneornil(L,2)||lua_toboolean(L,2);
        std::string name=c.clip?(prefix?c.prefix+c.name:c.name):"empty";
        lua_pushstring(L,name.c_str()); return 1;
    }
    case Op::total: lua_pushnumber(L,duration); return 1;
    case Op::current: lua_pushnumber(L,c.frame/rate); return 1;
    case Op::getVolume: lua_pushnumber(L,c.volume); return 1;
    case Op::getPitch: lua_pushnumber(L,c.pitch); return 1;
    case Op::setVolume: c.volume=std::clamp(number(L,arg),0.,1.); return 0;
    case Op::setPitch:
        c.pitch=std::clamp(number(L,arg),-3.,3.);
        if(!legacy && std::abs(c.pitch)<.01) c.pitch=c.pitch<0?-.01:.01;
        return 0;
    case Op::stopped: lua_pushboolean(L,c.state!=Playback::playing); return 1;
    case Op::seek: seek(number(L,arg)); return 0;
    case Op::getAlias: lua_pushstring(L,soundName(str(L,1)).c_str()); return 1;
    case Op::setAlias: assign(str(L,1),2); return 0;
    case Op::legacyRead: {
        std::string key=str(L,2);
        if(key=="playtime") lua_pushnumber(L,c.frame/rate);
        else if(key=="totaltime") lua_pushnumber(L,duration);
        else if(key=="isPlaying" || key=="IsPlaying" || key=="isplaying") lua_pushboolean(L,c.state==Playback::playing);
        else lua_pushstring(L,soundName(key).c_str());
        return 1;
    }
    case Op::legacyWrite: {
        std::string key=str(L,2);
        if(key=="playtime") seek(number(L,3));
        else if(key=="totaltime" || key=="isPlaying" || key=="IsPlaying" || key=="isplaying") throw std::runtime_error("read-only field: "+key);
        else assign(key,3);
        return 0;
    }
    default: control(c,op); return 0;
    }
}
int invoke(lua_State* L) {
    try { return dispatch(L); }
    catch (const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
struct Binding { const char* name; Op op; };
void bind(lua_State* L,const Binding& b,bool legacy) {
    lua_pushinteger(L,static_cast<int>(b.op)); lua_pushboolean(L,legacy);
    lua_pushcclosure(L,invoke,2); lua_setfield(L,-2,b.name);
}
}

void renderAudioFrames(void* destination,unsigned frames) {
    std::lock_guard<std::mutex> lock(mixer);
    auto* out=static_cast<float*>(destination);
    if(out) std::fill(out,out+2*frames,0.f);
    for (auto& pair:channels) mix(pair.second,out,frames);
    for (auto& fx:effects) mix(fx,out,frames);
    mix(gameOverMusic,out,frames);
    if(out) for (size_t i=0;i<2ull*frames;++i) out[i]=std::clamp(out[i],-1.f,1.f);
}
const SoundDictionary& soundDictionary() { return aliases; }
void restoreSoundDictionary(SoundDictionary saved) { aliases=std::move(saved); }
void playEngineSound(const char* channelBase,const char* sound,bool restart) {
    auto clip=load("Sounds",soundName(sound),false);
    if(!clip) return;
    std::lock_guard<std::mutex> lock(mixer);
    startClip(freeSoundChannel(channelBase,restart),std::move(clip),sound,"sound:",false,.65);
}
void playGameOverSound(const char* sound) {
    auto clip=load("Sounds",soundName(sound),false);
    if(!clip) return;
    std::lock_guard<std::mutex> lock(mixer);
    startClip(effects.emplace_back(),std::move(clip),sound,"sound:",false,.75);
}
void playGameOverMusic(const std::string& name,double volume) {
    auto clip=load("Audio",name,false);
    if(!clip && name!="mus_gameover") clip=load("Audio","mus_gameover",false);
    if(!clip) return;
    std::lock_guard<std::mutex> lock(mixer);
    startClip(gameOverMusic,std::move(clip),name,"music:",true,volume);
}
void fadeGameOverMusic(double volume) {
    std::lock_guard<std::mutex> lock(mixer);
    gameOverMusic.volume=std::clamp(volume,0.,1.);
    if(volume<=0) gameOverMusic={};
}
void stopGameOverAudio() {
    std::lock_guard<std::mutex> lock(mixer);
    effects.clear();
    gameOverMusic={};
}
void enterMapMusic(bool kept,const std::string& track) {
    const auto* selected=kept?"StaticKeptAudio":"src";
    {
        std::lock_guard<std::mutex> lock(mixer);
        auto other=channels.find(kept?"src":"StaticKeptAudio");
        if(other!=channels.end()) {
            other->second.stop();
            other->second.clip.reset();
        }
        auto& channel=channels[selected];
        if(track=="none") {channel.stop();return;}
        if(channel.clip && channel.prefix=="music:" && musicKey(channel.name)==musicKey(track)) return;
    }
    auto clip=load("Audio",track,false);
    std::lock_guard<std::mutex> lock(mixer);
    auto& channel=channels[selected];
    if(clip) startClip(channel,std::move(clip),track,"music:",true,1);
    else {channel.stop();channel.clip.reset();}
}

void registerAudio(lua_State* L,const fs::path& mod,const fs::path& defaults,bool enable) {
    modRoot=mod; defaultRoot=defaults;
    { std::lock_guard<std::mutex> lock(mixer); channels.try_emplace("src"); }
    static constexpr Binding modern[]={
        {"CreateChannel",Op::create},{"DestroyChannel",Op::destroy},{"Exists",Op::exists},{"GetAudioName",Op::name},
        {"GetTotalTime",Op::total},{"GetPlayTime",Op::current},{"GetCurrentTime",Op::current},{"PlayMusic",Op::music},
        {"PlaySound",Op::sound},{"PlayVoice",Op::voice},{"SetPitch",Op::setPitch},{"GetPitch",Op::getPitch},
        {"SetVolume",Op::setVolume},{"GetVolume",Op::getVolume},{"Play",Op::play},{"Stop",Op::stop},{"Pause",Op::pause},
        {"Unpause",Op::unpause},{"SetPlayTime",Op::seek},{"isStopped",Op::stopped},{"IsStopped",Op::stopped},{"StopAll",Op::stopAll},
        {"PauseAll",Op::pauseAll},{"UnpauseAll",Op::unpauseAll}};
    lua_newtable(L); for(auto b:modern) bind(L,b,false);
    lua_newtable(L);lua_pushcfunction(L,findAudioMethod);lua_setfield(L,-2,"__index");
    lua_setmetatable(L,-2);lua_setglobal(L,"NewAudio");
    static constexpr Binding legacy[]={
        {"Play",Op::play},{"Stop",Op::stop},{"Pause",Op::pause},{"Unpause",Op::unpause},{"Volume",Op::setVolume},
        {"Pitch",Op::setPitch},{"LoadFile",Op::music},{"PlaySound",Op::effect},{"StopAll",Op::stopAll},
        {"PauseAll",Op::pauseAll},{"UnpauseAll",Op::unpauseAll},{"SetSoundDictionary",Op::setAlias},{"GetSoundDictionary",Op::getAlias}};
    lua_newtable(L); for(auto b:legacy) bind(L,b,true);
    lua_newtable(L); bind(L,{"__index",Op::legacyRead},true); bind(L,{"__newindex",Op::legacyWrite},true);
    lua_setmetatable(L,-2); lua_setglobal(L,"Audio");
    if (enable && !IsAudioDeviceReady()) {
        InitAudioDevice();
        if (IsAudioDeviceReady()) {
            updateMasterVolume();
            stream=LoadAudioStream(rate,32,2);
            if (IsAudioStreamValid(stream)) {
                SetAudioStreamCallback(stream,renderAudioFrames); PlayAudioStream(stream); audible=true;
            }
        }
    }
}
std::function<void()> stopMusicForRevival() {
    std::lock_guard<std::mutex> lock(mixer);
    for (const char* source : {"StaticKeptAudio", "src"}) {
        auto it = channels.find(source);
        if (it == channels.end() || it->second.state != Playback::playing) continue;
        auto& channel = it->second;
        auto restart = [id=it->first,clip=channel.clip,name=channel.name,prefix=channel.prefix,category=channel.category] {
            std::lock_guard<std::mutex> guard(mixer);
            auto target = channels.find(id);
            if (target == channels.end()) return;
            auto& music = target->second;
            music.clip = clip;
            music.name = name;
            music.prefix = prefix;
            music.category = category;
            control(music,Op::play);
        };
        channel.stop();
        channels.at("src").stop();
        return restart;
    }
    return {};
}
std::function<void()> suspendAudio(AudioTransition transition) {
    std::lock_guard<std::mutex> lock(mixer);
    auto saved=std::move(channels);
    channels.clear();
    if(transition==AudioTransition::shop) {
        auto kept=saved.extract("StaticKeptAudio");
        if(kept) channels.insert(std::move(kept));
        // The map's primary track restarts on arrival. Other playing channels
        // restart from the beginning when the Overworld becomes visible again.
        saved.at("src").stop();
        for(auto& [id,ch]:saved) if(ch.state==Playback::playing) ch.frame=0;
        effects.clear();
    }
    SoundDictionary pausedAliases;
    if(transition==AudioTransition::pause) pausedAliases.swap(aliases);
    auto restore=[transition,savedChannels=std::move(saved),savedEffects=std::move(effects),savedGameOver=std::move(gameOverMusic),
                  pausedAliases=std::move(pausedAliases),savedMod=modRoot,savedDefault=defaultRoot]() mutable {
        std::lock_guard<std::mutex> guard(mixer);
        if(transition==AudioTransition::shop) {
            auto kept=channels.extract("StaticKeptAudio");
            if(kept) savedChannels.insert(std::move(kept));
        }
        if(transition==AudioTransition::pause) aliases=std::move(pausedAliases);
        else if(transition==AudioTransition::battle) aliases.clear();
        channels=std::move(savedChannels); effects=std::move(savedEffects);
        gameOverMusic=std::move(savedGameOver);
        modRoot=savedMod; defaultRoot=savedDefault;
    };
    effects.clear();
    gameOverMusic={};
    return restore;
}
void advanceAudio(double elapsed) {
    if (!audible) {
        fractionalFrames+=elapsed*rate;
        unsigned frames=static_cast<unsigned>(fractionalFrames);
        fractionalFrames-=frames;
        renderAudioFrames(nullptr,frames);
    }
    std::lock_guard<std::mutex> lock(mixer);
    effects.erase(std::remove_if(effects.begin(),effects.end(),[](const Channel& c) {
        return c.state==Playback::stopped;
    }),effects.end());
}
void closeAudio() {
    if (audible) { StopAudioStream(stream); UnloadAudioStream(stream); audible=false; }
    if (IsAudioDeviceReady()) CloseAudioDevice();
    channels.clear(); effects.clear(); gameOverMusic={}; clips.clear(); aliases.clear(); fractionalFrames=0;
}
void changeAudioMod(const fs::path& path) { modRoot=path; }
