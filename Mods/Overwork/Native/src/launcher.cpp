#include "launcher.hpp"
#include "asgore_checkpoint.hpp"
#include "png_image.hpp"
#include "intro.hpp"
#include "platform.hpp"
#include "settings.hpp"
#include "profile.hpp"
#include "travel.hpp"
#include "presence.hpp"
#include "text_render.hpp"
#include "screenshot.hpp"
#include <lua.hpp>
#include <raylib.h>
#include <algorithm>
#include <cmath>
#include <memory>
#include <locale>
#include <limits>
#include <string>
#include <vector>

namespace fs=std::filesystem;
namespace {
enum class Screen { home, difficulty, debug, mods, encounters, attacks, attackGroup, phases, settings, pause, error };
enum class Action { direct, startCampaign, resumeBattle, debug, resumeSave, newGame, browse, settings, quit, back, selectMod, selectBattle,
                    language, volume, musicVolume, soundVolume, voiceVolume, fullscreen, scale, wasd, screenShake, showFps, muteUnfocused, spelling, resumeGame, title, attacks, selectAttack,
                    phases, selectPhase, audience, afterBattle, resumeAfterBattle, invincibility, resetReal, resetAlMighty, eraseSave,
                    attackGroup, debugDifficulty, training };
bool sessionInvincibility=false;
int audienceDeaths=0;
// Applies to every launch from the debug menu; the campaign keeps its own choice.
CampaignDifficulty debugDifficulty=CampaignDifficulty::hard;
// Highest attack tier a difficulty reaches in the real fight (see Libraries/AsgorePhases.lua).
int maxAttackTier(CampaignDifficulty difficulty) {
    return difficulty==CampaignDifficulty::easy?2:difficulty==CampaignDifficulty::normal?4:5;
}
bool resetsData(Action action) {
    return action==Action::resetReal || action==Action::resetAlMighty || action==Action::eraseSave;
}
bool volumeSetting(Action action) {
    return action==Action::volume || action==Action::musicVolume || action==Action::soundVolume || action==Action::voiceVolume;
}
struct Row {
    Action action;
    std::string name,value;
    bool enabled=true;
    fs::path path{};
    std::string wave{};
};
constexpr struct {
    CampaignDifficulty difficulty;
    const char* name;
    const char* englishDescription;
    const char* russianDescription;
} campaignLevels[] = {
    {CampaignDifficulty::easy, "Daddy don't hurt me",
     "Wide openings and more time to dodge.", "Широкие проходы и больше времени на уклонение."},
    {CampaignDifficulty::normal, "Standard",
     "Closer volleys and narrower openings.", "Залпы плотнее, проходы уже."},
    {CampaignDifficulty::hard, "Hard",
     "Every attack pattern at max. Autosaves on.", "Все паттерны атак на максимуме. Есть автосохранения."},
    {CampaignDifficulty::nightmare, "TRUE GENOCIDE",
     "Hard, but without autosaves. Save manually.", "Как Hard, но без автосохранений. Сохраняйтесь вручную."}
};
const char* levelName(CampaignDifficulty difficulty) {
    return campaignLevels[static_cast<int>(difficulty)-1].name;
}

// Waves are listed without the "ASGORE_phase1_" prefix, in the order the fight uses them.
constexpr const char* wavePrefix="ASGORE_phase1_";
constexpr const char* finaleWave="ASGORE_phase1_final";
constexpr const char* openingWaves[]={"tridentswing","furrows","crown","trident","fireballs","embertrail",
                                      "tridentshadow","firewheel","starburst","tridentswing_2"};
constexpr const char* tiredWaves[]={"drag","ricochet","bellows","brand","toll","cavein","kiln","vise","firepress"};
constexpr const char* finaleWaves[]={"final"};
constexpr struct AttackGroup {
    const char* english;
    const char* russian;
    const char* const* waves;
    int count;
} attackGroups[]={
    {"Phase 1","Фаза 1",openingWaves,int(std::size(openingWaves))},
    {"Exhausted Asgore","Уставший Азгор",tiredWaves,int(std::size(tiredWaves))},
    {"Phase 1 finale","Финал первой фазы",finaleWaves,int(std::size(finaleWaves))},
};
constexpr int allAttacks=int(std::size(attackGroups));

constexpr Color ink{248,246,235,255}, gold{255,209,57,255}, dim{156,151,148,255};
bool confirm() { return IsKeyPressed(KEY_ENTER)||IsKeyPressed(KEY_Z)||IsKeyPressed(KEY_KP_ENTER); }
bool back() { return IsKeyPressed(KEY_ESCAPE)||IsKeyPressed(KEY_X); }
bool key(int first,int alternative) {
    return IsKeyPressed(first)||(activeSettings().wasd && IsKeyPressed(alternative));
}
std::vector<fs::path> entries(const fs::path& dir,bool mods) {
    std::vector<fs::path> result;
    std::error_code ec;
    for(fs::directory_iterator it(dir,ec),end; it!=end && !ec; it.increment(ec)) {
        auto p=it->path();
        if(mods) {
            if(!it->is_directory(ec) || !fs::is_directory(p/"Lua"/"Encounters",ec)) {ec.clear();continue;}
            if(entries(p/"Lua"/"Encounters",false).empty()) continue;
        } else if(!it->is_regular_file(ec) || p.extension()!=".lua") continue;
        result.push_back(p);
    }
    std::sort(result.begin(),result.end());
    return result;
}
std::string spellingTitle(const std::string& name) {
    static const std::locale locale("");
    const auto& casing=std::use_facet<std::ctype<wchar_t>>(locale);
    std::vector<std::u32string> words;
    std::u32string word;
    auto finish=[&] {if(!word.empty()) {words.push_back(std::move(word));word.clear();}};
    bool punctuation=false;
    for(const char* p=name.c_str();*p;) {
        int bytes;
        int c=GetCodepointNext(p,&bytes);p+=bytes;
        if(c==' ') {finish();punctuation=false;continue;}
        if(!punctuation && (c=='!' || c=='?')) {finish();punctuation=true;}
        if(c<=std::numeric_limits<wchar_t>::max()) c=casing.toupper(static_cast<wchar_t>(c));
        word+=static_cast<char32_t>(c);
    }
    finish();
    auto latin=[](char32_t c){return c>=U'A' && c<=U'Z';};
    std::string result;
    for(auto& part:words) {
        bool exclamation=part.front()==U'!' || part.front()==U'?';
        if(!result.empty() && !exclamation) result+=' ';
        if(part.size()>=4 || exclamation) {
            size_t changes=0;
            std::vector<bool> used(part.size());
            do {
                bool editable=false;
                for(size_t i=0;i<part.size();++i) {
                    if(used[i]) continue;
                    if(part[i]==U'!' || part[i]==U'?') {
                        size_t extra=GetRandomValue(2,4);
                        part.insert(i,extra,part[i]);
                        used.insert(used.begin()+i,extra,true);
                        used[i+extra]=true;
                        changes+=extra+1;editable=true;i+=extra+1;
                    } else if(i>0 && i+2<part.size() && latin(part[i]) && latin(part[i+1]) && part[i]!=part[i+1]) {
                        editable=true;
                        if(GetRandomValue(1,3)==1) {
                            std::swap(part[i],part[i+1]);used[i+1]=true;++changes;
                        }
                    }
                }
                if(!editable || GetRandomValue(1,7)==1) break;
            } while(changes*20<part.size());
        }
        for(auto c:part) {
            int bytes;
            const char* encoded=CodepointToUTF8(static_cast<int>(c),&bytes);
            result.append(encoded,bytes);
        }
    }
    return result;
}
class Menu {
    fs::path mod,defaults,selectedMod;
    std::unique_ptr<lua_State,decltype(&lua_close)> state{luaL_newstate(),lua_close};
    Texture2D illustration{},heart{};
    Music music{};
    bool ownDevice=false,paused;
    Screen page,returnPage;
    std::vector<Row> rows;
    int selected=0,first=0;
    LaunchChoice pendingCampaign;
    int campaignReturnRow=0;
    int practiceTier=5;
    int openGroup=0;
    double lastDeathDigit=-2.;
    bool adjustableAttack(const Row& row) const {
        return row.enabled && row.action==Action::selectAttack && row.wave!=finaleWave;
    }
    Row attackRow(const char* shortName) const {
        const auto encounter=mod/"Lua/Encounters/Encounter Asgore.lua";
        const std::string wave=std::string(wavePrefix)+shortName;
        return {Action::selectAttack,shortName,"",
                fs::is_regular_file(encounter) && fs::is_regular_file(mod/"Lua/Waves"/(wave+".lua")),encounter,wave};
    }
    Row encounterRow(const char* english,const char* russian,const char* phase,const char* file) const {
        const auto encounter=mod/"Lua/Encounters"/file;
        return {Action::selectBattle,uiText(english,russian),phase,fs::is_regular_file(encounter),encounter};
    }
    std::string error;
    Settings prefs;
    std::optional<bool> spelling;
    std::optional<Action> resetNotice;
    double noticeUntil=0;
    bool resetDone=false;
    bool alternateLabels=false;
    static constexpr int itemHeight=32, top=188, visible=7;

