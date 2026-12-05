#include "name_entry.hpp"
#include "input.hpp"
#include "platform.hpp"
#include "profile.hpp"
#include "presence.hpp"
#include "settings.hpp"
#include "text_render.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <string_view>

void drawPlayerName(lua_State* L,const std::string& name,float x,int y,float scale,const Vector2* offsets) {
    const int fontSize=static_cast<int>(std::round(fontLineSpacing(L,"uidialog")*scale));
    for(size_t i=0,index=0;i<name.size();++index) {
        int count=0;
        GetCodepointNext(name.c_str()+i,&count);
        std::string glyph=name.substr(i,count);
        i+=count;
        const auto shift=offsets && index<9?offsets[index]:Vector2{};
        drawCaptionFont(L,glyph.c_str(),int(std::round(x+shift.x*scale)),y+int(std::round(shift.y*scale)),
                        fontSize,"uidialog",WHITE,2);
        x+=captionGlyphAdvance(L,glyph,"uidialog",2)*scale;
    }
}
namespace {
size_t nameUnits(const std::string& name) {
    size_t units=0;
    for(size_t i=0;i<name.size();) {
        int bytes;
        units+=GetCodepointNext(name.c_str()+i,&bytes)>0xffff?2:1;
        i+=bytes;
    }
    return units;
}
void eraseLast(std::string& name) {
    if(name.empty()) return;
    size_t start=name.size()-1;
    while(start && (static_cast<unsigned char>(name[start])&0xc0)==0x80) --start;
    name.erase(start);
}
constexpr std::array<std::string_view,8> rows={
    "ABCDEFG","HIJKLMN","OPQRSTU","VWXYZ","abcdefg","hijklmn","opqrstu","vwxyz"
};
constexpr int footer=8,quit=0,erase=1,done=2;
constexpr Color selectedColor{255,255,0,255};

struct NameResponse {std::string_view name,text; bool forbidden=false;};
constexpr NameResponse responses[]={
    {"lukark","Hey, that's my name!\nDon't copy me.",true},{"rtl","Still my name, dude.",true},
    {"rhenao","The basis name."},{"rhenaud","My real name.",true},
    {"uduu","(Broken) The path to victory. Go to\nthe 2nd map. Real name: UDUUL"},
    {"thefail","(Broken) DO 3 BARREL ROLLS!!!"},{"exception","(Broken) It's me."},
    {"fugitive","(Broken) *flees*\n/me flees"},{"four","4"},{"outbounds","Go behind that dog!"},
    {"soulless","They shall fall, one\nafter another."},{"notfound","404"},{"404","Name not found."},
    {"cyf","The true name.\nUTPRmaster FTW!"},
    {"credits","RhenaudTheLukark and lvkuln.\nThat's it, I think."},
    {"mmmmmmmmm","You just want to watch\nthe engine burn."},{"wwwwwwwww","You just want to watch\nthe engine burn."},
    {"undertale","Without this game,\nthis wouldn't exist."},{"frisk","That'll do nothing here."},
    {"chara","Classic af. Your \"The true name.\"\nis in another castle."},
    {"undyne","It's not like you'll\nfind her, anyway."},{"alphys","Chances to see\nher: 0%."},
    {"asgore","Goatdad can't kill\nyou here."},{"toriel","Goatmom can't help\nyou here."},
    {"papyrus","HAVING MORE THAN\n6 CHARACTERS HELPS!"},{"sans","no bad time for ya."},
    {"asriel","If that's your\nchoice..."},{"flowey","You sadist."}
};

struct Assets {
    std::array<Texture2D,3> buttons{};
    Sound move{},select{},finish{};
    explicit Assets(const std::filesystem::path& defaults) {
        constexpr const char* files[]={"Quit","Backspace","Done"};
        for(size_t i=0;i<buttons.size();++i)
            buttons[i]=LoadTexture((applicationDirectory()/"assets"/"NameEntry"/(std::string(files[i])+".png")).u8string().c_str());
        if(IsAudioDeviceReady()) {
            auto load=[](const std::filesystem::path& file) {
                return std::filesystem::is_regular_file(file)?LoadSound(file.u8string().c_str()):Sound{};
            };
            move=load(defaults/"Sounds/menumove.wav");
            select=load(defaults/"Sounds/menuconfirm.wav");
            finish=load(defaults.parent_path()/"Mods/@Title/Sounds/intro_holdup.ogg");
        }
    }
    ~Assets() {
        for(auto button:buttons) if(button.id) UnloadTexture(button);
        for(auto sound:{move,select,finish}) if(IsSoundValid(sound)) UnloadSound(sound);
    }
};
void play(Sound sound) {
    if(!IsSoundValid(sound)) return;
    SetSoundVolume(sound,categoryVolume(AudioCategory::sound));
    PlaySound(sound);
}
struct Cursor {
    int row=0,col=0;
    void horizontal(int delta) {
        const int count=row==footer?3:static_cast<int>(rows[row].size());
        col=(col+delta+count)%count;
    }
    void vertical(int delta) {
        if(row==footer) {
            col*=3;
            row=delta>0?0:7;
            if(col>=static_cast<int>(rows[row].size())) --row;
            return;
        }
        do {
            row=(row+delta+9)%9;
            if(row==footer) {
                col=col<2?quit:col<5?erase:done;
                return;
            }
        } while(col>=static_cast<int>(rows[row].size()));
    }
};
enum class Phase { edit, confirm, fade };
struct Entry {
    Phase phase=Phase::edit;
    Cursor cursor;
    std::string name,instruction;
    bool forbidden=false,alternate;
    float scale=1,fade=0;
    std::array<Vector2,61> offsets{}; // 52 keyboard glyphs and up to nine name glyphs.
    bool shakeFrame=true;
    explicit Entry(bool alt):instruction(alt?"GIV HMI A NAME!!!":uiText("Name the fallen human.","Дай имя упавшему человеку.")),alternate(alt) {}

