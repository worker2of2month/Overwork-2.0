#include "../src/platform.hpp"
#include <lua.hpp>
#include <algorithm>
#include <cmath>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace {
void run(lua_State* L,const char* code) {
    if(luaL_dostring(L,code)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
}
std::vector<float> sample() {
    constexpr unsigned frames=44100;
    std::vector<float> stereo(2*frames);
    renderAudioFrames(stereo.data(),frames);
    return stereo;
}
bool silent(const std::vector<float>& samples) {
    return std::all_of(samples.begin(),samples.end(),[](float value){return std::abs(value)<.00001f;});
}
void check(bool ok,const char* message) {
    if(!ok) throw std::runtime_error(message);
}
}

int main(int argc,char** argv) {
    if(argc!=3) return 2;
    auto* L=luaL_newstate();
    luaL_openlibs(L);
    int status=0;
    try {
        registerAudio(L,argv[1],argv[2],false);
        run(L,"NewAudio.PlayMusic('src','mus_gameover',true,.901)");
        auto standard=sample();
        check(!silent(standard),"standard game over track was silent");
        run(L,"NewAudio.PlayMusic('src','ASGORE_phase1',true,.901)");
        auto custom=sample();
        check(!silent(custom) && custom!=standard,"expected a distinct mod track");
        run(L,"Audio.Stop(); Audio.Volume(.2); Audio.Pitch(0)");

        playGameOverMusic("Audio/ASGORE_phase1.ogg",.901);
        run(L,"NewAudio.StopAll()");
        check(sample()==custom,"game over lost the custom clip or inherited the combat channel settings");
        playGameOverMusic("missing-score",.901);
        run(L,"Audio.PauseAll()");
        check(silent(sample()),"legacy PauseAll must pause the game over track");
        run(L,"Audio.UnpauseAll()");
        check(sample()==standard,"missing death music did not fall back to mus_gameover");
        run(L,"assert(NewAudio.GetAudioName('src')=='music:asgore_phase1' and not Audio.isplaying)");
        fadeGameOverMusic(0);
        check(silent(sample()),"game over music survived the fade");

        run(L,"Audio.heartbeatbreaker='Warning.wav'; NewAudio.PlaySound('src','Warning',false,.75); Audio.Pitch(1)");
        auto warning=sample();
        check(!silent(warning),"expected the attack warning to be audible");
        run(L,"Audio.Stop()");
        playGameOverSound("heartbeatbreaker");
        run(L,"assert(not NewAudio.Exists('MusicPlaySound1')); NewAudio.StopAll()");
        check(sample()==warning,"breaking the soul must play the aliased one-shot at its original volume");
        playGameOverMusic("mus_gameover",.901);
        playGameOverSound("heartbeatbreaker");
        stopGameOverAudio();
        check(silent(sample()),"death music or heart sound survived the skip");
        enterMapMusic(true,"Audio/ASGORE_phase1.ogg");
        run(L,"assert(NewAudio.isStopped('src')); NewAudio.SetPlayTime('StaticKeptAudio',2)");
        enterMapMusic(true,"ASGORE_phase1");
        run(L,"assert(NewAudio.GetPlayTime('StaticKeptAudio')==2 and not NewAudio.isStopped('StaticKeptAudio'))");
        run(L,"NewAudio.Pause('StaticKeptAudio')");
        changeAudioMod(argv[2]);
        enterMapMusic(true,"ASGORE_phase1");
        run(L,"assert(NewAudio.isStopped('StaticKeptAudio') and NewAudio.GetPlayTime('StaticKeptAudio')==2);"
              "NewAudio.Unpause('StaticKeptAudio'); assert(not NewAudio.isStopped('StaticKeptAudio'))");
        check(!silent(sample()),"paused map music lost its clip when switching mod directories");
        run(L,"NewAudio.Stop('StaticKeptAudio')");
        enterMapMusic(true,"ASGORE_phase1");
        run(L,"assert(NewAudio.isStopped('StaticKeptAudio'))");
        changeAudioMod(argv[1]);
        enterMapMusic(false,"mus_gameover.ogg");
        run(L,"NewAudio.Play('StaticKeptAudio'); assert(NewAudio.isStopped('StaticKeptAudio') and Audio.IsPlaying)");
        // The cyan SOUL's own sounds decode, play through the mixer and stay below clipping.
        run(L,"NewAudio.StopAll(); Audio.Stop()");
        for(const char* name:{"soul_cyan_on","soul_dash","soul_dash_clear"}) {
            run(L,("Audio.PlaySound('"+std::string(name)+"',.6)").c_str());
            auto mix=sample();
            float peak=0;
            for(float value:mix) peak=std::max(peak,std::abs(value));
            check(!silent(mix),"a cyan SOUL sound was silent");
            check(peak<1.f,"a cyan SOUL sound clipped in the mix");
            std::cout<<name<<" peak "<<peak<<'\n';
        }
        std::cout<<"cyan SOUL sounds mixed\n";
    } catch(const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        status=1;
    }
    closeAudio();
    lua_close(L);
    return status;
}