    void label(const std::string& s,int x,int y,int size,Color c=ink) const {
        drawCaptionFont(state.get(),s.c_str(),x,y,size,"uidialog",c);
    }
    void fill() {
        rows.clear(); first=selected=0;
        resetNotice.reset();
        spelling=readSpellingOption();
        alternateLabels=spelling.value_or(false);
        switch(page) {
        case Screen::home: {
            auto encounters=entries(mod/"Lua/Encounters",false);
            fs::path initial=mod/"Lua/Encounters/Encounter Asgore.lua";
            const auto checkpoint=readAsgoreCheckpoint();
            const auto continuation=asgoreContinuation(checkpoint);
            const bool canResume=fs::is_regular_file(initial) && continuation!=AsgoreContinuation::none;
            const bool midpoint=continuation==AsgoreContinuation::battle && checkpoint && checkpoint->progress;
            if(!fs::is_regular_file(initial) && !encounters.empty()) initial=encounters.front();
            // Chara's training: every kind of attack and every SOUL, outside the story.
            const fs::path training=mod/"Lua/Encounters/Training.lua";
            rows={{Action::settings,uiText("Settings","Настройки"),""},
                  {Action::resumeBattle,uiText("Resume","Продолжить"),midpoint?uiText("Phase 2.5","Фаза 2.5"):"",canResume,initial},
                  {Action::direct,uiText("New Game","Новая игра"),"",!encounters.empty(),initial},
                  {Action::training,uiText("Training","Тренировка"),"",fs::is_regular_file(training),training},
                  {Action::debug,uiText("Debug","Отладка"),""},
                  {Action::quit,alternateLabels?"BYEE":uiText("Quit","Выход"),""}};
            break;
        }
        case Screen::difficulty:
            for(const auto& level:campaignLevels)
                rows.push_back({Action::startCampaign,level.name,""});
            rows.push_back({Action::back,uiText("Back","Назад"),""});
            break;
        case Screen::debug: {
            const bool saved=hasOverworldSave();
            const bool asgore=fs::is_regular_file(mod/"Lua/Encounters/Encounter Asgore.lua");
            rows={{Action::debugDifficulty,uiText("Difficulty","Сложность"),levelName(debugDifficulty),asgore},
                  {Action::audience,uiText("Meet Asgore","Встреча с Азгором"),"",mod.filename()=="Overwork"},
                  {Action::attacks,uiText("ASGORE attacks","Атаки ASGORE"),"",asgore},
                  {Action::phases,uiText("ASGORE phases","Фазы Азгора"),"",asgore},
                  {Action::afterBattle,uiText("After the battle","После боя"),"",mod.filename()=="Overwork"},
                  {Action::invincibility,uiText("Invincibility","Неуязвимость"),sessionInvincibility?uiText("On","Вкл"):uiText("Off","Выкл")},
                  {Action::resumeSave,uiText("Continue","Продолжить"),"Overworld",saved},
                  {Action::newGame,saved?uiText("Save menu","Меню сохранения"):uiText("New game","Новая игра"),"Overworld"},
                  {Action::browse,alternateLabels?"MDO LITS":uiText("Select encounter","Выбор боя"),""},
                  {Action::back,uiText("Back","Назад"),""}};
            if(mod.filename()=="Overwork" && savedWorldTime(practiceEpilogueSaveKey))
                rows.insert(rows.begin()+5,{Action::resumeAfterBattle,uiText("Load after battle","Загрузить после боя"),""});
            break;
        }
        case Screen::mods:
            for(const auto& p:entries(mod.parent_path(),true)) {
                auto name=p.filename().u8string();
                rows.push_back({Action::selectMod,alternateLabels?spellingTitle(name):name,"",true,p});
            }
            rows.push_back({Action::back,alternateLabels?"BCAK":uiText("Back","Назад"),""});break;
        case Screen::attacks: {
            int total=0;
            for(int i=0;i<allAttacks;++i) {
                const auto& group=attackGroups[i];
                total+=group.count;
                if(group.count==1) {
                    // A single wave needs no submenu.
                    auto row=attackRow(group.waves[0]);
                    row.name=uiText(group.english,group.russian);
                    rows.push_back(row);
                    continue;
                }
                bool any=false;
                for(int w=0;w<group.count;++w) any=any || attackRow(group.waves[w]).enabled;
                rows.push_back({Action::attackGroup,uiText(group.english,group.russian),std::to_string(group.count),any,{},std::to_string(i)});
            }
            rows.push_back({Action::attackGroup,uiText("All attacks","Все атаки"),std::to_string(total),true,{},std::to_string(allAttacks)});
            rows.push_back({Action::back,uiText("Back","Назад"),""});break;
        }
        case Screen::attackGroup: {
            for(int i=0;i<allAttacks;++i) {
                if(openGroup!=allAttacks && openGroup!=i) continue;
                for(int w=0;w<attackGroups[i].count;++w) rows.push_back(attackRow(attackGroups[i].waves[w]));
            }
            rows.push_back({Action::back,uiText("Back","Назад"),""});break;
        }
        case Screen::phases: {
            const auto encounter=mod/"Lua/Encounters/Encounter Asgore.lua";
            const bool tired=fs::is_regular_file(mod/"Lua/Waves/ASGORE_phase1_drag.lua");
            const bool roots=fs::is_regular_file(mod/"Lua/Waves/ASGORE_phase2_sixroots.lua");
            // In story order. "Flowey joins the fight" plays the rescue scene before phase 2;
            // "Asgore and Flowey" starts the same fight without it.
            rows={{Action::selectPhase,uiText("Opening","Начало боя"),"1",true,encounter},
                  {Action::selectPhase,uiText("Exhausted Asgore","Уставший Азгор"),"1.5",tired,encounter},
                  encounterRow("Flowey joins the fight","Флауи вступает в бой","2","Phase 2 - Six Roots.lua"),
                  {Action::selectPhase,uiText("Asgore and Flowey","Азгор и Флауи"),"2",roots,encounter},
                  {Action::selectPhase,uiText("The SOULs awaken","Души просыпаются"),"2.5",roots,encounter},
                  encounterRow("The last attack together","Последняя атака вдвоём",uiText("2 last","2 атака"),"Phase 2 - Final Attack.lua"),
                  encounterRow("Phase 2 ending","Концовка второй фазы",uiText("2 end","2 финал"),"Phase 2 - Ending.lua"),
                  encounterRow("Asgore at the barrier","Азгор у барьера","3","Phase 3 - Barrier.lua"),
                  encounterRow("Asgore takes the SOULs","Азгор принимает души",uiText("3 scene","3 сцена"),"Phase 3 - Barrier Preview.lua"),
                  encounterRow("Asgore with the six SOULs","Азгор с шестью душами","3.5","Phase 3.5 - Ascended.lua"),
                  {Action::back,uiText("Back","Назад"),""}};
            break;
        }
        case Screen::encounters:
            for(const auto& p:entries(selectedMod/"Lua/Encounters",false)) {
                auto name=p.stem().u8string();
                rows.push_back({Action::selectBattle,alternateLabels?spellingTitle(name):name,"",true,p});
            }
            rows.push_back({Action::back,alternateLabels?"BCAK":uiText("Back","Назад"),""});break;
        case Screen::settings:
            rows={{Action::language,uiText("Language","Язык"),""},
                  {Action::volume,uiText("Master volume","Общая громкость"),""},
                  {Action::musicVolume,alternateLabels?"MOOSIC":uiText("Music volume","Громкость музыки"),""},
                  {Action::soundVolume,uiText("Sound effects","Громкость эффектов"),""},
                  {Action::voiceVolume,uiText("Text voices","Голоса в диалогах"),""},
                  {Action::muteUnfocused,uiText("Mute in background","Тишина в фоне"),""},
                  {Action::fullscreen,uiText("Fullscreen","Полный экран"),""},
                  {Action::scale,alternateLabels?"WEENDO STRECH":uiText("Window scale","Масштаб окна"),""},
                  {Action::screenShake,uiText("Screen shake","Тряска экрана"),""},
                  {Action::showFps,uiText("Show FPS","Показывать FPS"),""},
                  {Action::wasd,uiText("WASD movement","Движение WASD"),""}};
            if(spelling.has_value()) rows.push_back({Action::spelling,"BAD SPELING",*spelling?uiText("On","Вкл"):uiText("Off","Выкл")});
            rows.push_back({Action::resetReal,uiText("Clear Real Globals","Очистить Real Globals"),""});
            rows.push_back({Action::resetAlMighty,uiText("Clear AlMighty Globals","Очистить AlMighty Globals"),""});
            rows.push_back({Action::eraseSave,uiText("Erase save","Стереть сохранение"),""});
            rows.push_back({Action::back,uiText("Back","Назад"),""});
            break;
        case Screen::pause:
            rows={{Action::resumeGame,uiText("Resume game","Продолжить игру"),""},{Action::settings,uiText("Settings","Настройки"),""},{Action::title,uiText("Main menu","Главное меню"),""}};
            break;
        case Screen::error: rows={{Action::back,uiText("Back","Назад"),""}};break;
        }
        auto enabled=std::find_if(rows.begin(),rows.end(),[](const Row& r){return r.enabled;});
        if(enabled!=rows.end()) selected=int(enabled-rows.begin());
    }
    template<class Match> void selectRow(Match match) {
        auto it=std::find_if(rows.begin(),rows.end(),[&](const Row& r){return r.enabled && match(r);});
        if(it==rows.end()) return;
        selected=int(it-rows.begin());
        first=std::clamp(first,selected-visible+1,selected);
    }
    void switchTo(Screen screen) {
        page=screen;fill();
        if(!paused && screen==Screen::home) setPresenceScene("Title Screen","",false);
        if(screen==Screen::mods) setPresenceScene("Selecting a Mod","",true);
    }
    void chooseDifficulty(LaunchChoice campaign) {
        pendingCampaign=std::move(campaign);
        returnPage=page;
        campaignReturnRow=selected;
        switchTo(Screen::difficulty);
        selected=static_cast<int>(CampaignDifficulty::hard)-1;
    }
    void move(int direction) {
        int count=static_cast<int>(rows.size());
        for(int i=0;i<count;++i) {
            selected=(selected+count+direction)%count;
            if(rows[selected].enabled) break;
        }
        first=std::clamp(first,selected-visible+1,selected);
    }
    void adjust(Action a,int delta) {
        auto updated=prefs;
        switch(a) {
        case Action::language: updated.language=prefs.language==Language::English?Language::Russian:Language::English;break;
        case Action::volume: updated.volume=std::clamp(prefs.volume+delta,0,100);break;
        case Action::musicVolume: updated.musicVolume=std::clamp(prefs.musicVolume+delta,0,100);break;
        case Action::soundVolume: updated.soundVolume=std::clamp(prefs.soundVolume+delta,0,100);break;
        case Action::voiceVolume: updated.voiceVolume=std::clamp(prefs.voiceVolume+delta,0,100);break;
        case Action::screenShake: updated.screenShake=!prefs.screenShake;break;
        case Action::showFps: updated.showFps=!prefs.showFps;break;
        case Action::muteUnfocused: updated.muteUnfocused=!prefs.muteUnfocused;break;
        case Action::scale: updated.scale=(prefs.scale-1+3+delta)%3+1;break;
        case Action::fullscreen: updated.fullscreen=!prefs.fullscreen;break;
        case Action::wasd: updated.wasd=!prefs.wasd;break;
        case Action::spelling:
            if(spelling) {
                writeSpellingOption(!*spelling);
                spelling=!*spelling;
                rows[selected].value=*spelling?uiText("On","Вкл"):uiText("Off","Выкл");
            }
            return;
        default:return;
        }
        saveSettings(updated); applySettings(updated); prefs=updated;
        if(IsMusicValid(music)) SetMusicVolume(music,categoryVolume(AudioCategory::music));
        if(a==Action::language) {
            const int row=selected;
            fill();
            selected=row;first=std::clamp(first,selected-visible+1,selected);
        }
    }
    void requestReset(Action action) {
        if(resetNotice==action && !resetDone && GetTime()<noticeUntil) {
            if(action==Action::resetReal) clearRealGlobals();
            else if(action==Action::resetAlMighty) clearAlMightyGlobals(prefs);
            else eraseOverworldSave();
            resetDone=true;
        } else resetDone=false;
        resetNotice=action;
        noticeUntil=GetTime()+2.;
    }
    void refresh() {
        if(page!=Screen::settings)return;
        const char* on=uiText("On","Вкл"), *off=uiText("Off","Выкл");
        for(auto& row:rows) {
            switch(row.action) {
            case Action::language: row.value=uiText("English","Русский");break;
            case Action::volume: row.value=std::to_string(prefs.volume)+"%";break;
            case Action::musicVolume: row.value=std::to_string(prefs.musicVolume)+"%";break;
            case Action::soundVolume: row.value=std::to_string(prefs.soundVolume)+"%";break;
            case Action::voiceVolume: row.value=std::to_string(prefs.voiceVolume)+"%";break;
            case Action::screenShake: row.value=prefs.screenShake?on:off;break;
            case Action::showFps: row.value=prefs.showFps?on:off;break;
            case Action::muteUnfocused: row.value=prefs.muteUnfocused?on:off;break;
            case Action::fullscreen: row.value=prefs.fullscreen?on:off;break;
            case Action::scale: row.value=std::to_string(prefs.scale)+"x";row.enabled=!prefs.fullscreen;break;
            case Action::wasd: row.value=prefs.wasd?on:off;break;
            default: break;
            }
        }
    }
    std::string header() const {
        switch(page) {
        case Screen::home:return "UTPRmaster";
        case Screen::difficulty:return uiText("Difficulty","Сложность");
        case Screen::debug:return uiText("Debug","Отладка");
        case Screen::mods:return alternateLabels?"MDO LITS":uiText("Select mod","Выбор мода");
        case Screen::attacks:return uiText("ASGORE attacks","Атаки ASGORE");
        case Screen::attackGroup:
            if(openGroup==allAttacks) return uiText("All attacks","Все атаки");
            return uiText(attackGroups[openGroup].english,attackGroups[openGroup].russian);
        case Screen::phases:return uiText("ASGORE phases","Фазы Азгора");
        case Screen::encounters:return uiText("Select encounter","Выбор боя");
        case Screen::settings:return alternateLabels?"OPSHUNS":uiText("Settings","Настройки");
        case Screen::pause:return uiText("Paused","Пауза");
        default:return uiText("Launch error","Ошибка запуска");
        }
    }
    void shorten(std::string& s,int maxWidth,int size) const {
        if(measureCaptionFont(state.get(),s.c_str(),size,"uidialog")<=maxWidth) return;
        while(!s.empty()) {
            size_t last=s.size()-1;
            while(last && (static_cast<unsigned char>(s[last])&0xc0)==0x80) --last;
            s.resize(last);
            if(measureCaptionFont(state.get(),(s+"...").c_str(),size,"uidialog")<=maxWidth)break;
        }
        s+="...";
    }
    void draw(float zoom,Vector2 offset) {
        BeginDrawing();ClearBackground(BLACK);
        BeginMode2D(Camera2D{offset,{0,0},0,zoom});
        DrawRectangle(0,0,640,480,Color{12,11,16,255});
        label(page==Screen::encounters?selectedMod.filename().u8string():mod.filename().u8string(),43,33,19,gold);
        label(header(),40,73,page==Screen::home?52:38);
        if(illustration.id) DrawTexturePro(illustration,{120,56,400,220},{385,33,211,116},{0,0},0,WHITE);
        DrawRectangle(42,163,555,2,Color{81,69,54,255});
        if(page==Screen::error) {
            std::string rest=error;
            int y=243;
            while(!rest.empty() && y<402) {
                auto nl=rest.find('\n');
                auto line=rest.substr(0,nl); shorten(line,550,16);label(line,45,y,16,dim);y+=23;
                if(nl==std::string::npos)break;
                rest.erase(0,nl+1);
            }
        }
        for(int i=first;i<std::min(first+visible,int(rows.size()));++i) {
            auto& row=rows[i]; int y=top+(i-first)*itemHeight;
            Color c=!row.enabled?Color{97,93,98,255}:i==selected?gold:ink;
            if(i==selected) {
                DrawRectangle(42,y-3,555,itemHeight-2,Color{40,33,29,255});
                if(heart.id) DrawTexture(heart,54,y+5,RED);
                else label(">",54,y+2,22,gold);
            }
            const std::string value=resetNotice==row.action?(resetDone?uiText("Done","Готово"):uiText("Confirm?","Ещё раз?")):row.value;
            auto name=row.name;shorten(name,value.empty()?485:360,22);label(name,83,y+1,22,c);
            if(row.action==Action::audience) {
                label("<",461,y+2,20,c);
                auto count=std::to_string(audienceDeaths);
                label(count,521-int(measureCaptionFont(state.get(),count.c_str(),20,"uidialog"))/2,y+2,20,c);
                label(">",569,y+2,20,c);
            } else if(!value.empty()) {
                int w=int(measureCaptionFont(state.get(),value.c_str(),20,"uidialog"));
                label(value,577-w,y+3,20,c);
            }
        }
        if(page==Screen::difficulty && rows[selected].action==Action::startCampaign) {
            const auto& level=campaignLevels[selected];
            label(uiText(level.englishDescription,level.russianDescription),43,370,18,ink);
        }
        if(rows.size()>visible) label(std::to_string(selected+1)+" / "+std::to_string(rows.size()),510,150,14,dim);
        DrawRectangle(42,422,555,1,Color{73,63,54,255});
        std::string hint=uiText("Z / Enter  Select     X  Back","Z / Enter  Выбрать     X  Назад");
        if(rows[selected].action==Action::audience)
            hint=std::string(uiText("0-9 / < >  Deaths     Enter  ", "0-9 / < >  Смерти     Enter  "))+
                 (audienceDeaths<directBattleAfterDeaths?uiText("Throne room","В тронный зал"):uiText("Start battle","Сразу в бой"));
        else if(adjustableAttack(rows[selected]))
            hint=std::string(uiText("< >  Level ", "< >  Уровень "))+std::to_string(practiceTier)+"/"+
                 std::to_string(maxAttackTier(debugDifficulty))+uiText("     Z  Select     X  Back", "     Z  Выбрать     X  Назад");
        else if(rows[selected].action==Action::debugDifficulty)
            hint=uiText("< >  Change     X  Back","< >  Изменить     X  Назад");
        else if(page==Screen::settings && volumeSetting(rows[selected].action))
            hint=uiText("< >  Change (hold)     X  Back","< >  Изменить (удерживайте)     X  Назад");
        else if(page==Screen::settings && !resetsData(rows[selected].action)) hint=uiText("< >  Change     X  Back","< >  Изменить     X  Назад");
        else if(resetNotice && !resetDone) hint=uiText("Z / Enter  Confirm     X  Back","Z / Enter  Подтвердить     X  Назад");
        label(hint,43,441,16,dim);
        EndMode2D();
        screenshotOverlay(state.get());
        drawSettingsOverlay();
        EndDrawing();
    }
public:
    Menu(fs::path m,fs::path d,bool pause,const std::string& message,bool openDebug=false)
        :mod(std::move(m)),defaults(std::move(d)),paused(pause),page(pause?Screen::pause:openDebug?Screen::debug:Screen::home),
         returnPage(page),error(message),prefs(activeSettings()) {
        if(!state)throw std::bad_alloc();
        auto* L=state.get();
        lua_pushstring(L,mod.u8string().c_str());lua_setglobal(L,"UTPRModRoot");
        lua_pushstring(L,defaults.u8string().c_str());lua_setglobal(L,"UTPRDefaultRoot");
        registerDialogue(L);
        auto title=defaults.parent_path()/"Mods/@Title";
        auto picture=title/"Sprites/Intro/spr_introimage_5.png";
        if(fs::is_regular_file(picture))illustration=loadSpriteTexture(picture);
        auto asset=defaults/"Sprites/ut-heart.png";
        if(fs::is_regular_file(asset))heart=loadSpriteTexture(asset);
        if(!message.empty())page=Screen::error;
        fill();
        auto theme=title/"Audio/mus_menu.ogg";
        if(!paused) {
            ownDevice=!IsAudioDeviceReady(); if(ownDevice)InitAudioDevice();
            if(IsAudioDeviceReady()) {
                updateMasterVolume();
                if(fs::is_regular_file(theme)) {
                    music=LoadMusicStream(theme.u8string().c_str());
                    if(IsMusicValid(music)) {
                        SetMusicVolume(music,categoryVolume(AudioCategory::music));
                        PlayMusicStream(music);
                    }
                }
            }
        }
    }
    ~Menu() {
        if(IsMusicValid(music))UnloadMusicStream(music);
        if(ownDevice && IsAudioDeviceReady())CloseAudioDevice();
        if(illustration.id)UnloadTexture(illustration);
        if(heart.id)UnloadTexture(heart);
    }
    LaunchChoice choose(bool& resumeGame) {
        bool ignoreBack=paused;
        if(!paused) setPresenceScene("Title Screen","",false);
        while(!WindowShouldClose()) {
            tickDiscord(); updateMasterVolume();
            if(IsMusicValid(music)) UpdateMusicStream(music);
            refresh();
            float zoom=std::min(GetScreenWidth()/640.f,GetScreenHeight()/480.f);
            Vector2 offset{(GetScreenWidth()-640*zoom)/2,(GetScreenHeight()-480*zoom)/2};
            auto mouse=GetMousePosition(); float x=(mouse.x-offset.x)/zoom,y=(mouse.y-offset.y)/zoom;
            bool click=IsMouseButtonPressed(MOUSE_BUTTON_LEFT);
            bool over=x>=42 && x<597 && y>=top-3 && y<top+std::min(int(rows.size())-first,visible)*itemHeight-3;
            int hovered=first+int(std::floor((y-top+3)/itemHeight));
            auto drift=GetMouseDelta();
            if(over && hovered>=0 && hovered<int(rows.size()) && rows[hovered].enabled && (click||drift.x||drift.y))selected=hovered;
            bool activate=confirm()||(click && over && hovered==selected);
            if(key(KEY_UP,KEY_W)||GetMouseWheelMove()>0)move(-1);
            else if(key(KEY_DOWN,KEY_S)||GetMouseWheelMove()<0)move(1);
            bool cancel=back() && !ignoreBack;
            ignoreBack=false;
            auto selectedRow=rows[selected];
            if(resetNotice!=selectedRow.action || GetTime()>=noticeUntil) resetNotice.reset();
            int delta=key(KEY_LEFT,KEY_A)?-1:key(KEY_RIGHT,KEY_D)?1:0;
            // Volume moves by 1; holding the key keeps changing it.
            if(!delta && page==Screen::settings && volumeSetting(selectedRow.action)) {
                auto held=[](int k){return IsKeyPressedRepeat(k);};
                delta=(held(KEY_LEFT)||(activeSettings().wasd && held(KEY_A)))?-1:
                      (held(KEY_RIGHT)||(activeSettings().wasd && held(KEY_D)))?1:0;
            }
            draw(zoom,offset);
            if(cancel) {
                if(page==Screen::home) return {};
                if(page==Screen::pause) {resumeGame=true;return {};}
                selectedRow.action=Action::back;activate=true;
            }
            try {
                if(selectedRow.action==Action::audience && selectedRow.enabled) {
                    if(click && over && hovered==selected && x>=442) {
                        delta=x<492?-1:x>=550?1:0;
                        activate=false;
                    }
                    if(!delta) delta=IsKeyPressedRepeat(KEY_LEFT)?-1:IsKeyPressedRepeat(KEY_RIGHT)?1:0;
                    if(delta) {
                        audienceDeaths=std::clamp(audienceDeaths+delta,0,maxAudiencePreviewDeaths);
                        lastDeathDigit=-2.;
                    }
                    for(int ch=GetCharPressed();ch;ch=GetCharPressed()) {
                        if(ch<'0' || ch>'9') continue;
                        int value=ch-'0';
                        if(GetTime()-lastDeathDigit<1.5) value+=audienceDeaths*10;
                        if(value<=maxAudiencePreviewDeaths) audienceDeaths=value;
                        lastDeathDigit=GetTime();
                    }
                    if(activate) {
                        LaunchChoice choice{LaunchAction::debugAudience};
                        choice.deaths=audienceDeaths;
                        return choice;
                    }
                    continue;
                }
                if(page==Screen::settings && selectedRow.action!=Action::back && selectedRow.enabled && (activate||delta)) {
                    if(resetsData(selectedRow.action)) {
                        if(activate) requestReset(selectedRow.action);
                    } else adjust(selectedRow.action,delta?delta:(click && x<320?-1:1));
                    continue;
                }
                if(delta && adjustableAttack(selectedRow))
                    practiceTier=std::clamp(practiceTier+delta,1,maxAttackTier(debugDifficulty));
                if(selectedRow.action==Action::debugDifficulty && selectedRow.enabled && (delta || activate)) {
                    const int count=int(std::size(campaignLevels));
                    const int level=(static_cast<int>(debugDifficulty)-1+(delta?delta:1)+count)%count;
                    debugDifficulty=campaignLevels[level].difficulty;
                    practiceTier=std::min(practiceTier,maxAttackTier(debugDifficulty));
                    rows[selected].value=levelName(debugDifficulty);
                    continue;
                }
                if(selectedRow.action==Action::invincibility && (delta || activate)) {
                    sessionInvincibility=!sessionInvincibility;
                    rows[selected].value=sessionInvincibility?uiText("On","Вкл"):uiText("Off","Выкл");
                    continue;
                }
                if(!activate||!selectedRow.enabled)continue;
                switch(selectedRow.action) {
                case Action::direct:
                    if(mod.filename()=="Overwork" && selectedRow.path.filename()=="Encounter Asgore.lua") {
                        chooseDifficulty({LaunchAction::castle});
                        break;
                    }
                    return {LaunchAction::battle,selectedRow.path};
                case Action::startCampaign:
                    pendingCampaign.difficulty=campaignLevels[selected].difficulty;
                    return pendingCampaign;
                case Action::resumeBattle:
                    return {LaunchAction::continueAsgore,selectedRow.path};
                case Action::training:
                    return {LaunchAction::battle,selectedRow.path};
                case Action::debug:switchTo(Screen::debug);break;
                case Action::selectBattle:return {LaunchAction::debugBattle,selectedRow.path};
                case Action::selectAttack:return {LaunchAction::debugBattle,selectedRow.path,selectedRow.wave,{},
                                                  std::min(practiceTier,maxAttackTier(debugDifficulty))};
                case Action::attacks:switchTo(Screen::attacks);break;
                case Action::attackGroup:openGroup=std::stoi(selectedRow.wave);switchTo(Screen::attackGroup);break;
                case Action::phases:switchTo(Screen::phases);break;
                case Action::afterBattle:return {LaunchAction::debugEpilogue,{}};
                case Action::resumeAfterBattle:return {LaunchAction::resumeDebugEpilogue,{}};
                case Action::selectPhase: {
                    LaunchChoice choice{LaunchAction::debugBattle,selectedRow.path};
                    choice.phase=selectedRow.value;
                    return choice;
                }
                case Action::newGame: {
                    if(IsMusicValid(music)) StopMusicStream(music);
                    LaunchChoice result;
                    try { result=showNewGame(defaults.parent_path()/"Mods/@Title",defaults,music,alternateLabels); }
                    catch(...) {
                        if(IsMusicValid(music)) PlayMusicStream(music);
                        throw;
                    }
                    if(result.action==LaunchAction::world && mod.filename()=="Overwork") {
                        if(IsMusicValid(music)) PlayMusicStream(music);
                        chooseDifficulty(std::move(result));
                        break;
                    }
                    if(result.action!=LaunchAction::title) return result;
                    if(IsMusicValid(music)) PlayMusicStream(music);
                    switchTo(Screen::debug);
                    ignoreBack=true;
                    break;
                }
                case Action::resumeSave:return {LaunchAction::resume,{}};
                case Action::quit:return {};
                case Action::resumeGame:resumeGame=true;return {};
                case Action::title:return {LaunchAction::title,{}};
                case Action::browse:switchTo(Screen::mods);break;
                case Action::selectMod:selectedMod=selectedRow.path;switchTo(Screen::encounters);break;
                case Action::settings:returnPage=page;switchTo(Screen::settings);break;
                case Action::back:
                    if(page==Screen::difficulty) {
                        switchTo(returnPage);
                        selected=campaignReturnRow;
                        first=std::max(0,selected-visible+1);
                    } else if(page==Screen::encounters)switchTo(Screen::mods);
                    else if(page==Screen::attackGroup) {
                        const auto group=std::to_string(openGroup);
                        switchTo(Screen::attacks);
                        selectRow([&](const Row& r){return r.action==Action::attackGroup && r.wave==group;});
                    } else if(page==Screen::attacks || page==Screen::phases) {
                        const auto from=page==Screen::attacks?Action::attacks:Action::phases;
                        switchTo(Screen::debug);
                        selectRow([&](const Row& r){return r.action==from;});
                    }
                    else if(page==Screen::mods)switchTo(Screen::debug);
                    else if(page==Screen::settings || page==Screen::error)switchTo(returnPage);
                    else switchTo(Screen::home);
                    break;
                default:break;
                }
            } catch(const std::exception& e) {
                error=e.what(); returnPage=paused?Screen::pause:Screen::home; switchTo(Screen::error);
            }
        }
        return {};
    }
};
}
LaunchChoice showLauncher(const fs::path& mod,const fs::path& defaults,const std::string& error,bool openDebug) {
    bool unused=false;
    auto choice=Menu(mod,defaults,false,error,openDebug).choose(unused);
    choice.invincible=sessionInvincibility;
    if(choice.action==LaunchAction::debugBattle || choice.action==LaunchAction::debugAudience)
        choice.difficulty=debugDifficulty;
    return choice;
}
PauseChoice showPause(const fs::path& mod,const fs::path& defaults) {
    bool resume=false;
    auto result=Menu(mod,defaults,true,"").choose(resume);
    if(resume)return PauseChoice::resume;
    return result.action==LaunchAction::quit?PauseChoice::quit:PauseChoice::title;
}
