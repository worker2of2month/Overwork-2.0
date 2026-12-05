#include "intro.hpp"
#include "png_image.hpp"
#include "battle.hpp"
#include "input.hpp"
#include "name_entry.hpp"
#include "platform.hpp"
#include "presence.hpp"
#include "profile.hpp"
#include "settings.hpp"
#include "text_render.hpp"
#include <lua.hpp>
#include <pugixml.hpp>
#include <raylib.h>
#include <algorithm>
#include <array>
#include <cctype>
#include <cmath>
#include <cstdlib>
#include <fstream>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

namespace {
namespace fs=std::filesystem;
enum class Scroll { none, up, down, left, right };
struct Page {
    std::string image,text,direct;
    Scroll effect;
};
std::vector<Page> readPages() {
    const char* overrideDir=std::getenv("UTPR_OVERWORLD_ASSETS");
    auto dir=overrideDir && *overrideDir?fs::u8path(overrideDir):applicationDirectory()/"ow-assets";
    auto file=dir/"Intro.xml";
    if(!fs::is_regular_file(file)) file=applicationDirectory()/"assets/Intro.xml";
    std::ifstream in(file,std::ios::binary);
    pugi::xml_document doc;
    if(!doc.load(in)) throw std::runtime_error("Cannot read intro pages: "+file.u8string());
    std::vector<Page> pages;
    for(auto node:doc.child("intro").children("page")) {
        std::string effect=node.attribute("effect").value();
        std::transform(effect.begin(),effect.end(),effect.begin(),[](unsigned char c){return char(std::toupper(c));});
        static const std::map<std::string,Scroll> effects={{"",Scroll::none},{"NONE",Scroll::none},
            {"SCROLLUP",Scroll::up},{"SCROLLDOWN",Scroll::down},{"SCROLLLEFT",Scroll::left},{"SCROLLRIGHT",Scroll::right}};
        auto it=effects.find(effect);
        if(it==effects.end()) throw std::runtime_error("Unknown intro scroll: "+effect);
        const char* text=uiText(node.child_value(),node.attribute("ru").as_string(node.child_value()));
        pages.push_back({node.attribute("image").value(),text,node.attribute("direct").value(),it->second});
    }
    if(pages.empty()) throw std::runtime_error("No pages in "+file.u8string());
    return pages;
}
bool continuesImage(const Page& previous,const Page& next) {
    if(next.direct=="Y") return true;
    return next.direct!="N" && previous.image==next.image;
}
struct Media {
    fs::path title,defaults;
    std::map<fs::path,Texture2D> pictures;
    std::map<std::string,Sound> sounds;
    Music music{};
    Media(const fs::path& mod,const fs::path& common):title(mod),defaults(common) {}
    void startIntroMusic() {
        auto file=title/"Audio/mus_intro.ogg";
        if(IsAudioDeviceReady() && fs::is_regular_file(file)) {
            music=LoadMusicStream(file.u8string().c_str());
            if(IsMusicValid(music)) {
                music.looping=true;
                SetMusicVolume(music,.75f*categoryVolume(AudioCategory::music));
                PlayMusicStream(music);
            }
        }
    }
    ~Media() {
        for(auto& [key,picture]:pictures) if(picture.id) UnloadTexture(picture);
        for(auto& [key,sound]:sounds) if(IsSoundValid(sound)) UnloadSound(sound);
        if(IsMusicValid(music)) UnloadMusicStream(music);
    }
    Texture2D picture(const fs::path& relative) {
        return textureFile(title/"Sprites"/relative);
    }
    Texture2D textureFile(const fs::path& file) {
        auto [it,added]=pictures.try_emplace(file);
        if(added && fs::is_regular_file(file)) it->second=loadSpriteTexture(file);
        return it->second;
    }
    Sound play(const std::string& name,float volume=1,AudioCategory category=AudioCategory::sound) {
        if(!IsAudioDeviceReady()) return {};
        auto [it,added]=sounds.try_emplace(name);
        if(added) {
            for(const auto& root:{title,defaults}) {
                for(const char* ext:{".wav",".ogg"}) {
                    auto file=root/"Sounds"/fs::u8path(name+ext);
                    if(fs::is_regular_file(file)) {it->second=LoadSound(file.u8string().c_str());break;}
                }
                if(IsSoundValid(it->second)) break;
            }
        }
        if(IsSoundValid(it->second)) {
            SetSoundVolume(it->second,volume*categoryVolume(category));
            PlaySound(it->second);
        }
        return it->second;
    }
};
int playTextSound(lua_State* L) {
    auto* media=static_cast<Media*>(lua_touserdata(L,lua_upvalueindex(1)));
    const char* name=luaL_checkstring(L,1);
    const bool voice=std::string_view(name).substr(0,7)=="Voices/";
    try {media->play(name,1,voice?AudioCategory::voice:AudioCategory::sound);return 0;}
    catch(const std::exception& error) {lua_pushstring(L,error.what());}
    return lua_error(L);
}
void call(lua_State* L,int args,int results=0) {
    if(lua_pcall(L,args,results,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
}
void initTitleText(lua_State* L,Media& media) {
    lua_pushstring(L,media.title.u8string().c_str());lua_setglobal(L,"UTPRModRoot");
    lua_pushstring(L,media.defaults.u8string().c_str());lua_setglobal(L,"UTPRDefaultRoot");
    registerDialogue(L);
    lua_newtable(L);lua_pushlightuserdata(L,&media);lua_pushcclosure(L,playTextSound,1);
    lua_setfield(L,-2,"PlaySound");lua_setglobal(L,"Audio");
}
void initNarration(lua_State* L,const std::vector<Page>& pages) {
    lua_getglobal(L,"CreateText");
    lua_createtable(L,static_cast<int>(pages.size()),0);
    for(size_t i=0;i<pages.size();++i) {
        auto text="[font:uidialog][waitall:2]"+pages[i].text;
        lua_pushlstring(L,text.data(),text.size());lua_rawseti(L,-2,i+1);
    }
    lua_createtable(L,2,0);lua_pushinteger(L,120);lua_rawseti(L,-2,1);
    lua_pushnumber(L,162-battleFontTopInset(L,"uidialog"));lua_rawseti(L,-2,2);
    lua_pushinteger(L,400);lua_pushliteral(L,"Intro");call(L,4,1);
    useCaptionOrigin(L,-1);
    lua_getfield(L,-1,"HideBubble");call(L,0);
    lua_pushliteral(L,"none");lua_setfield(L,-2,"progressmode");
    // Keep the text object on this private state's stack until the scene ends.
}
void beginFrame() {
    const float zoom=std::min(GetScreenWidth()/640.f,GetScreenHeight()/480.f);
    Vector2 offset{(GetScreenWidth()-640*zoom)/2,(GetScreenHeight()-480*zoom)/2};
    BeginDrawing();ClearBackground(BLACK);BeginMode2D({offset,{0,0},0,zoom});
}
bool skipPressed() {
    if(IsKeyPressed(KEY_F4)) return false;
    if(GetKeyPressed()) return true;
    for(int mouse=0;mouse<=MOUSE_BUTTON_BACK;++mouse) if(IsMouseButtonPressed(mouse)) return true;
    return GetGamepadButtonPressed()!=GAMEPAD_BUTTON_UNKNOWN;
}
struct Pan {
    Vector2 from{},to{};
    float distance=0,progress=0;
    double elapsed=0;
    Pan(Scroll direction,Texture2D image,bool masked) {
        const float top=masked?56.f:0.f,left=masked?120.f:0.f;
        const float width=masked?400.f:640.f,height=masked?220.f:480.f;
        from=to={(640-image.width)/2.f,(480-image.height)/2.f};
        if(direction==Scroll::none) return;
        if(direction==Scroll::up || direction==Scroll::down) {
            distance=image.height-height;
            from.y=top-distance;to.y=top;
            if(direction==Scroll::down) std::swap(from,to);
        } else {
            distance=image.width-width;
            from.x=left;to.x=left-distance;
            if(direction==Scroll::right) std::swap(from,to);
        }
        if(distance<0) throw std::runtime_error("Intro image is smaller than the scroll area");
    }
    void advance(double dt) {
        elapsed+=dt;
        if(elapsed>=4) progress=std::min(distance,progress+1);
    }
    Vector2 position() const {
        const float t=distance>0?progress/distance:0;
        return {from.x+(to.x-from.x)*t,from.y+(to.y-from.y)*t};
    }
};
enum class Phase { fadeIn, narrate, hold, fadeMusic };
LaunchChoice savedGameMenu(lua_State* L,Media& media,Music music,bool alternate) {
    const SavePreview slot=readTitleSlot();
    const auto time=slot.timeLabel(),level=(alternate?"VL":"LV")+std::to_string(slot.level);
    const int timeX=std::min(450,500-measureCaptionFont(L,time.c_str(),0,"uidialog",2));
    auto picture=[&](const char* name) {
        auto image=media.textureFile(applicationDirectory()/"assets/SaveMenu"/(std::string(name)+".png"));
        if(!image.id) throw std::runtime_error(std::string("Missing save menu image: ")+name);
        return image;
    };
    auto frame=picture("Frame"),reset=picture("ResetExample");
    const std::array<Texture2D,5> buttons={picture("Continue"),picture("Reset"),picture("ChangeName"),
                                           picture("No"),picture("Yes")};
    constexpr Vector2 centers[]={{225,235},{384,236},{300,280},{153,417},{440,417}};
    const int inset=int(battleFontTopInset(L,"uidialog"));
    const int width=measureCaptionFont(L,slot.name.c_str(),0,"uidialog",2);
    auto caption=[&](const std::string& value,int x,int y) {
        drawCaptionFont(L,value.c_str(),x,y+inset,0,"uidialog",WHITE,2);
    };
    enum class Screen { slot, confirm, fading };
    Screen screen=Screen::slot;
    int choice=0;
    float scale=1,fade=0;
    bool shake=true;
    std::array<Vector2,9> offsets{};
    Sound finish{};
    utpr::input::Frame input;
    input.sample(utpr::input::pollButtons(true),true);
    while(!WindowShouldClose()) {
        const auto& prefs=activeSettings();
        tickDiscord(); updateMasterVolume();
        if(IsMusicValid(music)) UpdateMusicStream(music);
        beginFrame();
        if(screen==Screen::slot) {
            DrawTexture(frame,0,0,WHITE);
            DrawRectangle(150,450,340,13,BLACK);
            const char* credits="UTPRmaster / RhenaudTheLukark";
            int creditWidth=measureCaptionFont(L,credits,14,"uidialog");
            drawCaptionFont(L,credits,(640-creditWidth)/2,450,14,"uidialog",{133,133,133,255});
            caption(slot.name,140,115);caption(level,320,115);caption(time,timeX,115);
            caption(slot.locationLabel(prefs.language==Language::Russian),140,155);
        } else {
            DrawTexture(reset,0,0,WHITE);
            scale=std::min(3.f,scale+.01f);
            if(shake) for(auto& shift:offsets) {
                const float angle=GetRandomValue(0,359)*DEG2RAD;
                shift={std::sin(angle),std::cos(angle)};
            }
            shake=!shake;
            drawPlayerName(L,slot.name,249-(scale-1)*width/2,130+inset+int((scale-1)*width/6),scale,offsets.data());
        }
        const int first=screen==Screen::slot?0:3,last=screen==Screen::slot?3:5;
        for(int i=first;i<last;++i) {
            auto button=buttons[i];
            Color tint=i-first==choice?Color{255,255,0,255}:WHITE;
            if(prefs.language==Language::Russian) {
                const char* labels[]={"Продолжить","Сброс","Сменить имя","Нет","Да"};
                int w=measureCaptionFont(L,labels[i],24,"uidialog");
                drawCaptionFont(L,labels[i],int(centers[i].x)-w/2,int(centers[i].y)-12,24,"uidialog",tint);
            } else DrawTexture(button,int(centers[i].x)-button.width/2,int(centers[i].y)-button.height/2,tint);
        }
        if(screen==Screen::fading) {
            fade=std::min(1.f,fade+.003f);
            DrawRectangle(0,0,640,480,Fade(WHITE,fade));
        }
        EndMode2D();EndDrawing();
        if(screen==Screen::fading) {
            if(fade>=1 && !(IsSoundValid(finish) && IsSoundPlaying(finish)))
                return {LaunchAction::world,{},{},slot.name};
            continue;
        }
        input.sample(utpr::input::pollButtons(true));
        auto pressed=[&](const char* action) {return input.action(action,prefs.wasd)==1;};
        const bool horizontal=pressed("Left")||pressed("Right");
        const bool vertical=pressed("Up")||pressed("Down");
        const bool confirm=pressed("Confirm")||IsKeyPressed(KEY_KP_ENTER);
        if(screen==Screen::slot) {
            if(IsKeyPressed(KEY_ESCAPE)) return {LaunchAction::title,{}};
            if(horizontal && choice<2) choice=1-choice;
            if(vertical) choice=choice==2?0:2;
            else if(confirm) {
                if(choice==0) return {LaunchAction::resume,{}};
                if(choice==2) return enterPlayerName(L,music,media.defaults,alternate,&slot.name);
                screen=Screen::confirm;choice=0;scale=1;
            }
        } else if(horizontal) choice=1-choice;
        else if(IsKeyPressed(KEY_ESCAPE)||pressed("Cancel")||(confirm && choice==0)) {screen=Screen::slot;choice=0;}
        else if(confirm) {
            if(IsMusicValid(music)) StopMusicStream(music);
            finish=media.play("intro_holdup");
            screen=Screen::fading;
        }
    }
    return {};
}
void playIntro(lua_State* L,Media& media) {
    const auto pages=readPages();
    initNarration(L,pages);
    media.startIntroMusic();
    auto mask=media.picture("Intro/mask.png");
    auto pageImage=[&](size_t index) {
        auto texture=media.picture(fs::path("Intro")/fs::u8path(pages[index].image+".png"));
        if(!texture.id) throw std::runtime_error("Missing intro image: "+pages[index].image);
        return texture;
    };
    size_t index=0;
    auto image=pageImage(index);
    Pan pan(pages[index].effect,image,mask.id!=0);
    Phase phase=Phase::fadeIn;
    double elapsed=pages.front().direct=="Y"?.5:0;
    bool sameImage=false;
    while(!WindowShouldClose()) {
        tickDiscord(); updateMasterVolume();
        const double dt=GetFrameTime();
        if(IsMusicValid(media.music)) UpdateMusicStream(media.music);
        elapsed+=dt;
        float alpha=1;
        if(phase!=Phase::fadeMusic) stepDialogue(L,dt);
        if(phase==Phase::fadeIn) {
            alpha=sameImage?1:float(std::min(1.,elapsed*2));
            if(alpha>=1) {phase=Phase::narrate;elapsed=0;}
        } else if(phase==Phase::narrate) {
            pan.advance(dt);
            lua_getfield(L,-1,"lineComplete");
            bool complete=lua_toboolean(L,-1)!=0;lua_pop(L,1);
            if(complete && pan.progress>=pan.distance) {
                sameImage=index+1<pages.size() && continuesImage(pages[index],pages[index+1]);
                phase=Phase::hold;elapsed=0;
            }
        } else if(phase==Phase::hold) {
            if(!sameImage) alpha=float(std::clamp((1.75-elapsed)/.75,0.,1.));
            if(elapsed>=1.75) {
                elapsed=0;
                if(++index==pages.size()) phase=Phase::fadeMusic;
                else {
                    image=pageImage(index);pan=Pan(pages[index].effect,image,mask.id!=0);
                    lua_getfield(L,-1,"NextLine");call(L,0);
                    phase=Phase::fadeIn;
                }
            }
        } else {
            if(elapsed>=1) break;
            if(IsMusicValid(media.music)) SetMusicVolume(media.music,float(1-elapsed)*categoryVolume(AudioCategory::music));
        }
        beginFrame();
        if(phase!=Phase::fadeMusic) {
            DrawTextureV(image,pan.position(),Fade(WHITE,alpha));
            if(mask.id) DrawTexture(mask,(640-mask.width)/2,(480-mask.height)/2,WHITE);
            drawDialogueLayer(L,{"Intro"});
        }
        EndMode2D();EndDrawing();
        if(skipPressed()) break;
    }
    if(IsMusicValid(media.music)) StopMusicStream(media.music);
    for(auto& entry:media.sounds) if(IsSoundValid(entry.second)) StopSound(entry.second);
}
}

LaunchChoice showNewGame(const fs::path& titleMod,const fs::path& defaults,Music menuMusic,bool alternate) {
    Media media(titleMod,defaults);
    std::unique_ptr<lua_State,decltype(&lua_close)> state(luaL_newstate(),lua_close);
    if(!state) throw std::bad_alloc();
    auto* L=state.get();
    initTitleText(L,media);
    bool openSlot=hasOverworldSave();
    if(!openSlot) playIntro(L,media);
    if(WindowShouldClose()) return {};
    const auto prompt=media.picture("Press Enter or Z.png");
    const char* brand="UTPRmaster";
    int width=measureCaptionFont(L,brand,92,"uidialog");
    while(!WindowShouldClose()) {
        Sound noise=openSlot?Sound{}:media.play("intro_noise",.75f);
        double blink=0;
        while(!openSlot && !WindowShouldClose()) {
            tickDiscord(); updateMasterVolume();
            bool waiting=IsSoundValid(noise) && IsSoundPlaying(noise);
            if(!waiting) blink+=GetFrameTime();
            beginFrame();
            drawCaptionFont(L,brand,(640-width)/2,184,92,"uidialog",WHITE);
            if(!waiting && static_cast<int>(blink)%2==0) {
                if(prompt.id && activeSettings().language==Language::English) DrawTexture(prompt,320-prompt.width/2,360-prompt.height/2,WHITE);
                else {
                    const char* text=uiText("Press Enter or Z","Нажми Enter или Z");
                    drawCaptionFont(L,text,(640-measureCaptionFont(L,text,18,"uidialog"))/2,355,18,"uidialog",WHITE);
                }
            }
            EndMode2D();EndDrawing();
            if(IsKeyPressed(KEY_ESCAPE)) return {LaunchAction::title,{}};
            if(IsKeyPressed(KEY_ENTER)||IsKeyPressed(KEY_KP_ENTER)||IsKeyPressed(KEY_Z)) break;
        }
        if(WindowShouldClose()) return {};
        if(IsSoundValid(noise)) StopSound(noise);
        if(IsMusicValid(menuMusic)) PlayMusicStream(menuMusic);
        openSlot=false;
        auto result=hasOverworldSave()?savedGameMenu(L,media,menuMusic,alternate):enterPlayerName(L,menuMusic,defaults,alternate);
        if(result.action!=LaunchAction::title) return result;
        if(IsMusicValid(menuMusic)) StopMusicStream(menuMusic);
    }
    return {};
}