    void ask() {
        phase=Phase::confirm;cursor={footer,quit};scale=1;
        std::string key=name;
        for(auto& c:key) if(c>='A' && c<='Z') c=static_cast<char>(c-'A'+'a');
        auto it=std::find_if(std::begin(responses),std::end(responses),[&](const auto& r){return r.name==key;});
        forbidden=it!=std::end(responses) && it->forbidden;
        instruction=it!=std::end(responses)?it->text:alternate?"LAL GUD???":uiText("Is this name correct?","Оставить это имя?");
    }
    void editAgain() {
        phase=Phase::edit;cursor={footer,done};scale=1;
        instruction=alternate?"QWIK QWIK QWIK!!!":uiText("Name the fallen human.","Дай имя упавшему человеку.");
    }
    void draw(lua_State* L,const Assets& assets) {
        if(shakeFrame) for(auto& shift:offsets) {
            const float angle=GetRandomValue(0,359)*DEG2RAD;
            shift={std::sin(angle),std::cos(angle)};
        }
        shakeFrame=!shakeFrame;
        float zoom=std::min(GetScreenWidth()/640.f,GetScreenHeight()/480.f);
        Vector2 offset{(GetScreenWidth()-640*zoom)/2,(GetScreenHeight()-480*zoom)/2};
        BeginDrawing();ClearBackground(BLACK);
        BeginMode2D(Camera2D{offset,{0,0},0,zoom});
        auto caption=[&](const char* text,int x,int y,Color tint,int size=0,float spacing=2.f) {
            drawCaptionFont(L,text,x,y,size,"uidialog",tint,spacing);
        };
        const int inset=static_cast<int>(battleFontTopInset(L,"uidialog"));
        int promptWidth=measureCaptionFont(L,instruction.c_str(),0,"uidialog",2);
        caption(instruction.c_str(),std::min(160,632-promptWidth),56+inset,WHITE);
        const int fontSize=static_cast<int>(std::round(fontLineSpacing(L,"uidialog")*scale));
        const int width=measureCaptionFont(L,name.c_str(),fontSize,"uidialog",2);
        float nameX=320-width/2.f;
        int nameY=95+inset+int((scale-1)*width/(3*scale));
        drawPlayerName(L,name,nameX,nameY,scale,phase==Phase::edit?nullptr:offsets.data()+52);
        if(phase==Phase::edit) {
            int index=0;
            for(int r=0;r<footer;++r) {
                float x=120;
                int y=146+inset+(r%4)*29+(r>=4?120:0);
                for(int col=0;col<static_cast<int>(rows[r].size());++col) {
                    const char glyph[]={rows[r][col],0};
                    auto shift=offsets[index++];
                    caption(glyph,int(std::round(x+shift.x)),y+int(std::round(shift.y)),
                            cursor.row==r && cursor.col==col?selectedColor:WHITE);
                    x+=measureCaptionFont(L,glyph,0,"uidialog")+52.2f;
                }
            }
        }
        constexpr int left[]={119,240,440},top[]={406,408,408};
        for(int i=0;i<3;++i) {
            if(phase!=Phase::edit && (i==erase || (i==done && forbidden))) continue;
            auto tint=cursor.row==footer && cursor.col==i?selectedColor:WHITE;
            if(assets.buttons[i].id && activeSettings().language==Language::English) DrawTexture(assets.buttons[i],left[i],top[i],tint);
            else caption(i==quit?uiText("Quit","Назад"):i==erase?uiText("Backspace","Стереть"):uiText("Done","Готово"),left[i],top[i],tint);
        }
        if(phase==Phase::fade) DrawRectangle(0,0,640,480,Fade(WHITE,fade));
        EndMode2D();EndDrawing();
    }
};
}
LaunchChoice enterPlayerName(lua_State* L,Music menuMusic,const std::filesystem::path& defaults,bool alternate,
                             const std::string* previousName) {
    Entry entry(alternate);
    if(previousName) entry.name=*previousName;
    Assets assets(defaults);
    const auto& prefs=activeSettings();
    utpr::input::Frame input;
    input.sample(utpr::input::pollButtons(true),true);
    auto pressed=[&](const char* action){return input.action(action,prefs.wasd)==1;};
    while(!WindowShouldClose()) {
        tickDiscord(); updateMasterVolume();
        if(IsMusicValid(menuMusic)) UpdateMusicStream(menuMusic);
        entry.draw(L,assets);
        input.sample(utpr::input::pollButtons(true));
        const bool accept=pressed("Confirm")||IsKeyPressed(KEY_KP_ENTER);
        const int dx=int(pressed("Right"))-int(pressed("Left"));
        const int dy=int(pressed("Down"))-int(pressed("Up"));
        if(entry.phase!=Phase::edit) {
            entry.scale=std::min(3.f,entry.scale+.01f);
            if(entry.phase==Phase::fade) {
                entry.fade=std::min(1.f,entry.fade+.003f);
                if(entry.fade>=1 && !(IsSoundValid(assets.finish) && IsSoundPlaying(assets.finish)))
                    return {LaunchAction::world,{},{},entry.name};
            } else if(accept) {
                play(assets.select);
                if(entry.cursor.col==quit) entry.editAgain();
                else if(previousName) {
                    renameTitleSlot(*previousName,entry.name);
                    return {LaunchAction::title,{}};
                } else {
                    if(IsMusicValid(menuMusic)) StopMusicStream(menuMusic);
                    play(assets.finish);entry.phase=Phase::fade;
                }
            } else if(dx && !entry.forbidden) {
                entry.cursor.col=entry.cursor.col==quit?done:quit;play(assets.move);
            }
        } else if(dy) {
            entry.cursor.vertical(dy);play(assets.move);
        } else if(dx) {
            entry.cursor.horizontal(dx);play(assets.move);
        } else if(pressed("Cancel") || IsKeyPressed(KEY_BACKSPACE)) {
            eraseLast(entry.name);
            play(assets.move);
        } else if(IsKeyPressed(KEY_ESCAPE)) {
            return {LaunchAction::title,{}};
        } else if(accept) {
            play(assets.select);
            auto cursor=entry.cursor;
            if(cursor.row!=footer) {
                while(nameUnits(entry.name)>=9) eraseLast(entry.name);
                entry.name+=rows[cursor.row][cursor.col];
            } else if(cursor.col==quit) return {LaunchAction::title,{}};
            else if(cursor.col==erase) eraseLast(entry.name);
            else if(!entry.name.empty()) entry.ask();
        }
    }
    return {};
}
