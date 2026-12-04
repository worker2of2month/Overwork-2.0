#include <lua.hpp>
#include "png_image.hpp"
#include "text_render.hpp"
#include <rlgl.h>
#include "travel.hpp"
#include "death.hpp"
#include "script.hpp"
#include "battle.hpp"
#include "battle_message.hpp"
#include "platform.hpp"
#include "masks.hpp"

#include <algorithm>
#include <array>
#include <charconv>
#include <cmath>
#include <cctype>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <limits>
#include <map>
#include <new>
#include <optional>
#include <random>
#include <pugixml.hpp>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
namespace fs = std::filesystem;
constexpr const char* textType = "utpr.text";
constexpr double letterFrames=60.0/20.0;
char sceneKey;
struct Glyph {
    Rectangle rect{};
    float rise = 0;
};
struct FontData {
    std::map<std::string, Glyph> glyphs;
    std::string family;
    fs::path image;
    Texture2D texture{};
    Color color = WHITE;
    float spacing = 3, lineHeight = 18, baseline = 12;
    std::string voice;
};
struct Token { std::string glyph, command, arg, tag; bool printable = true; size_t units=1; };
struct Letter {
    std::string glyph, effect;
    FontData* font;
    Rectangle source;
    float x, y, intensity;
    LetterTint color;
    float glyphScale=1;
    size_t sourceIndex=0;
};
struct LetterMotion {
    Vector2 line{},individual{};
    double elapsed=0;
    int frames=0,twitchAt=-1;
};
struct SpeechBubble {
    fs::path image;
    std::string side;
    Rectangle region{};
    float insetX=0,insetTop=0,insetBottom=0,wrap=0;
    Texture2D texture{};
};
template<class Path> struct MugshotSequence {
    std::vector<Path> frames;
    Path rest;
    double period=.2;
};
using Mugshot=MugshotSequence<std::string>;
struct Text {
    int ref = LUA_NOREF, revision = 0;
    bool removed = false, visible = true, initialized = false, battle = false, bubble = true;
    bool gameOver = false;
    bool luaGlyphOrigin=false;
    bool hudText=false, compactHudSpaces=false, hudBacking=false;
    Vector2 contentOffset{};
    bool deleteWhenFinished = true, paused = false, noSkip = false;
    bool blockAdvance=false;
    int instant = 0; // 1 skips inline commands, 2 runs them. Both reveal glyphs immediately.
    size_t page = 0, cursor = 0, shown = 0;
    double delay = 0, period = letterFrames, autoFrames = 60, autoElapsed = 0;
    float x = 0, y = 0, sx = 1, sy = 1, maxWidth = 160, bubbleHeight = -1;
    float anchorX = .5f, anchorY = .5f, width = 0, height = 0, intensity = 1;
    bool tintSet = false, alphaSet = false, tailPercent = true, tailCentered=true;
    float tailPosition = .5f;
    LetterTint tint{1,1,1,1}, defaultTint=tint, currentTint=tint, fontTint=tint;
    std::string mode = "auto", layer = "BelowPlayer", font = "monster", effect = "none";
    std::string voice, defaultVoice, waitKey, tail = "none";
    std::vector<std::string> pages;
    std::vector<Token> tokens;
    std::vector<Letter> letters;
    std::shared_ptr<LetterSprites> sprites;
    std::shared_ptr<TextContainer> container;
    std::vector<LetterMotion> motion;
    std::string lineEffect;
    float lineIntensity=1;
    double effectTime=0;
    int effectFrame=0,nextTwitch=24;
    size_t sourceLength=0;
    SpeechBubble* speech=nullptr;
    float speechGrowth=0;
    int speechAnchor=LUA_NOREF;
    Vector2 bubbleAnchor{};
    std::string speechPrefix;
    bool speechMuted=false;
    bool encounterCaption=false;
    bool indentWrappedLines=false;
    bool advanceGroup=false,finished=false,individualEffects=false;
    bool overworldDialog=false;
    bool choiceQuestion=false;
    std::vector<Mugshot> pageFaces;
    MugshotSequence<fs::path> face;
    double faceTime=0;
};
struct Scene {
    bool encounterFrozen=false;
    std::vector<int> refs;
    std::map<std::pair<fs::path,std::string>, FontData> fonts;
    fs::path defaultRoot;
    std::map<std::string, FontData> bundledFonts;
    std::map<std::pair<fs::path,fs::path>,SpeechBubble> bubbles;
    std::map<fs::path,Texture2D> portraits;
    std::map<std::string,Texture2D> bubbleParts;
    std::vector<Text*> speakers;
    Text* battle = nullptr;
    std::mt19937 effectRandom{std::random_device{}()};
    ~Scene() {
        if (IsWindowReady()) {
            for(auto& p:portraits) if(p.second.id) UnloadTexture(p.second);
            for(auto& pair:bundledFonts) if(pair.second.texture.id) UnloadTexture(pair.second.texture);
            for(auto& pair:bubbles) if(pair.second.texture.id) UnloadTexture(pair.second.texture);
            for(auto& pair:bubbleParts) if(pair.second.id) UnloadTexture(pair.second);
            for (auto& pair : fonts) if (pair.second.texture.id) UnloadTexture(pair.second.texture);
        }
    }
};

Scene& scene(lua_State* L) {
    lua_rawgetp(L, LUA_REGISTRYINDEX, &sceneKey);
    auto* s = static_cast<Scene*>(lua_touserdata(L, -1));
    lua_pop(L, 1);
    return *s;
}
bool modeWorld(lua_State* L) {
    lua_getglobal(L,"Event");
    bool exists = !lua_isnil(L,-1);
    lua_pop(L,1);
    return exists;
}
std::string trim(std::string s) {
    auto first = s.find_first_not_of(" \t\r\n");
    if (first == std::string::npos) return {};
    return s.substr(first, s.find_last_not_of(" \t\r\n") - first + 1);
}
double numberArg(const std::string& s, double fallback) {
    char* end;
    double value = std::strtod(s.c_str(), &end);
    return end != s.c_str() && !*end && std::isfinite(value) ? value : fallback;
}
LetterTint normalized(Color color) {
    return {color.r/255., color.g/255., color.b/255., color.a/255.};
}
Color rendered(const LetterTint& c) {
    return {spriteColorByte(c[0]),spriteColorByte(c[1]),spriteColorByte(c[2]),spriteColorByte(c[3])};
}
void selectFontTint(Text& t,const FontData& f) {
    t.fontTint=normalized(f.color);
    t.defaultTint=t.tintSet?t.tint:t.fontTint;
    if(t.alphaSet) t.defaultTint[3]=t.tint[3];
    t.currentTint=t.defaultTint;
}
std::optional<unsigned> hexNumber(const std::string& hex) {
    unsigned value=0;
    const char* end=hex.data()+hex.size();
    auto parsed=std::from_chars(hex.data(),end,value,16);
    if(parsed.ec!=std::errc{} || parsed.ptr!=end) return {};
    return value;
}
std::optional<Color> hexColor(const std::string& hex) {
    auto n=hexNumber(hex);
    if(!n) return {};
    return Color{static_cast<unsigned char>(*n>>16),static_cast<unsigned char>(*n>>8),static_cast<unsigned char>(*n),255};
}
pugi::xml_document readDescriptor(const fs::path& path) {
    std::ifstream file(path,std::ios::binary);
    if(!file) throw std::runtime_error("cannot read "+path.u8string());
    pugi::xml_document doc;
    auto result=doc.load(file);
    if(!result) throw std::runtime_error(path.u8string()+": "+result.description());
    return doc;
}
std::string glyphName(std::string name) {
    static const std::map<std::string,std::string> special={
        {"slash","/"},{"dot","."},{"pipe","|"},{"backslash","\\"},{"colon",":"},{"questionmark","?"},
        {"doublequote","\""},{"asterisk","*"},{"space"," "},{"lt","<"},{"rt",">"},{"ampersand","&"}};
    auto alias=special.find(name);
    return alias==special.end()?name:alias->second;
}
void readFont(FontData& f,const fs::path& descriptor) {
    auto doc=readDescriptor(descriptor);
    auto root=doc.child("font");
    for(auto sprite:root.child("spritesheet").children("sprite")) {
        std::string name=sprite.attribute("name").value();
        auto r=sprite.child("rect"), border=sprite.child("border");
        if(name.empty() || !r) continue;
        Rectangle rect{r.attribute("x").as_float(),r.attribute("y").as_float(),
                       r.attribute("w").as_float(),r.attribute("h").as_float()};
        float rise=border.attribute("w").as_float()-border.attribute("y").as_float();
        f.glyphs[glyphName(name)]={rect,rise};
    }
    auto space=f.glyphs.find(" ");
    if(space==f.glyphs.end()) throw std::runtime_error("font requires a space glyph: "+descriptor.u8string());
    f.baseline=space->second.rect.height;
    f.lineHeight=root.child("linespacing").text().as_float(f.baseline*1.5f);
    f.spacing=root.child("charspacing").text().as_float(3);
    f.color=hexColor(trim(root.child_value("color"))).value_or(WHITE);
    f.voice=trim(root.child_value("voice"));
}
fs::path bundledFontDir() {
    return applicationDirectory()/"assets"/"Fonts";
}
void loadFont(FontData& data,const fs::path& atlas,const fs::path& descriptor) {
    readFont(data,descriptor);
    data.image=atlas;
}
std::string fontKey(std::string name) {
    for(char& c:name) if(c>='A' && c<='Z') c=char(c-'A'+'a');
    return name;
}
fs::path fontFile(const fs::path& folder,const fs::path& relative,const char* extension) {
    fs::path file=relative;
    file+=extension;
    if(fs::is_regular_file(folder/file)) return folder/file;
#ifndef _WIN32
    // Mod authors can mix case in a script and its asset filenames.
    auto directory=folder;
    for(const auto& part:file) {
        if(fs::exists(directory/part)) {directory/=part;continue;}
        const auto key=fontKey(part.u8string());
        fs::path found;
        std::error_code ec;
        for(fs::directory_iterator it(directory,ec),end;it!=end && !ec;it.increment(ec)) {
            const auto& path=it->path();
            if(fontKey(path.filename().u8string())==key && (found.empty() || path<found)) found=path;
        }
        if(found.empty()) return {};
        directory=found;
    }
    if(fs::is_regular_file(directory)) return directory;
#endif
    return {};
}
FontData* findFont(lua_State* L, const std::string& name) {
    Scene& s=scene(L);
    auto path=name;
    std::replace(path.begin(),path.end(),'\\','/');
    path.erase(0,path.find_first_not_of('/'));
    fs::path relative=fs::u8path(path).lexically_normal();
    if(relative.empty() || relative.has_root_path() || std::find(relative.begin(),relative.end(),fs::path(".."))!=relative.end())
        throw std::runtime_error("invalid font name: "+name);
    lua_getglobal(L,"UTPRModRoot");
    fs::path mod=lua_isstring(L,-1)?fs::u8path(lua_tostring(L,-1)):fs::path{};
    lua_pop(L,1);
    if(fontKey(relative.extension().u8string())==".png") relative.replace_extension();
    auto key=std::make_pair(mod,fontKey(relative.generic_u8string()));
    auto cached=s.fonts.find(key);
    if(cached!=s.fonts.end()) return &cached->second;
    FontData data;
    std::vector<fs::path> directories;
    for(const auto& root:{mod,s.defaultRoot})
        if(!root.empty()) directories.push_back(root/"Sprites"/"UI"/"Fonts");
    directories.push_back(bundledFontDir());
    fs::path atlas,descriptor;
    for(const auto& dir:directories) {
        if(atlas.empty()) atlas=fontFile(dir,relative,".png");
        if(descriptor.empty()) descriptor=fontFile(dir,relative,".xml");
        if(!atlas.empty() && !descriptor.empty()) break;
    }
    if(atlas.empty() || descriptor.empty()) return nullptr;
    data.family=key.second;
    loadFont(data,atlas,descriptor);
    return &s.fonts.emplace(std::move(key),std::move(data)).first->second;
}
FontData& font(lua_State* L,const std::string& name) {
    if(auto* loaded=findFont(L,name)) return *loaded;
    throw std::runtime_error("font atlas or descriptor missing: "+name);
}
struct GlyphChoice {
    FontData* font;
    const Glyph* glyph;
    float scale;
};
GlyphChoice selectGlyph(lua_State* L,FontData& selected,const std::string& ch) {
    auto find=[&](FontData& atlas)->GlyphChoice {
        auto it=atlas.glyphs.find(ch);
        return {&atlas,it==atlas.glyphs.end()?nullptr:&it->second,selected.baseline/std::max(1.f,atlas.baseline)};
    };
    auto result=find(selected);
    if(result.glyph || ch.size()!=2 || (static_cast<unsigned char>(ch[0])<0xd0 || static_cast<unsigned char>(ch[0])>0xd4))
        return result;
    auto& bundled=scene(L).bundledFonts;
    auto fromBundle=[&](const std::string& family) {
        auto it=bundled.find(family);
        if(it==bundled.end()) {
            auto base=bundledFontDir()/fs::u8path(family);
            auto atlas=base; atlas+=".png";
            auto descriptor=base; descriptor+=".xml";
            FontData data;
            if(fs::is_regular_file(atlas) && fs::is_regular_file(descriptor))
                loadFont(data,atlas,descriptor);
            it=bundled.emplace(family,std::move(data)).first;
        }
        return find(it->second);
    };
    result=fromBundle(selected.family);
    if(result.glyph) return result;
    auto& dialog=font(L,"uidialog");
    if(&dialog!=&selected) {
        result=find(dialog);
        if(result.glyph) return result;
    }
    return fromBundle("uidialog");
}
void captureEnvironment(lua_State* L) {
    lua_Debug frame;
    for (int level=1; lua_getstack(L,level,&frame); ++level) {
        lua_getinfo(L,"f",&frame);
        for (int i=1;; ++i) {
            auto name = lua_getupvalue(L,-1,i);
            if (!name) break;
            if (std::strcmp(name,"_ENV")==0 && lua_istable(L,-1)) { lua_remove(L,-2); return; }
            lua_pop(L,1);
        }
        lua_pop(L,1);
    }
    lua_pushglobaltable(L);
}
void userDataField(lua_State* L,int obj,const char* key) {
    lua_getuservalue(L,obj); lua_getfield(L,-1,key); lua_remove(L,-2);
}
void fromEnv(lua_State* L,int obj,const char* key) {
    userDataField(L,obj,"owners");
    if (lua_istable(L,-1)) {
        auto* text=static_cast<Text*>(lua_touserdata(L,obj));
        lua_rawgeti(L,-1,text->page+1); lua_remove(L,-2);
    }
    if (!lua_istable(L,-1)) {
        lua_pop(L,1); userDataField(L,obj,"env");
    }
    lua_getfield(L,-1,key); lua_remove(L,-2);
}
void call(lua_State* L,int args,int results=0) {
    if (lua_pcall(L,args,results,0)!=LUA_OK) {
        const char* msg = lua_tostring(L,-1);
        throw std::runtime_error(msg ? msg : "dialogue callback failed");
    }
}
std::vector<std::string> readPages(lua_State* L,int i) {
    std::vector<std::string> result;
    auto append = [&](int index) {
        if (lua_type(L,index)!=LUA_TSTRING) throw std::runtime_error("expected a text string");
        size_t n; auto data=lua_tolstring(L,index,&n);
        result.push_back(utpr::unescapeMessage(std::string_view(data,n)));
    };
    if (lua_istable(L,i)) {
        for (size_t k=1; k<=lua_rawlen(L,i); ++k) {
            lua_rawgeti(L,i,k); append(-1); lua_pop(L,1);
        }
    } else append(i);
    if (result.empty()) throw std::runtime_error("text needs at least one page");
    return result;
}
size_t nextCharacter(const std::string& text,size_t i) {
    size_t end=i+1;
    while (end<text.size() && (static_cast<unsigned char>(text[end])&0xc0)==0x80) ++end;
    return end;
}
std::vector<Token> parse(const std::string& text,bool literal=false) {
    static constexpr std::string_view commands[]={"color","alpha","charspacing","linespacing","starcolor",
        "instant","font","effect","noskip","w","waitall","novoice","next","finished","nextthisnow",
        "noskipatall","waitfor","speed","letters","voice","func","mugshot","music","sound","health","lettereffect","name"};
    std::vector<size_t> close,open;
    if(!literal && text.find('[')!=std::string::npos) {
        close.resize(text.size(),std::string::npos);
        for(size_t i=0;i<text.size();++i) {
            if(text[i]=='[') open.push_back(i);
            else if(text[i]==']' && !open.empty()) {close[open.back()]=i;open.pop_back();}
        }
    }
    std::vector<Token> tokens;
    for (size_t i=0; i<text.size();) {
        if (!close.empty() && text[i]=='[' && close[i]!=std::string::npos) {
            auto end=close[i];
            auto body=std::string_view(text).substr(i+1,end-i-1);
            auto colon=body.find_first_of(":[]");
            auto name=body.substr(0,colon);
            if((colon==body.npos || body[colon]==':') && std::find(std::begin(commands),std::end(commands),name)!=std::end(commands)) {
                Token token;
                token.command=name;
                token.glyph=text.substr(i,end-i+1);
                token.units=2;
                for(unsigned char c:body) if((c&0xc0)!=0x80) token.units+=c>=0xf0?2:1;
                if (colon!=std::string::npos) token.arg=body.substr(colon+1);
                auto suffix=token.arg.rfind(':');
                auto tag=token.arg.substr(suffix==std::string::npos ? 0 : suffix+1);
                if (tag=="skipover" || tag=="skiponly") {
                    token.tag=tag;
                    token.arg.resize(suffix==std::string::npos ? 0 : suffix);
                }
                tokens.push_back(std::move(token));
                i=end+1; continue;
            }
        }
        if(text[i]=='\r' && i+1<text.size() && text[i+1]=='\n') ++i;
        size_t end=nextCharacter(text,i);
        tokens.push_back({text.substr(i,end-i),{},{},{}});
        tokens.back().units=end-i==4?2:1;
        i=end;
    }
    return tokens;
}
float defaultStrength(const std::string& effect) { return effect=="rotate" ? 1.5f : effect=="twitch" ? 2.f : 1.f; }
Vector2 motionOffset(const LetterMotion& m) {return {m.line.x+m.individual.x,m.line.y+m.individual.y};}
void syncLetterLayout(lua_State* L,Text& t) {
    if(!t.sprites) return;
    trimLetterSprites(L,*t.sprites,t.letters.size());
    for(size_t i=0;i<t.letters.size();++i) {
        const auto& g=t.letters[i];
        setLetterLayout(L,*t.sprites,i,{g.font->image,g.font->texture,g.source,
            {g.x,-g.y-g.source.height*g.glyphScale},g.glyphScale,g.color});
        setLetterAppearance(*t.sprites,i,i<t.shown,motionOffset(t.motion[i]));
    }
}
void releaseLetters(lua_State* L,Text& t) {
    if(t.sprites) {trimLetterSprites(L,*t.sprites,0);t.sprites.reset();}
}
void layout(lua_State* L,Text& t) {
    t.letters.clear();
    bool wrap=true;
    if(t.battle || t.encounterCaption) {
        lua_getglobal(L,"autolinebreak");wrap=lua_toboolean(L,-1)!=0;lua_pop(L,1);
    }
    FontData* f=&font(L,t.font);
    float baseline=t.gameOver?0:f->baseline;
    selectFontTint(t,*f);
    auto& color=t.currentTint;
    bool inlineColor=false;
    struct Placement { int letter; float spacing, lineStep; };
    std::vector<Placement> placements;
    std::optional<Color> starColor;
    bool tintChoiceStar=t.choiceQuestion;
    float spacing=f->spacing,extraLine=0;
    std::string effect="none";
    float intensity=1;
    t.lineEffect=t.effect;t.lineIntensity=t.intensity;t.sourceLength=0;
    t.width=0;
    for (auto& tok : t.tokens) {
        size_t sourceIndex=t.sourceLength;
        t.sourceLength+=tok.units;
        if (!tok.command.empty()) {
            auto& arg=tok.arg;
            if (tok.command=="color") {
                inlineColor=!arg.empty();
                auto opacity=color[3];
                if(!inlineColor) color=t.defaultTint;
                else if(auto rgb=hexColor(arg)) color=normalized(*rgb);
                color[3]=opacity;
            }
            else if (tok.command=="alpha") {
                if(arg.empty()) color[3]=t.defaultTint[3];
                else if(auto a=hexNumber(trim(arg)); a && *a<=255) color[3]=*a/255.;
            }
            else if(tok.command=="starcolor") {
                if(auto rgb=hexColor(arg)) starColor=rgb;
            }
            else if (tok.command=="font") {
                f=&font(L,arg); spacing=f->spacing; extraLine=0; selectFontTint(t,*f);
            } else if (tok.command=="charspacing") spacing=static_cast<float>(numberArg(arg,f->spacing));
            else if (tok.command=="linespacing") extraLine=static_cast<float>(numberArg(arg,0));
            else if (tok.command=="lettereffect" || tok.command=="effect") {
                auto comma=arg.find(',');
                auto name=arg.substr(0,comma);
                std::transform(name.begin(),name.end(),name.begin(),[](unsigned char c){return char(std::tolower(c));});
                float amount=comma==std::string::npos?defaultStrength(name):
                    static_cast<float>(numberArg(arg.substr(comma+1),defaultStrength(name)));
                if(tok.command=="effect") {t.lineEffect=std::move(name);t.lineIntensity=amount;}
                else {intensity=amount==0?defaultStrength(name):amount;effect=std::move(name);}
            }
            continue;
        }
        tok.printable=false;
        if(tok.glyph=="\n" || tok.glyph=="\r") {
            tintChoiceStar=false;
            placements.push_back({-1,0,f->lineHeight+extraLine}); continue;
        }
        if(tok.glyph=="\t") {placements.push_back({-2,0,0});continue;}
        auto glyph=selectGlyph(L,*f,tok.glyph);
        if(!glyph.glyph) continue;
        tok.printable=true;
        const auto& g=*glyph.glyph;
        auto index=static_cast<int>(t.letters.size());
        if(t.letters.empty() && !t.battle && !t.encounterCaption && !t.gameOver) baseline=f->baseline;
        t.letters.push_back({tok.glyph,effect,glyph.font,g.rect,0,baseline-(g.rect.height+g.rise)*glyph.scale,intensity,color,glyph.scale});
        // The "* " of a choice belongs to the prompt, even when a color command follows it.
        if(tintChoiceStar && index>=2 && tok.glyph!=" ") {
            std::copy_n(color.begin(),3,t.letters.front().color.begin());
            tintChoiceStar=false;
        }
        if(!inlineColor && t.alphaSet) t.letters.back().color[3]=t.tint[3];
        t.letters.back().sourceIndex=sourceIndex;
        placements.push_back({index,spacing,f->lineHeight+extraLine});
    }
    float x=0,y=0,minY=0,maxY=0;
    bool firstGlyph=true,wordStart=true;
    for(size_t i=0;i<placements.size();++i) {
        auto& pos=placements[i];
        auto newline=[&]{x=0; y+=pos.lineStep;};
        if(pos.letter<0) {
            if(pos.letter==-2) x=356-t.x;
            else newline();
            wordStart=true; continue;
        }
        auto& letter=t.letters[pos.letter];
        bool space=letter.glyph==" ";
        if(wrap && !space && x>0) {
            float width=letter.source.width*letter.glyphScale;
            if(wordStart) {
                for(size_t j=i+1;j<placements.size() && placements[j].letter>=0;++j) {
                    const auto& next=t.letters[placements[j].letter];
                    if(next.glyph==" ") break;
                    width+=placements[j-1].spacing+next.source.width*next.glyphScale;
                }
            }
            if((wordStart && width<=t.maxWidth && x+width>t.maxWidth) ||
                x+letter.source.width*letter.glyphScale>t.maxWidth) {
                newline();
                if(t.indentWrappedLines)
                    x=2*captionGlyphAdvance(L," ","uidialog",font(L,"uidialog").spacing);
            }
        }
        letter.x=x; letter.y+=y;
        if(firstGlyph) { minY=letter.y; maxY=letter.y+letter.source.height*letter.glyphScale; firstGlyph=false; }
        minY=std::min(minY,letter.y);
        maxY=std::max(maxY,letter.y+letter.source.height*letter.glyphScale);
        if(!space) t.width=std::max(t.width,x+letter.source.width*letter.glyphScale);
        const float advance=space && t.compactHudSpaces ? std::ceil(letter.source.width*.5f) : letter.source.width;
        x+=advance*letter.glyphScale+pos.spacing;
        wordStart=space;
    }
    t.height=maxY-minY;
    t.speechGrowth=0;
    if(t.speech && t.speech->side.rfind("top",0)==0 && !firstGlyph) {
        const auto& b=*t.speech;
        const float needed=b.insetTop+battleFontTopInset(L,t.font.c_str())+maxY+b.insetBottom;
        t.speechGrowth=std::max(0.f,std::ceil(needed-b.region.height));
    }
    if(t.luaGlyphOrigin) {
        // Markup characters have a zero-initialized position in the source text's
        // character array. Their font rectangles count toward the bubble height.
        float markupHeight=0;
        for(const auto& token:t.tokens) if(!token.command.empty()) {
            for(size_t i=0;i<token.glyph.size();) {
                auto end=nextCharacter(token.glyph,i);
                auto glyph=f->glyphs.find(token.glyph.substr(i,end-i));
                if(glyph!=f->glyphs.end()) markupHeight=std::max(markupHeight,glyph->second.rect.height);
                i=end;
            }
        }
        if(markupHeight>0) {
            const float zero=baseline+.1f;
            t.height=firstGlyph?markupHeight:std::max(maxY,zero)-std::min(minY,zero-markupHeight);
        }
        // Lua text positions its glyphs from their lower edge and font border offset.
        for(auto& letter:t.letters) {
            letter.x-=.9f;
            letter.y-=baseline+.1f;
        }
    }
    t.motion.resize(t.letters.size());
    t.individualEffects=std::any_of(t.letters.begin(),t.letters.end(),[](const Letter& g){return g.effect!="none";});
    if(starColor) {
        auto star=std::find_if(t.letters.begin(),t.letters.end(),[](const Letter& l){return l.glyph=="*";});
        if(star!=t.letters.end()) star->color=normalized(*starColor);
    }
    syncLetterLayout(L,t);
}
std::string speakerString(lua_State* L,int obj,const char* key,const char* fallback) {
    fromEnv(L,obj,key);
    std::string v=lua_isstring(L,-1)?lua_tostring(L,-1):fallback;
    lua_pop(L,1); return v;
}
SpeechBubble& loadSpeechBubble(lua_State* L,const std::string& name) {
    auto& s=scene(L);
    fs::path rel=fs::u8path(name);
    if(rel.empty() || rel.has_root_path() || std::find(rel.begin(),rel.end(),"..")!=rel.end())
        throw std::runtime_error("invalid speech bubble: "+name);
    lua_getglobal(L,"UTPRModRoot");
    fs::path mod=fs::u8path(lua_tostring(L,-1)); lua_pop(L,1);
    auto findAsset=[&](const char* ext) {
        auto file=rel; file+=ext;
        for(const auto& root:{mod,s.defaultRoot}) {
            auto path=root/"Sprites/UI/SpeechBubbles"/file;
            if(fs::is_regular_file(path))return path;
        }
        return fs::path{};
    };
    auto path=findAsset(".png");
    if(path.empty()) throw std::runtime_error("speech bubble image missing: "+name);
    auto metadata=findAsset(".xml");
    const auto key=std::make_pair(path,metadata);
    auto cached=s.bubbles.find(key);
    if(cached!=s.bubbles.end())return cached->second;
    SpeechBubble b; b.image=path;
    auto img=loadSpriteImage(path);
    if(!IsImageValid(img))throw std::runtime_error("cannot read speech bubble: "+name);
    const float height=float(img.height);
    b.region={0,0,float(img.width),height};UnloadImage(img);
    auto imageMetadata=path; imageMetadata.replace_extension(".xml");
    // The PNG's own descriptor defines its geometry. A mod can separately
    // supply the wrapping width of a shared balloon.
    auto loadMetadata=[&](const fs::path& file) {
        auto doc=readDescriptor(file);
        auto sheet=doc.child("spritesheet");
        if(std::string_view(sheet.attribute("type").value())!="single") return;
        if(file==metadata)
            b.wrap=sheet.child("width").text().as_int(sheet.child("wideness").text().as_int());
        if(file!=imageMetadata) return;
        auto sprite=sheet.child("sprite");
        b.side=sprite.attribute("name").value();
        auto border=sprite.child("border");
        b.insetX=border.attribute("x").as_float();
        b.insetTop=border.attribute("w").as_float();
        b.insetBottom=border.attribute("y").as_float();
        if(auto rect=sprite.child("rect")) {
            float h=rect.attribute("h").as_float();
            b.region={rect.attribute("x").as_float(),height-rect.attribute("y").as_float()-h,
                      rect.attribute("w").as_float(),h};
        }
    };
    if(fs::is_regular_file(imageMetadata)) loadMetadata(imageMetadata);
    if(!metadata.empty() && metadata!=imageMetadata) loadMetadata(metadata);
    return s.bubbles.emplace(key,std::move(b)).first->second;
}
std::vector<std::string> splitArgs(std::string args);
Mugshot parseMugshot(const std::vector<std::string>& items) {
    Mugshot face;
    bool hasTime=false;
    for(size_t i=0;i<items.size();++i) {
        auto name=trim(items[i]);
        if(name.size()>=2 && (name.front()=='"' || name.front()=='\'') && name.back()==name.front())
            name=name.substr(1,name.size()-2);
        double seconds=numberArg(name,NAN);
        if(std::isfinite(seconds) && i>0 && i+2>=items.size() && !hasTime) {
            face.period=seconds>0?seconds:.2;
            hasTime=true;
        } else if(name!="null" && !name.empty()) {
            if(hasTime) face.rest=name;
            else face.frames.push_back(name);
        }
    }
    if(face.rest.empty() && !face.frames.empty()) face.rest=face.frames.back();
    return face;
}
Mugshot readMugshot(lua_State* L,int index) {
    if(lua_isnil(L,index)) return {};
    if(lua_type(L,index)==LUA_TSTRING) return parseMugshot({lua_tostring(L,index)});
    if(!lua_istable(L,index)) throw std::runtime_error("expected a mugshot name or sequence");
    index=lua_absindex(L,index);
    std::vector<std::string> items;
    for(size_t i=1;i<=lua_rawlen(L,index);++i) {
        lua_rawgeti(L,index,i);
        if(!lua_isstring(L,-1)) throw std::runtime_error("invalid mugshot frame or duration");
        items.emplace_back(lua_tostring(L,-1)); lua_pop(L,1);
    }
    return parseMugshot(items);
}
fs::path portraitPath(lua_State* L,const std::string& name) {
    fs::path file=fs::u8path(name);
    if(file.has_root_path() || std::find(file.begin(),file.end(),"..")!=file.end())
        throw std::runtime_error("invalid mugshot name: "+name);
    file+=".png";
    lua_getglobal(L,"UTPRModRoot");
    auto mod=lua_isstring(L,-1)?fs::u8path(lua_tostring(L,-1)):fs::path{};
    lua_pop(L,1);
    for(auto& root:{mod,scene(L).defaultRoot}) {
        auto path=root/"Sprites"/"Mugshots"/file;
        if(!root.empty() && fs::is_regular_file(path)) return path;
    }
    throw std::runtime_error("mugshot missing: "+name);
}
void setFace(lua_State* L,Text& t,const Mugshot& face) {
    MugshotSequence<fs::path> loaded;
    loaded.period=face.period;
    for(const auto& frame:face.frames) loaded.frames.push_back(portraitPath(L,frame));
    if(!face.rest.empty()) loaded.rest=portraitPath(L,face.rest);
    t.face=std::move(loaded); t.faceTime=0;
    t.x=t.face.frames.empty()?53.f:170.f;
}
float field(lua_State* L,int index,const char* key,float fallback) {
    lua_getfield(L,index,key);
    float value=lua_isnumber(L,-1) ? static_cast<float>(lua_tonumber(L,-1)) : fallback;
    lua_pop(L,1); return value;
}
void placeSpeechBubble(lua_State* L,int obj,Text& t) {
    const auto& b=*t.speech;
    fromEnv(L,obj,"monstersprite");
    lua_getfield(L,-1,"isactive");
    bool alive=lua_toboolean(L,-1)!=0;
    lua_pop(L,1);
    if(!alive) {lua_pop(L,1);return;}
    float w=field(L,-1,"width",0)*field(L,-1,"xscale",1);
    float h=field(L,-1,"height",0)*field(L,-1,"yscale",1);
    lua_pop(L,1);
    float dx=std::abs(w)/2+5,dy=b.region.height/2;
    if(b.side.rfind("left",0)==0) dx=-std::abs(w)/2-b.region.width-5;
    else if(b.side.rfind("top",0)==0) {dx=-b.region.width/2;dy=std::abs(h)/2+b.region.height+5;}
    else if(b.side.rfind("bottom",0)==0) {dx=-b.region.width/2;dy=-std::abs(h)/2-5;}
    fromEnv(L,obj,"__utprBubbleX");dx+=float(lua_tonumber(L,-1));lua_pop(L,1);
    fromEnv(L,obj,"__utprBubbleY");dy+=float(lua_tonumber(L,-1));lua_pop(L,1);
    t.bubbleAnchor={w<0?-dx:dx,h<0?-dy:dy};
    if(t.speechAnchor!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,t.speechAnchor);
        lua_getfield(L,-1,"isactive");
        bool attached=lua_toboolean(L,-1)!=0;
        lua_pop(L,1);
        if(attached) {
            lua_getfield(L,-1,"MoveTo");
            lua_pushnumber(L,t.bubbleAnchor.x);
            lua_pushnumber(L,t.bubbleAnchor.y);
            call(L,2);
        }
        lua_pop(L,1);
    }
}
constexpr float overworldDialogWidth=534.f;
void resetPage(lua_State* L,int obj,Text& t) {
    releaseLetters(L,t);
    t.motion.clear();t.effectTime=0;t.effectFrame=0;t.nextTwitch=24;
    ++t.revision; t.cursor=0; t.shown=0; t.delay=0; t.autoElapsed=0;
    t.advanceGroup=false;t.finished=false;
    t.instant=0; t.noSkip=false; t.blockAdvance=false; t.waitKey.clear(); t.period=letterFrames; t.initialized=false;
    if(t.overworldDialog) {
        setFace(L,t,t.page<t.pageFaces.size()?t.pageFaces[t.page]:Mugshot{});
        t.maxWidth=t.face.frames.empty()?overworldDialogWidth:417.f;
    }
    if(t.speech) {
        if(t.page>0) t.speech=&loadSpeechBubble(L,speakerString(L,obj,"dialogbubble","right"));
        placeSpeechBubble(L,obj,t);
        t.maxWidth=t.speech->wrap>0?t.speech->wrap:100000.f;
        t.defaultVoice=speakerString(L,obj,"voice","");
    }
    t.voice=t.defaultVoice.empty() ? font(L,t.font).voice : t.defaultVoice;
    t.tokens=parse(t.speechPrefix+t.pages[t.page]);
    for(const auto& token:t.tokens) {
        if(token.command.empty()) break;
        if(token.command=="noskip" && token.arg.empty() && token.tag.empty()) t.noSkip=true;
    }
    for (size_t i=0; i<t.tokens.size(); ++i) if (t.tokens[i].command=="name") {
        fromEnv(L,obj,"Player");
        std::string name;
        if (!lua_isnil(L,-1)) {
            if (modeWorld(L)) { lua_getfield(L,-1,"GetName"); call(L,0,1); }
            else lua_getfield(L,-1,"name");
            if (lua_isstring(L,-1)) name=lua_tostring(L,-1);
            lua_pop(L,1);
        }
        lua_pop(L,1);
        auto values=parse(name,true);
        t.tokens.erase(t.tokens.begin()+i); t.tokens.insert(t.tokens.begin()+i,values.begin(),values.end());
        if (values.empty()) --i; else i+=values.size()-1;
    }
    layout(L,t);
}
template<int(*Action)(lua_State*)> int guarded(lua_State*);
int render(lua_State*);
void stageText(lua_State* L,Text& t) {
    if(!t.container) {
        if(!t.luaGlyphOrigin || !textLayerExists(L,t.layer=="BasisNewest"?"BelowArena":t.layer.c_str())) return;
        parentTextContainer(L,0,t.container,{t.x,t.y},{t.anchorX,t.anchorY},t.sprites);
    }
    lua_rawgeti(L,LUA_REGISTRYINDEX,LUA_RIDX_MAINTHREAD);
    auto* main=lua_tothread(L,-1);
    lua_pop(L,1);
    showTextContainer(L,*t.container,t.layer,[main,ref=t.ref](const BattleSpriteView&) {
        lua_pushcfunction(main,guarded<render>);lua_pushinteger(main,ref);lua_pushboolean(main,true);call(main,2);
    });
}
void activate(lua_State* L,int obj,Text& t) {
    t.visible=true;
    if (t.ref!=LUA_NOREF) return;
    lua_pushvalue(L,obj); t.ref=luaL_ref(L,LUA_REGISTRYINDEX); scene(L).refs.push_back(t.ref);
    stageText(L,t);
}
void deactivate(lua_State* L,Text& t,bool destroy) {
    releaseLetters(L,t);
    if(t.container) {
        hideTextContainer(L,*t.container);
        if(destroy) parentTextContainer(L,0,t.container,{},{t.anchorX,t.anchorY},t.sprites);
    }
    if(t.speechAnchor!=LUA_NOREF) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,t.speechAnchor);
        lua_getfield(L,-1,"Remove");
        call(L,0);
        lua_pop(L,1);
        luaL_unref(L,LUA_REGISTRYINDEX,t.speechAnchor);
        t.speechAnchor=LUA_NOREF;
    }
    Scene& s=scene(L);
    t.visible=false; t.removed=destroy; ++t.revision;
    if (s.battle==&t) s.battle=nullptr;
    if(t.speech) s.speakers.erase(std::remove(s.speakers.begin(),s.speakers.end(),&t),s.speakers.end());
    if (t.ref!=LUA_NOREF) {
        s.refs.erase(std::remove(s.refs.begin(),s.refs.end(),t.ref),s.refs.end());
        luaL_unref(L,LUA_REGISTRYINDEX,t.ref); t.ref=LUA_NOREF;
    }
}
void notify(lua_State* L,int obj,bool final) {
    fromEnv(L,obj,"OnTextAdvance");
    if (lua_isfunction(L,-1)) { lua_pushvalue(L,obj); lua_pushboolean(L,final); call(L,2); }
    else lua_pop(L,1);
}
void nextPage(lua_State* L,int obj,Text& t,bool automatic) {
    if (t.page+1>=t.pages.size()) {
        deactivate(L,t,t.deleteWhenFinished);
        if (automatic && !t.battle) notify(L,obj,true);
    } else {
        ++t.page; resetPage(L,obj,t); t.initialized=true;
        if (automatic && !t.battle) notify(L,obj,false);
    }
}
void updateSpeakingGroup(lua_State* L) {
    size_t longest=0;
    Text* audible=nullptr;
    for(auto* text:scene(L).speakers) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,text->ref);
        int obj=lua_gettop(L);
        text->speech=&loadSpeechBubble(L,speakerString(L,obj,"dialogbubble","right"));
        placeSpeechBubble(L,obj,*text);
        auto voice=speakerString(L,obj,"voice","");
        if(!voice.empty()) text->voice=std::move(voice);
        lua_pop(L,1);
        text->speechMuted=true;
        if(text->page+1==text->pages.size() && text->cursor==text->tokens.size()) continue;
        if(text->sourceLength<=longest) continue;
        longest=text->sourceLength;
        for(size_t i=0;i<text->cursor;++i) longest-=text->tokens[i].units;
        audible=text;
    }
    if(audible) audible->speechMuted=false;
}
std::vector<std::string> splitArgs(std::string args) {
    std::vector<std::string> result;
    if (args.size()>=2 && args.front()=='{' && args.back()=='}') args=args.substr(1,args.size()-2);
    size_t start=0; char quote=0;
    for (size_t i=0; i<=args.size(); ++i) {
        char ch=i<args.size() ? args[i] : ',';
        if (quote && ch==quote) quote=0;
        else if (!quote && (ch=='"' || ch=='\'')) quote=ch;
        else if (!quote && ch==',') { result.push_back(trim(args.substr(start,i-start))); start=i+1; }
    }
    return result;
}
void pushArgument(lua_State* L,const std::string& a) {
    if (a.size()>=2 && (a.front()=='"' || a.front()=='\'') && a.back()==a.front()) {
        lua_pushlstring(L,a.data()+1,a.size()-2);
    } else if (a=="true" || a=="false") lua_pushboolean(L,a=="true");
    else if (a=="nil") lua_pushnil(L);
    else if (!lua_stringtonumber(L,a.c_str())) lua_pushlstring(L,a.data(),a.size());
}
void audio(lua_State* L,const char* method,const std::string& arg,bool hasArgument) {
    lua_getglobal(L,"Audio");
    if (lua_isnil(L,-1)) { lua_pop(L,1); return; }
    lua_getfield(L,-1,method); lua_remove(L,-2);
    if (hasArgument) lua_pushlstring(L,arg.data(),arg.size());
    call(L,hasArgument ? 1 : 0);
}
bool pressed(lua_State* L,const char* key,bool physical=false) {
    lua_getglobal(L,"Input");
    if (lua_isnil(L,-1)) { lua_pop(L,1); return false; }
    if (physical) { lua_getfield(L,-1,"GetKey"); lua_pushstring(L,key); call(L,1,1); }
    else lua_getfield(L,-1,key);
    bool result=lua_tointeger(L,-1)==1;
    lua_pop(L,2); return result;
}
bool applyHealth(lua_State* L,int obj,const std::string& arg) {
    auto args=splitArgs(arg);
    if(args.empty()) return false;
    for(auto& word:args) word.erase(std::remove(word.begin(),word.end(),' '),word.end());
    const auto& operand=args.front();
    bool kill=operand=="kill",full=operand=="Max" || operand=="max",almost=operand=="Max-1" || operand=="max-1";
    double amount=0;
    if(!kill && !full && !almost) {
        amount=numberArg(operand,std::numeric_limits<double>::quiet_NaN());
        if(!std::isfinite(amount) || std::trunc(amount)!=amount ||
           amount<std::numeric_limits<int>::min() || amount>std::numeric_limits<int>::max()) return false;
    }
    fromEnv(L,obj,"Player");
    bool world=modeWorld(L);
    auto read=[&](const char* method,const char* field) {
        lua_getfield(L,-1,world ? method : field);
        if (world) call(L,0,1);
        double value=lua_tonumber(L,-1); lua_pop(L,1); return value;
    };
    double hp=read("GetHP","hp"),maxhp=read("GetMaxHP","maxhp");
    bool set=args.size()>1 && args[1]=="set";
    bool killable=args.size()>1 && args[1]=="killable";
    bool damage=kill || amount<0 || (set && amount<hp);
    playEngineSound("CollisionSoundChannel",damage?"hurtsound":"healsound");
    double value;
    if(kill) value=0;
    else if(full) value=maxhp;
    else if(almost) value=maxhp-1;
    else if(set) value=std::max(amount,1.);
    else if(killable) value=hp+amount;
    else if(args.size()==1) value=std::max(hp+amount,1.);
    else {lua_pop(L,1);return false;}
    value=std::clamp(value,0.,std::max({1.,hp,maxhp}));
    if (world) setWorldTextHealth(L,value);
    else {
        lua_getfield(L,-1,"ForceHP"); lua_pushnumber(L,value); call(L,1);
    }
    bool lethal=value<=0 && (world?deathScreenActive(L):read("GetHP","hp")<=0);
    lua_pop(L,1);
    return lethal;
}
bool instantStart(const Text& t) {
    for (const auto& tok:t.tokens) {
        if (tok.command.empty()) return false;
        if (tok.command=="instant" && (tok.arg.empty() || tok.arg=="allowcommand")) return true;
    }
    return false;
}
enum class Skip { none, revealPage, player, playerWithCommands };
Skip skipMode(lua_State* L,int obj,const Text& t,bool keyboard) {
    bool world=modeWorld(L);
    if(world) fromEnv(L,obj,"playerskipdocommand");
    else lua_getglobal(L,"playerskipdocommand");
    bool commands=lua_toboolean(L,-1)!=0;
    lua_pop(L,1);
    if(commands || (keyboard && world && !t.overworldDialog)) return Skip::playerWithCommands;
    return keyboard && !world?Skip::player:Skip::revealPage;
}
void process(lua_State* L,int obj,Text& t,double budget,Skip skip=Skip::none) {
    if (!t.visible) return;
    int revision=t.revision;
    if (!t.initialized) {
        t.initialized=true;
        if (!t.battle && !instantStart(t)) notify(L,obj,false);
        if (t.revision!=revision) return;
    }
    if(skip==Skip::revealPage) {
        t.shown=t.letters.size();
        t.cursor=t.tokens.size();
        t.waitKey.clear();
        return;
    }
    bool playerSkip=skip!=Skip::none;
    if (t.paused && !playerSkip) return;
    if (!t.waitKey.empty()) {
        if (!playerSkip && !pressed(L,t.waitKey.c_str(),true)) return;
        t.waitKey.clear();
    }
    if (playerSkip) {
        t.instant=skip==Skip::playerWithCommands?2:1;
        t.delay=0;
    }
    size_t bonus=0;
    bool playedVoice=false;
    while (t.cursor<t.tokens.size()) {
        if (!t.instant && !bonus && t.delay>budget+1e-8) { t.delay-=budget; return; }
        budget=std::max(0.,budget-t.delay); t.delay=0;
        auto token=t.tokens[t.cursor++]; // A Lua callback may replace the entire page.
        const auto& cmd=token.command; const auto& arg=token.arg;
        if (cmd.empty()) {
            if(token.printable) ++t.shown;
            if (!t.instant && !bonus) t.delay=t.period;
            if (bonus) --bonus;
            if (!t.instant && !playedVoice && token.printable && !t.speechMuted && !t.voice.empty() && token.glyph!=" ") {
                const std::string cue="Voices/"+t.voice;
                playEngineSound("BubbleSound",cue.c_str());
                playedVoice=true;
            }
            if(!t.instant && !bonus && t.period==0) return;
            continue;
        }
        if ((!t.instant && token.tag=="skiponly") || (t.instant && token.tag=="skipover")) continue;
        if (cmd=="instant") {
            if (arg=="stop" || arg=="stopall") {
                if (t.instant && (!playerSkip || arg=="stopall")) { t.instant=0; playerSkip=false; t.delay=t.period; }
            } else if(!t.instant && (arg.empty() || arg=="allowcommand")) t.instant=arg=="allowcommand" ? 2 : 1;
        } else if (t.instant==1) continue;
        else if (cmd=="w" && !t.instant) t.delay=std::max(0.,numberArg(arg,0)*letterFrames);
        else if (cmd=="letters" && !t.instant) bonus=static_cast<size_t>(std::clamp(numberArg(arg,1),1.,100000.));
        else if (cmd=="speed") {
            double speed=numberArg(arg,1);
            if(speed>=0)t.period=speed==0?0:letterFrames/speed;
        }
        else if (cmd=="waitall") t.period=letterFrames*std::max(0.,numberArg(arg,1));
        else if (cmd=="noskip") {
            if(arg.empty()) t.noSkip=true;
            else if(arg=="off") t.noSkip=false;
        }
        else if(cmd=="noskipatall" && t.overworldDialog) t.blockAdvance=true;
        else if (cmd=="waitfor") { t.waitKey=arg; return; }
        else if (cmd=="next" && t.speech) {t.advanceGroup=true;t.cursor=t.tokens.size();return;}
        else if (cmd=="next" || cmd=="nextthisnow") {
            bool monster=t.speech!=nullptr;
            nextPage(L,obj,t,true);
            if(monster) updateSpeakingGroup(L);
            return;
        }
        else if (cmd=="finished") t.finished=true;
        else if (cmd=="func") {
            auto comma=arg.find(',');
            std::string name=trim(arg.substr(0,comma));
            fromEnv(L,obj,name.c_str());
            auto args=comma==std::string::npos ? std::vector<std::string>{} : splitArgs(trim(arg.substr(comma+1)));
            if (!lua_checkstack(L,static_cast<int>(args.size())+4)) throw std::runtime_error("too many dialogue arguments");
            for (const auto& value:args) pushArgument(L,value);
            call(L,static_cast<int>(args.size()));
            if (t.revision!=revision || t.paused) return;
        } else if (cmd=="voice") t.voice=arg=="default" ? font(L,t.font).voice : arg;
        else if (cmd=="novoice") t.voice.clear();
        else if (cmd=="font") {
            const auto& voice=font(L,arg).voice;
            if(!voice.empty()) t.voice=voice;
        }
        else if (cmd=="mugshot" && t.overworldDialog) setFace(L,t,parseMugshot(splitArgs(arg)));
        else if (cmd=="health") {
            if(applyHealth(L,obj,arg)) {
                deactivate(L,t,false);
                return;
            }
        }
        else if (cmd=="sound") audio(L,"PlaySound",arg,true);
        else if (cmd=="music") {
            if (arg=="play") audio(L,"Play","",false);
            else if (arg=="stop" || arg=="null" || arg=="nil" || arg.empty()) audio(L,"Stop","",false);
            else if (arg=="pause") audio(L,"Pause","",false);
            else if (arg=="unpause") audio(L,"Unpause","",false);
            else audio(L,"LoadFile",arg,true);
        }
    }
}
Vector2 textPosition(lua_State* L,const Text& t,bool absolute) {
    return t.container?textContainerPosition(L,*t.container,absolute):Vector2{t.x,t.y};
}
void moveText(lua_State* L,Text& t,Vector2 position,bool absolute) {
    if(t.container) {
        moveTextContainer(L,*t.container,position,absolute);
        position=textContainerPosition(L,*t.container,false);
    }
    t.x=position.x;t.y=position.y;
}
void changeDefaultTint(Text& t,const LetterTint& next) {
    for(auto& letter:t.letters) if(letter.color==t.defaultTint) letter.color=next;
    if(t.sprites) recolorLetters(*t.sprites,t.defaultTint,next);
    t.defaultTint=next;
}
void setTextTint(Text& t,const LetterTint& next) {
    if(std::equal(t.currentTint.begin(),t.currentTint.begin()+3,t.defaultTint.begin())) t.currentTint=next;
    changeDefaultTint(t,next);
    t.tint=next;
}
LetterTint readColor(lua_State* L,int i,double range,LetterTint c) {
    luaL_checktype(L,i,LUA_TTABLE); i=lua_absindex(L,i);
    size_t n=lua_rawlen(L,i);
    if (n!=3 && n!=4) throw std::runtime_error("expected RGB or RGBA array");
    for (size_t index=0;index<n;++index) {
        lua_rawgeti(L,i,index+1); c[index]=luaL_checknumber(L,-1)/range; lua_pop(L,1);
    }
    return c;
}
void setTail(lua_State* L,Text& t,int i) {
    std::string side=luaL_optstring(L,i,"none");
    for(char& c:side)c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    if (side!="none" && side!="up" && side!="down" && side!="left" && side!="right")
        throw std::runtime_error("invalid bubble tail direction");
    bool percent=lua_type(L,i+1)!=LUA_TNUMBER;
    float position;
    if (percent) {
        std::string value=luaL_optstring(L,i+1,"50%");
        value.erase(std::remove(value.begin(),value.end(),' '),value.end());
        if (value.empty() || value.back()!='%') throw std::runtime_error("expected a percentage for tail position");
        double fraction=numberArg(value.substr(0,value.size()-1),NAN)/100.;
        if(!std::isfinite(fraction))throw std::runtime_error("invalid tail percentage");
        position=static_cast<float>(std::clamp(fraction,0.,1.));
    } else position=static_cast<float>(lua_tonumber(L,i+1));
    t.tail=std::move(side); t.tailPercent=percent; t.tailPosition=position;
    t.tailCentered=lua_isnoneornil(L,i+1);
}
float bubbleHeight(double height) {
    return height==-1?-1:static_cast<float>(std::max(40.,std::trunc(height)));
}
void setFont(lua_State* L,Text& t,std::string name) {
    auto& f=font(L,name);
    t.font=std::move(name);
    if(!f.voice.empty()) t.voice=f.voice;
    selectFontTint(t,f);
}
void prime(lua_State* L,int obj,Text& t) {
    if (instantStart(t)) process(L,obj,t,0);
}
bool textOrigin(lua_State* L,int obj,const Text& t,Vector2& origin);
int method(lua_State* L) {
    auto& t=*static_cast<Text*>(lua_touserdata(L,lua_upvalueindex(1)));
    std::string key=lua_tostring(L,lua_upvalueindex(2));
    int obj=lua_upvalueindex(1);
    if (t.removed) throw std::runtime_error("text object has been removed");
    if (key=="Remove" || key=="DestroyText") deactivate(L,t,true);
    else if (key=="SetText" || key=="AddText") {
        auto pages=readPages(L,1);
        if (key=="AddText" && t.visible && !(t.page+1==t.pages.size() && t.cursor==t.tokens.size())) {
            t.pages.insert(t.pages.end(),pages.begin(),pages.end());
        } else {
            t.pages=std::move(pages); t.page=0; activate(L,obj,t); resetPage(L,obj,t); prime(L,obj,t);
        }
    } else if (key=="NextLine") {
        if (t.visible) { nextPage(L,obj,t,false); if (t.visible) prime(L,obj,t); }
    } else if (key=="SkipLine") {
        if(t.initialized) process(L,obj,t,0,skipMode(L,obj,t,false));
    }
    else if (key=="SetWaitTime" || key=="SetAutoWaitTimeBetweenTexts") t.autoFrames=std::max(0.,luaL_checknumber(L,1));
    else if (key=="SetPause") t.paused=lua_toboolean(L,1)!=0;
    else if (key=="isPaused") { lua_pushboolean(L,t.paused || (scene(L).encounterFrozen && (t.battle || t.encounterCaption))); return 1; }
    else if (key=="lineCount") { lua_pushinteger(L,t.pages.size()); return 1; }
    else if (key=="GetTextWidth" || key=="GetTextHeight") {
        lua_pushinteger(L,static_cast<lua_Integer>(key=="GetTextWidth" ? t.width : t.height)); return 1;
    } else if (key=="MoveTo" || key=="MoveToAbs") {
        moveText(L,t,{float(luaL_checknumber(L,1)),float(luaL_checknumber(L,2))},key=="MoveToAbs");
    } else if (key=="Scale") {
        t.sx=static_cast<float>(luaL_checknumber(L,1)); t.sy=static_cast<float>(luaL_checknumber(L,2));
        if(t.container) resetTextContainerScale(*t.container);
    }
    else if (key=="MoveAbove" || key=="MoveBelow") {
        auto* other=static_cast<Text*>(luaL_checkudata(L,1,textType));
        if (!t.visible || !other->visible) throw std::runtime_error("expected active text");
        if(t.container && hasTextPainter(*t.container) && other->container && hasTextPainter(*other->container)) {
            reorderTextContainer(L,*t.container,*other->container,key=="MoveAbove");
            return 0;
        }
        if(&t==other || t.layer!=other->layer) return 0;
        auto& refs=scene(L).refs;
        refs.erase(std::find(refs.begin(),refs.end(),t.ref));
        auto it=std::find(refs.begin(),refs.end(),other->ref);
        refs.insert(key=="MoveAbove" ? it+1 : it,t.ref);
    } else if (key=="SetParent") {
        parentTextContainer(L,1,t.container,{t.x,t.y},{t.anchorX,t.anchorY},t.sprites,[&t](lua_State* state) {
            if(t.ref!=LUA_NOREF) {
                lua_rawgeti(state,LUA_REGISTRYINDEX,t.ref);
                deactivate(state,t,true);
                lua_pop(state,1);
            } else t.removed=true;
        });
        lua_getuservalue(L,obj); lua_pushvalue(L,1); lua_setfield(L,-2,"parent"); lua_pop(L,1);
        if(t.visible) stageText(L,t);
    } else if (key=="SetAnchor") {
        t.anchorX=static_cast<float>(luaL_checknumber(L,1)); t.anchorY=static_cast<float>(luaL_checknumber(L,2));
        if(t.container) anchorTextContainer(*t.container,{t.anchorX,t.anchorY});
    } else if (key=="SetFont") setFont(L,t,luaL_checkstring(L,1));
    else if (key=="SetVoice") { t.defaultVoice=luaL_checkstring(L,1); t.voice=t.defaultVoice; }
    else if (key=="SetEffect") {
        std::string effect=luaL_checkstring(L,1);
        std::transform(effect.begin(),effect.end(),effect.begin(),[](unsigned char c){return char(std::tolower(c));});
        if (effect!="none" && effect!="rotate" && effect!="shake" && effect!="twitch") throw std::runtime_error("invalid text effect");
        t.effect=effect;
        t.intensity=static_cast<float>(luaL_optnumber(L,2,-1));
        if (t.intensity<0) t.intensity=defaultStrength(effect);
        t.lineEffect=t.effect;t.lineIntensity=t.intensity;
        t.effectFrame=0;t.effectTime=0;t.nextTwitch=24;
        for(auto& m:t.motion) m.line={};
        syncLetterLayout(L,t);
    } else if (key=="ShowBubble") { setTail(L,t,1); t.bubble=true; }
    else if (key=="HideBubble") t.bubble=false;
    else if (key=="SetTail" || key=="SetSpeechThingPositionAndSide") setTail(L,t,1);
    else if (key=="ResetColor" || key=="ResetAlpha") {
        if(key=="ResetColor") {
            auto next=t.fontTint;
            if(lua_toboolean(L,1)) t.alphaSet=false;
            else next[3]=t.tint[3];
            setTextTint(t,next);
            t.tintSet=false;
        } else {
            auto next=t.currentTint;
            next[3]=t.fontTint[3];
            if(t.currentTint[3]==t.defaultTint[3]) t.currentTint=next;
            t.tint[3]=next[3];
            changeDefaultTint(t,next);
            t.alphaSet=false;
        }
    } else if (key=="GetLetters") {
        if(!t.initialized || !t.visible) {lua_newtable(L);return 1;}
        if(!t.sprites) {
            t.sprites=makeLetterSprites([ref=t.ref](lua_State* state,Vector2& origin,Vector2& scale) {
                lua_rawgeti(state,LUA_REGISTRYINDEX,ref);
                auto& text=*static_cast<Text*>(lua_touserdata(state,-1));
                if(text.container) origin=text.contentOffset;
                else textOrigin(state,lua_gettop(state),text,origin);
                scale={text.sx,text.sy};lua_pop(state,1);
                return text.container;
            },t.hudText);
            syncLetterLayout(L,t);
        }
        pushLetterList(L,*t.sprites);return 1;
    }
    return 0;
}
template<int(*Action)(lua_State*)> int guarded(lua_State* L) {
    try { return Action(L); }
    catch(const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
std::string_view textMethodName(std::string_view key,char (&spelling)[64]) {
    static const std::vector<std::string_view> names={"Remove","DestroyText","SetText","AddText","NextLine","SkipLine",
        "SetWaitTime","SetAutoWaitTimeBetweenTexts","SetPause","isPaused","lineCount","GetTextWidth","GetTextHeight",
        "MoveTo","MoveToAbs","Scale","MoveAbove","MoveBelow","SetParent","SetAnchor","SetFont","SetVoice","SetEffect",
        "ShowBubble","HideBubble","SetTail","SetSpeechThingPositionAndSide","ResetColor","ResetAlpha","GetLetters"};
    return resolveLuaMethod(key,spelling,[](std::string_view k){return std::find(names.begin(),names.end(),k)!=names.end();});
}
int index(lua_State* L) {
    auto& t=*static_cast<Text*>(luaL_checkudata(L,1,textType));
    std::string key=luaL_checkstring(L,2);
    if (key=="isactive") { lua_pushboolean(L,t.visible); return 1; }
    if (key=="lineComplete" || key=="allLinesComplete") {
        bool complete=t.cursor>=t.tokens.size();
        lua_pushboolean(L,complete && (key=="lineComplete" || t.page+1==t.pages.size()));
        return 1;
    }
    if (t.removed) throw std::runtime_error("text object has been removed");
    if (key=="currentLine") lua_pushinteger(L,t.page);
    else if (key=="currentReferenceCharacter") lua_pushinteger(L,t.shown);
    else if (key=="deleteWhenFinished") lua_pushboolean(L,t.deleteWhenFinished);
    else if (key=="progressmode") {
        std::string mode=t.mode; for (auto& c:mode) c=static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        lua_pushstring(L,mode.c_str());
    } else if (key=="x" || key=="y" || key=="absx" || key=="absy") {
        auto p=textPosition(L,t,key=="absx" || key=="absy");
        lua_pushnumber(L,(key=="x" || key=="absx")?p.x:p.y);
    }
    else if (key=="xscale" || key=="yscale") lua_pushnumber(L,key=="xscale" ? t.sx : t.sy);
    else if (key=="textMaxWidth" || key=="bubbleHeight") lua_pushnumber(L,key=="textMaxWidth" ? t.maxWidth : t.bubbleHeight);
    else if (key=="alpha" || key=="alpha32") lua_pushnumber(L,key=="alpha" ? t.tint[3] : spriteColorByte(t.tint[3]));
    else if (key=="layer") {
        userDataField(L,1,"parent");
        bool parented=!lua_isnil(L,-1);lua_pop(L,1);
        lua_pushstring(L,parented?"spriteObject":t.layer.c_str());
    }
    else if (key=="color" || key=="color32") {
        lua_createtable(L,3,0);
        for(int i=0;i<3;++i) {
            lua_pushnumber(L,key=="color" ? t.tint[i] : spriteColorByte(t.tint[i]));
            lua_rawseti(L,-2,i+1);
        }
    } else {
        char spelling[64];
        auto name=textMethodName(key,spelling);
        if(name.empty()) {
            userDataField(L,1,"vars");
            lua_pushvalue(L,2);lua_rawget(L,-2);
            return 1;
        }
        lua_pushvalue(L,1);lua_pushlstring(L,name.data(),name.size());lua_pushcclosure(L,guarded<method>,2);
    }
    return 1;
}
int newIndex(lua_State* L) {
    auto& t=*static_cast<Text*>(luaL_checkudata(L,1,textType));
    if (t.removed) throw std::runtime_error("text object has been removed");
    std::string key=luaL_checkstring(L,2);
    if (key=="progressmode") {
        std::string mode=luaL_checkstring(L,3);
        for (auto& c:mode) c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
        if (mode!="auto" && mode!="manual" && mode!="none") throw std::runtime_error("invalid text progress mode");
        t.mode=mode;
    } else if (key=="deleteWhenFinished") t.deleteWhenFinished=lua_toboolean(L,3)!=0;
    else if (key=="x" || key=="y" || key=="absx" || key=="absy") {
        float v=static_cast<float>(luaL_checknumber(L,3));
        const bool absolute=key=="absx" || key=="absy";
        auto p=textPosition(L,t,absolute);
        (key=="x" || key=="absx"?p.x:p.y)=v;
        moveText(L,t,p,absolute);
    } else if (key=="xscale" || key=="yscale") {
        (key=="xscale" ? t.sx : t.sy)=static_cast<float>(luaL_checknumber(L,3));
        if(t.container) resetTextContainerScale(*t.container);
    } else if (key=="layer") {
        const char* layer=luaL_checkstring(L,3);
        if(!textLayerExists(L,layer)) throw std::runtime_error(std::string("unknown text layer: ")+layer);
        t.layer=layer;
        if(t.container) {
            parentTextContainer(L,0,t.container,{},{t.anchorX,t.anchorY},t.sprites);
            lua_getuservalue(L,1);lua_pushnil(L);lua_setfield(L,-2,"parent");lua_pop(L,1);
        }
        if(t.visible) stageText(L,t);
    }
    else if (key=="textMaxWidth") { t.maxWidth=std::max(16.f,static_cast<float>(luaL_checknumber(L,3))); layout(L,t); }
    else if (key=="bubbleHeight") t.bubbleHeight=bubbleHeight(luaL_checknumber(L,3));
    else if (key=="color" || key=="color32") {
        auto next=readColor(L,3,key=="color" ? 1 : 255,t.tint);
        setTextTint(t,next);
        t.tintSet=true;
        if(key=="color32" || lua_rawlen(L,3)==4) t.alphaSet=true;
    } else if (key=="alpha" || key=="alpha32") {
        auto next=t.tint;
        next[3]=std::clamp(luaL_checknumber(L,3)/(key=="alpha"?1.:255.),0.,1.);
        setTextTint(t,next);
        t.tintSet=t.alphaSet=true;
    }
    else {
        // Mods keep animation state on the text, alongside its native properties.
        if(key=="isactive" || key=="currentLine" || key=="currentReferenceCharacter" ||
           key=="lineComplete" || key=="allLinesComplete") throw std::runtime_error("read-only text property: "+key);
        char spelling[64];
        if(!textMethodName(key,spelling).empty()) throw std::runtime_error("read-only text method: "+key);
        userDataField(L,1,"vars");
        lua_pushvalue(L,2);lua_pushvalue(L,3);lua_rawset(L,-3);
    }
    return 0;
}
int makeText(lua_State* L,bool gameOver) {
    bool battle=lua_toboolean(L,lua_upvalueindex(1))!=0;
    auto pages=readPages(L,1);
    auto& t=*new(lua_newuserdata(L,sizeof(Text))) Text;
    int obj=lua_gettop(L);
    luaL_setmetatable(L,textType);
    t.pages=std::move(pages); t.battle=battle;
    t.luaGlyphOrigin=!gameOver && !battle && lua_type(L,lua_upvalueindex(2))==LUA_TNONE;
    if(gameOver) {
        t.gameOver=true;
        t.font="uidialog";
        t.mode="manual";
        t.bubble=false;
    }
    t.overworldDialog=lua_toboolean(L,lua_upvalueindex(4))!=0;
    t.indentWrappedLines=lua_toboolean(L,lua_upvalueindex(5))!=0;
    t.choiceQuestion=lua_toboolean(L,lua_upvalueindex(6))!=0;
    if(t.overworldDialog) {
        const int faces=lua_upvalueindex(3);
        for(size_t i=1;i<=t.pages.size();++i) {
            if(lua_istable(L,faces)) lua_rawgeti(L,faces,i);
            else lua_pushvalue(L,faces);
            t.pageFaces.push_back(readMugshot(L,-1)); lua_pop(L,1);
        }
    }
    lua_newtable(L); captureEnvironment(L); lua_setfield(L,-2,"env");
    lua_newtable(L); lua_setfield(L,-2,"vars");
    if (lua_istable(L,lua_upvalueindex(2))) {
        lua_pushvalue(L,lua_upvalueindex(2)); lua_setfield(L,-2,"owners");
    }
    lua_setuservalue(L,obj);
    if (battle) {
        t.mode="manual"; t.x=320; t.y=95; t.maxWidth=536; t.bubbleHeight=119; t.font="uidialog"; t.layer="Top";
        if(lua_istable(L,lua_upvalueindex(2))) {
            t.speech=&loadSpeechBubble(L,speakerString(L,obj,"dialogbubble","right"));
            t.speechPrefix=utpr::unescapeMessage(speakerString(L,obj,"dialogueprefix","[effect:rotate]"));
            t.font=speakerString(L,obj,"font","monster");
            if(t.font.empty() || !findFont(L,t.font)) t.font="monster";
        } else {
            for(auto& page:t.pages)page=utpr::regularMessage(page);
            t.effect="twitch";t.intensity=defaultStrength(t.effect);
            t.bubble=false;
            if(auto previous=scene(L).battle)deactivate(L,*previous,true);
        }
    } else {
        luaL_checktype(L,2,LUA_TTABLE);
        lua_rawgeti(L,2,1); t.x=static_cast<float>(luaL_checknumber(L,-1)); lua_pop(L,1);
        lua_rawgeti(L,2,2); t.y=static_cast<float>(luaL_checknumber(L,-1)); lua_pop(L,1);
        t.maxWidth=std::max(16.f,static_cast<float>(luaL_checknumber(L,3)));
        t.layer=obj>4 ? luaL_optstring(L,4,modeWorld(L) ? "Default" : "BelowPlayer") : (modeWorld(L) ? "Default" : "BelowPlayer");
        t.bubbleHeight=obj>5?bubbleHeight(luaL_optnumber(L,5,-1)):-1;
    }
    resetPage(L,obj,t);
    activate(L,obj,t);
    if(t.speech) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,LUA_RIDX_MAINTHREAD);
        auto* main=lua_tothread(L,-1);
        lua_pop(L,1);
        fromEnv(L,obj,"monstersprite");
        t.speechAnchor=attachSpeechBubble(L,-1,t.bubbleAnchor,[main,ref=t.ref](const BattleSpriteView& view) {
            float x=float(std::round(view.x)),y=float(std::round(480-view.y));
            const auto& b=view.basis;
            const float matrix[]={float(b[0]),float(-b[1]),0,0,float(-b[2]),float(b[3]),0,0,0,0,1,0,0,0,0,1};
            rlPushMatrix();
            rlTranslatef(x,y,0);
            rlMultMatrixf(matrix);
            rlTranslatef(-x,-y,0);
            try {drawOnlyText(main,ref);}
            catch(...) {rlPopMatrix();throw;}
            rlPopMatrix();
        });
        lua_pop(L,1);
        scene(L).speakers.push_back(&t);
    }
    else if(battle)scene(L).battle=&t;
    try { prime(L,obj,t); }
    catch (...) { deactivate(L,t,true); throw; }
    return battle ? 0 : 1;
}
int make(lua_State* L) {return makeText(L,false);}
int makeGameOver(lua_State* L) {return makeText(L,true);}
void advanceTextEffects(Scene& scene,Text& t,double seconds) {
    if(t.paused || !t.initialized) return;
    if(!t.individualEffects && t.lineEffect=="none" && !t.sprites) return;
    auto randomFrame=[&](int low,int high) {return std::uniform_int_distribution<int>(low,high)(scene.effectRandom);};
    auto wiggle=[&](float intensity) {
        float angle=std::uniform_real_distribution<float>(0,2*PI)(scene.effectRandom);
        return Vector2{intensity*std::sin(angle),intensity*std::cos(angle)};
    };
    auto rotate=[](double phase,float strength) {
        return Vector2{float(-std::sin(phase)*strength),float(std::cos(phase)*strength)};
    };
    size_t twitchIndex=t.sourceLength;
    if(t.lineEffect=="twitch" && t.effectFrame+1>=t.nextTwitch && t.sourceLength)
        twitchIndex=std::uniform_int_distribution<size_t>(0,t.sourceLength-1)(scene.effectRandom);
    for(size_t i=0;i<t.letters.size();++i) {
        const auto& g=t.letters[i];
        auto& m=t.motion[i];
        if(t.lineEffect=="rotate") m.line=rotate(t.effectTime*7+g.sourceIndex/3.,t.lineIntensity);
        else if(t.lineEffect=="shake") {
            if(t.effectFrame%2==0) m.line=wiggle(t.lineIntensity);
        } else if(t.lineEffect=="twitch" && g.sourceIndex==twitchIndex) m.line=wiggle(t.lineIntensity);
        else m.line={};
        if(i<t.shown) {
            if(g.effect=="rotate") m.individual=rotate(m.elapsed*7,g.intensity);
            else if(g.effect=="shake") {
                if(m.frames%2==0) m.individual=wiggle(g.intensity);
            } else if(g.effect=="twitch") {
                if(m.twitchAt<0) m.twitchAt=randomFrame(0,749);
                m.individual={};
                if(m.frames+1>=m.twitchAt) {
                    m.individual=wiggle(g.intensity);
                    m.twitchAt=m.frames+1+randomFrame(300,1049);
                }
            } else m.individual={};
            ++m.frames;m.elapsed+=seconds;
        }
        if(t.sprites) setLetterAppearance(*t.sprites,i,i<t.shown,motionOffset(m));
    }
    if(twitchIndex<t.sourceLength) t.nextTwitch=t.effectFrame+1+randomFrame(34,63);
    ++t.effectFrame;t.effectTime+=seconds;
}
int tick(lua_State* L) {
    Scene& s=scene(L);
    double frames=std::max(0.,luaL_checknumber(L,1))*60;
    bool confirm=pressed(L,"Confirm"), cancel=pressed(L,"Cancel");
    const bool singlePages=std::all_of(s.speakers.begin(),s.speakers.end(),[](const Text* t){return t->pages.size()<=1;});
    const bool allowSkip=std::none_of(s.speakers.begin(),s.speakers.end(),[](const Text* t){return t->noSkip;});
    const bool speakersReady=std::all_of(s.speakers.begin(),s.speakers.end(),[](const Text* t) {
        return t->initialized && (t->finished || t->cursor==t->tokens.size());
    });
    const bool finishSingle=!s.speakers.empty() && singlePages && allowSkip && confirm;
    int start=lua_gettop(L)+1;
    if (!lua_checkstack(L,static_cast<int>(s.refs.size())+16)) throw std::runtime_error("too many text objects");
    if(lua_isinteger(L,2)) lua_rawgeti(L,LUA_REGISTRYINDEX,lua_tointeger(L,2));
    else for (int ref:s.refs) lua_rawgeti(L,LUA_REGISTRYINDEX,ref);
    int end=lua_gettop(L);
    for (int obj=start;obj<=end;++obj) {
        if(!lua_isinteger(L,2) && deathScreenActive(L)) return 0;
        auto* text=static_cast<Text*>(luaL_testudata(L,obj,textType));
        if(!text) continue;
        auto& t=*text;
        if (!t.visible || (s.encounterFrozen && (t.battle || t.encounterCaption))) continue;
        if(!t.paused && t.cursor<t.tokens.size()) t.faceTime+=frames/60;
        if (t.initialized && t.cursor==t.tokens.size()) {
            t.autoElapsed+=frames;
            if ((t.mode=="manual" && !t.speech && confirm && !t.blockAdvance) ||
                (t.mode=="auto" && t.autoElapsed+1e-8>=t.autoFrames)) nextPage(L,obj,t,true);
        } else {
            bool skip=t.speech?finishSingle || (cancel && !singlePages && allowSkip):cancel && !t.noSkip;
            process(L,obj,t,frames,skip && !t.gameOver && !t.blockAdvance?skipMode(L,obj,t,true):Skip::none);
        }
        if(t.visible && t.finished && !t.speech && (!t.battle || t.cursor==t.tokens.size()))
            nextPage(L,obj,t,true);
        if(t.visible) advanceTextEffects(s,t,frames/60);
    }
    if(s.encounterFrozen) return 0;
    const bool advanceAll=std::any_of(s.speakers.begin(),s.speakers.end(),[](const Text* t){return t->advanceGroup;});
    bool manualAdvance=!s.speakers.empty() && !finishSingle && confirm && speakersReady;
    if(manualAdvance) {
        lua_getglobal(L,"Arena");lua_getfield(L,-1,"isResizing");
        manualAdvance=!lua_toboolean(L,-1);lua_pop(L,2);
    }
    bool allFinished=!s.speakers.empty() && std::all_of(s.speakers.begin(),s.speakers.end(),[](const Text* t){return t->finished;});
    if(advanceAll || allFinished || manualAdvance || (finishSingle && std::all_of(s.speakers.begin(),s.speakers.end(),[](const Text* t){return t->cursor==t->tokens.size();}))) {
        for(int obj=start;obj<=end;++obj) {
            auto* t=static_cast<Text*>(luaL_testudata(L,obj,textType));
            if(t && t->visible && t->speech) nextPage(L,obj,*t,true);
        }
        updateSpeakingGroup(L);
    }
    return 0;
}
void drawBubble(lua_State* L,const Text& t,Rectangle box) {
    const float sx=std::abs(t.sx),sy=std::abs(t.sy);
    if(sx==0 || sy==0)return;
    auto& cache=scene(L).bubbleParts;
    auto part=[&](const char* name,Vector2 position,float angle=0.f,bool centered=false) {
        auto [it,inserted]=cache.try_emplace(name);
        if(inserted) {
            const char* env=std::getenv("UTPR_OVERWORLD_ASSETS");
            auto root=env && *env?fs::u8path(env):applicationDirectory()/"ow-assets";
            auto path=root/"speech"/(std::string(name)+".png");
            if(fs::is_regular_file(path))it->second=loadSpriteTexture(path);
        }
        auto tex=it->second;
        if(!tex.id)return false;
        float w=tex.width*sx,h=tex.height*sy;
        DrawTexturePro(tex,{0,0,float(tex.width),float(tex.height)},{position.x,position.y,w,h},
                       centered?Vector2{w/2,h/2}:Vector2{},angle,WHITE);
        return true;
    };
    float x=box.x,y=box.y,w=box.width,h=box.height;
    bool vertical=t.tail=="up" || t.tail=="down";
    float span=std::max(0.f,(vertical?w/sx:h/sy)-20);
    float offset=t.tailCentered?0:t.tailPercent?std::nearbyint(t.tailPosition*span)-span/2:
                 std::clamp(t.tailPosition<0?t.tailPosition:t.tailPosition-span/2,-span/2,span/2);
    Vector2 tip=vertical?Vector2{x+w/2+offset*sx,t.tail=="up"?y:y+h}:
                          Vector2{t.tail=="left"?x:x+w,y+h/2-offset*sy};
    float angle=t.tail=="up"?90.f:t.tail=="right"?180.f:t.tail=="down"?270.f:0.f;
    if(t.tail!="none")part("speechthingshadow",tip,angle,true);
    DrawRectangleRec({x,y+20*sy,w,h-40*sy},BLACK);
    DrawRectangleRec({x+20*sx,y,w-40*sx,h},BLACK);
    DrawRectangleRec({x+2*sx,y+16*sy,w-4*sx,h-32*sy},WHITE);
    DrawRectangleRec({x+18*sx,y+2*sy,w-36*sx,h-4*sy},WHITE);
    if(part("topleftcorner",{x,y})) {
        part("toprightcorner",{x+w-20*sx,y});
        part("bottomleftcorner",{x,y+h-20*sy});
        part("bottomrightcorner",{x+w-20*sx,y+h-20*sy});
    } else {
        DrawRectangleRounded(box,.35f,6,BLACK);
        DrawRectangleRounded({x+2*sx,y+2*sy,w-4*sx,h-4*sy},.35f,6,WHITE);
    }
    if(t.tail!="none")part("speechthing",tip,angle,true);
}
void drawGlyph(FontData& f,const std::string& glyph,Rectangle rect,Vector2 position,float sx,float sy,float rotation,Color tint) {
    if(glyph==" ") return;
    loadFontTexture(f.texture,f.image);
    if(f.texture.id) {
        rect.y=f.texture.height-rect.y-rect.height;
        Rectangle dest{position.x,position.y,std::abs(rect.width*sx),std::abs(rect.height*sy)};
        if(sx<0) rect.width=-rect.width;
        if(sy<0) rect.height=-rect.height;
        DrawTexturePro(f.texture,rect,dest,{0,0},-rotation,tint);
    }
}
bool textOrigin(lua_State* L,int obj,const Text& t,Vector2& origin) {
    auto p=textPosition(L,t,true);
    if(t.container && t.hudText) {
        auto axis=textContainerAxes(*t.container);
        p.x+=axis[0]*t.contentOffset.x+axis[2]*t.contentOffset.y;
        p.y+=axis[1]*t.contentOffset.x+axis[3]*t.contentOffset.y;
    }
    float left=p.x,top=480-p.y;
    if(t.speech) {
        auto& b=*t.speech;
        if(t.speechAnchor==LUA_NOREF) return false;
        lua_rawgeti(L,LUA_REGISTRYINDEX,t.speechAnchor);
        lua_getfield(L,-1,"isactive");bool alive=lua_toboolean(L,-1)!=0;lua_pop(L,1);
        if(!alive){lua_pop(L,1);return false;}
        left=std::round(field(L,-1,"absx",0));
        top=std::round(480-field(L,-1,"absy",0));
        lua_pop(L,1);
        left+=b.insetX;top+=b.insetTop+battleFontTopInset(L,t.font.c_str())-t.speechGrowth;
    } else if(t.battle) {
        auto anchor=battleTextAnchor(L);
        left=anchor.x;top=480-anchor.y+battleFontTopInset(L,t.font.c_str());
    }
    origin={t.gameOver?left-1:left,480-top};
    return true;
}
void drawHudBacking(const Text& t,Vector2 origin) {
    const auto count=std::min(t.shown,t.letters.size());
    for(size_t i=0;i<count;) {
        if(t.letters[i].glyph==" ") {++i;continue;}
        float left=t.letters[i].x,right=left,top=t.letters[i].y,bottom=top;
        do {
            const auto& g=t.letters[i++];
            right=std::max(right,g.x+g.source.width*g.glyphScale);
            top=std::min(top,g.y);
            bottom=std::max(bottom,g.y+g.source.height*g.glyphScale);
        } while(i<count && t.letters[i].glyph!=" ");
        const float x1=origin.x+(left-2)*t.sx, x2=origin.x+(right+2)*t.sx;
        const float y1=480-origin.y+(top-2)*t.sy, y2=480-origin.y+(bottom+2)*t.sy;
        DrawRectangleRec({std::min(x1,x2),std::min(y1,y2),std::abs(x2-x1),std::abs(y2-y1)},
                         {0,0,0,spriteColorByte(t.tint[3])});
    }
}
void drawContents(lua_State* L,const Text& t,Vector2 origin) {
    float h=std::max(40.f,24+(t.bubbleHeight==-1 ? t.height : t.bubbleHeight));
    float w=t.maxWidth+20;
    float left=origin.x, top=480-origin.y;
    if(!t.face.frames.empty()) {
        bool idle=t.cursor==t.tokens.size() || t.paused || !t.waitKey.empty();
        size_t frame=static_cast<size_t>(std::fmod(t.faceTime/t.face.period,t.face.frames.size()));
        const auto& file=idle?t.face.rest:t.face.frames[frame];
        auto& tex=scene(L).portraits[file];
        if(!tex.id) { tex=loadSpriteTexture(file); if(tex.id) SetTextureFilter(tex,TEXTURE_FILTER_POINT); }
        if(tex.id) DrawTexture(tex,95-tex.width/2,(t.y>240?87:397)-tex.height/2,WHITE);
    }
    if(t.speech) {
        auto& b=*t.speech;
        if(!b.texture.id)b.texture=loadSpriteTexture(b.image);
        if(b.texture.id && !t.letters.empty()) {
            Rectangle bounds{left-b.insetX,top-b.insetTop-battleFontTopInset(L,t.font.c_str()),
                             float(b.texture.width),float(b.texture.height)};
            if(t.speechGrowth>0) {
                // Extend one row from the straight sides. The rounded corners and the
                // tail pointing at the speaker keep their original pixels.
                const int middle=static_cast<int>(b.region.height)/2;
                NPatchInfo patch{b.region,0,middle,0,static_cast<int>(b.region.height)-middle-1,NPATCH_THREE_PATCH_VERTICAL};
                bounds.height+=t.speechGrowth;
                DrawTextureNPatch(b.texture,patch,bounds,{0,0},0,WHITE);
            } else DrawTexturePro(b.texture,b.region,bounds,{0,0},0,WHITE);
        }
    } else if(!t.battle && t.bubble) {
        float bubbleTop=t.luaGlyphOrigin?24.f:10.f;
        drawBubble(L,t,{left-12*std::abs(t.sx),top-bubbleTop*std::abs(t.sy),w*std::abs(t.sx),h*std::abs(t.sy)});
    }
    if(t.hudBacking) drawHudBacking(t,origin);
    for(size_t i=0;i<t.letters.size();++i) {
        const auto& g=t.letters[i];
        bool shown=i<t.shown;
        if(!shown && !t.sprites) break;
        auto effect=motionOffset(t.motion[i]);
        if(t.sprites) setLetterAppearance(*t.sprites,i,shown,effect);
        else drawGlyph(*g.font,g.glyph,g.source,{left+(g.x+effect.x)*t.sx,top+(g.y-effect.y)*t.sy},
                       t.sx*g.glyphScale,t.sy*g.glyphScale,0,rendered(g.color));
    }
}
void draw(lua_State* L,int obj,const Text& t) {
    Vector2 origin{};
    if(!textOrigin(L,obj,t,origin)) return;
    if(t.container) {
        auto b=textContainerAxes(*t.container);
        const float matrix[]={b[0],-b[1],0,0,-b[2],b[3],0,0,0,0,1,0,0,0,0,1};
        rlPushMatrix();
        rlTranslatef(origin.x,480-origin.y,0);
        rlMultMatrixf(matrix);
        rlTranslatef(-origin.x,origin.y-480,0);
        try {drawContents(L,t,origin);}
        catch(...) {rlPopMatrix();throw;}
        rlPopMatrix();
    } else drawContents(L,t,origin);
    if(t.sprites) drawLetterSprites(L,*t.sprites);
}
void drawWithParent(lua_State* L,int obj,const Text& t) {
    userDataField(L,obj,"parent"); int parent=lua_gettop(L);
    if(lua_isuserdata(L,parent)) {
        lua_getfield(L,parent,"isactive");
        bool removed=lua_isboolean(L,-1) && !lua_toboolean(L,-1);
        lua_pop(L,1);
        if(removed){lua_pop(L,1);return;}
    }
    maskTextParent(L,parent,true);
    draw(L,obj,t);
    maskTextParent(L,parent,false);
    lua_pop(L,1);
}
int render(lua_State* L) {
    if(lua_isinteger(L,1)) {
        const bool inScene=lua_toboolean(L,2)!=0;
        lua_rawgeti(L,LUA_REGISTRYINDEX,lua_tointeger(L,1));
        auto* t=static_cast<Text*>(luaL_testudata(L,-1,textType));
        if(t && t->visible) {
            if(inScene) draw(L,lua_gettop(L),*t);
            else drawWithParent(L,lua_gettop(L),*t);
        }
        return 0;
    }
    if(lua_toboolean(L,2) || static_cast<EnemyPlane>(lua_tointeger(L,3))!=EnemyPlane::None) return 0;
    const std::string_view layer=luaL_checkstring(L,1);
    for (int ref:scene(L).refs) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,ref);
        auto* t=static_cast<Text*>(luaL_testudata(L,-1,textType));
        if(t && t->visible && !t->speech && !(t->container && hasTextPainter(*t->container))) {
            const std::string_view actual=t->layer=="BasisNewest"?"BelowArena":t->layer.c_str();
            if(actual==layer) draw(L,lua_gettop(L),*t);
        }
        lua_pop(L,1);
    }
    return 0;
}
} // namespace

int alignHudText(lua_State* L) {
    auto& t=*static_cast<Text*>(luaL_checkudata(L,1,textType));
    t.hudText=true;
    if(!lua_isnoneornil(L,3)) {
        t.compactHudSpaces=true;
        t.hudBacking=lua_toboolean(L,3);
    }
    if(!lua_isnoneornil(L,2)) {
        const float x=float(luaL_checknumber(L,2));
        Vector2 p{};
        textOrigin(L,1,t,p);
        auto a=textContainerAxes(*t.container);
        const float det=a[0]*a[3]-a[1]*a[2];
        if(std::abs(det)>1e-8f) {
            t.contentOffset.x+=a[3]*(x-p.x)/det;
            t.contentOffset.y-=a[1]*(x-p.x)/det;
        }
    }
    return 0;
}
void registerDialogue(lua_State* L) {
    luaL_newmetatable(L,textType);
    lua_pushcfunction(L,guarded<index>); lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,guarded<newIndex>); lua_setfield(L,-2,"__newindex");
    lua_pushcfunction(L,[](lua_State* vm){static_cast<Text*>(lua_touserdata(vm,1))->~Text();return 0;});
    lua_setfield(L,-2,"__gc"); lua_pop(L,1);
    Scene& s=*new(lua_newuserdata(L,sizeof(Scene))) Scene;
    luaL_newmetatable(L,"utpr.dialogue.scene");
    lua_pushcfunction(L,[](lua_State* vm){static_cast<Scene*>(lua_touserdata(vm,1))->~Scene();return 0;});
    lua_setfield(L,-2,"__gc"); lua_setmetatable(L,-2);
    lua_rawsetp(L,LUA_REGISTRYINDEX,&sceneKey);
    lua_getglobal(L,"UTPRDefaultRoot");
    if(lua_isstring(L,-1)) s.defaultRoot=fs::u8path(lua_tostring(L,-1));
    lua_pop(L,1);
    for (auto name:{"CreateText","BattleDialog","BattleDialogue"}) {
        lua_pushboolean(L,std::strcmp(name,"CreateText")!=0); lua_pushcclosure(L,guarded<make>,1); lua_setglobal(L,name);
    }
}
void pushShopTextConstructor(lua_State* L,bool decorated) {
    lua_pushboolean(L,false);lua_pushnil(L);lua_pushnil(L);lua_pushboolean(L,false);
    lua_pushboolean(L,decorated);lua_pushcclosure(L,guarded<make>,5);
}
void pushGameOverTextConstructor(lua_State* L) {lua_pushcfunction(L,guarded<makeGameOver>);}
std::vector<std::string> itemDescriptionPages(lua_State* L,const std::string& title,const char* description) {
    Text preview;
    preview.font="uidialog";
    preview.maxWidth=overworldDialogWidth;
    preview.indentWrappedLines=true;
    auto fits=[&](const std::string& raw) {
        preview.tokens=parse(utpr::regularMessage(raw));
        layout(L,preview);
        // Leave the frame border and the text's top and bottom insets clear.
        return preview.height<=120;
    };
    std::string remaining="\""+title+"\"\n"+description;
    std::vector<std::string> pages;
    while(!fits(remaining)) {
        size_t cut=remaining.find_last_of(" \r\n");
        while(cut!=std::string::npos && !fits(remaining.substr(0,cut))) {
            if(cut==0) break;
            cut=remaining.find_last_of(" \r\n",cut-1);
        }
        if(cut==std::string::npos || cut==0) break;
        pages.push_back(remaining.substr(0,cut));
        remaining.erase(0,cut+1);
    }
    pages.push_back(std::move(remaining));
    return pages;
}
void pushOverworldTextConstructor(lua_State* L,int portraitsIndex,bool decorated,bool choiceQuestion) {
    bool hasFaces=portraitsIndex!=0 && !lua_isnoneornil(L,portraitsIndex);
    lua_pushboolean(L,false); lua_pushnil(L);
    if(hasFaces) lua_pushvalue(L,portraitsIndex); else lua_pushnil(L);
    lua_pushboolean(L,true); lua_pushboolean(L,decorated); lua_pushboolean(L,choiceQuestion);
    lua_pushcclosure(L,guarded<make>,6);
}
void markEncounterCaption(lua_State* L,int obj) {
    if(auto* text=static_cast<Text*>(luaL_testudata(L,obj,textType))) text->encounterCaption=true;
    useCaptionOrigin(L,obj);
}
void useCaptionOrigin(lua_State* L,int obj) {
    if(auto* text=static_cast<Text*>(luaL_testudata(L,obj,textType)); text && text->luaGlyphOrigin) {
        text->luaGlyphOrigin=false;
        if(text->container) {
            hideTextContainer(L,*text->container);
            text->container.reset();
        }
        layout(L,*text);
    }
}
void freezeEncounterText(lua_State* L,bool frozen) {scene(L).encounterFrozen=frozen;}
void stepDialogue(lua_State* L,double dt) {
    lua_pushcfunction(L,guarded<tick>); lua_pushnumber(L,dt); call(L,1);
}
void stepOnlyText(lua_State* L,int registryRef,double dt) {
    lua_pushcfunction(L,guarded<tick>); lua_pushnumber(L,dt); lua_pushinteger(L,registryRef); call(L,2);
}
void drawOnlyText(lua_State* L,int registryRef) {
    if(!IsWindowReady()) return;
    lua_pushcfunction(L,guarded<render>); lua_pushinteger(L,registryRef); call(L,1);
}
std::optional<Vector2> textChoiceCursor(lua_State* L,int ref,int segment) {
    lua_rawgeti(L,LUA_REGISTRYINDEX,ref);
    auto* t=static_cast<Text*>(luaL_testudata(L,-1,textType));
    lua_pop(L,1);
    if(!t) return {};
    size_t glyph=0;
    for(const auto& token:t->tokens) {
        if(!token.command.empty()) continue;
        if(token.glyph=="\n" || token.glyph=="\r" || token.glyph=="\t") --segment;
        if(!token.printable) continue;
        const auto& g=t->letters[glyph++];
        if(segment==0 && token.glyph!=" ")
            return Vector2{t->x+g.x-16,480-t->y+g.y+g.source.height*g.glyphScale-8};
    }
    return {};
}
void drawDialogueLayer(lua_State* L,const SceneLayer& layer) {
    lua_pushcfunction(L,guarded<render>);lua_pushstring(L,layer.name.c_str());
    lua_pushboolean(L,layer.projectile);lua_pushinteger(L,static_cast<int>(layer.enemies));call(L,3);
}
bool dialogueActive(lua_State* L) { return scene(L).battle!=nullptr || !scene(L).speakers.empty(); }
void closeMonsterDialogue(lua_State* L) {
    while(!scene(L).speakers.empty())deactivate(L,*scene(L).speakers.back(),true);
}
void closeBattleDialogue(lua_State* L) {
    if (auto* t=scene(L).battle) deactivate(L,*t,true);
    closeMonsterDialogue(L);
}
void startMonsterDialogue(lua_State* L,const std::vector<std::string>& pages,const std::vector<int>& owners) {
    if (pages.empty()) return;
    if (pages.size()!=owners.size()) throw std::runtime_error("dialogue needs one owner per page");
    for(size_t first=0;first<owners.size();) {
        size_t end=first+1;
        while(end<owners.size() && owners[end]==owners[first])++end;
        lua_pushboolean(L,true);
        lua_createtable(L,static_cast<int>(end-first),0);
        for(size_t i=first;i<end;++i) {
            lua_rawgeti(L,LUA_REGISTRYINDEX,owners[i]); lua_rawseti(L,-2,i-first+1);
        }
        lua_pushcclosure(L,guarded<make>,2);
        lua_createtable(L,static_cast<int>(end-first),0);
        for(size_t i=first;i<end;++i) {
            lua_pushlstring(L,pages[i].data(),pages[i].size()); lua_rawseti(L,-2,i-first+1);
        }
        call(L,1); first=end;
    }
}
namespace {
float caption(lua_State* L,const char* utf8,int x,int y,int size,const char* fontName,Color tint,bool render,float spacing) {
    if(!utf8 || !*utf8) return 0;
    const std::string name=fontName && *fontName ? fontName:"uidialog";
    FontData& selected=font(L,name);
    const float scale=size>0 ? size/std::max(1.f,selected.lineHeight):1.f;
    const std::string text=utf8;
    float width=0,pen=0,line=0;
    for(size_t i=0;i<text.size();) {
        if(text[i]=='\r' && i+1<text.size() && text[i+1]=='\n') ++i;
        auto end=nextCharacter(text,i);
        const auto ch=text.substr(i,end-i); i=end;
        if(ch=="\n" || ch=="\r") { pen=0; line+=selected.lineHeight; continue; }
        auto match=selectGlyph(L,selected,ch);
        if(!match.glyph) continue;
        const auto& g=*match.glyph;
        if(render) {
            float top=line+selected.baseline-(g.rect.height+g.rise)*match.scale;
            drawGlyph(*match.font,ch,g.rect,{x+pen*scale,y+top*scale},scale*match.scale,scale*match.scale,0,tint);
        }
        pen+=g.rect.width*match.scale;
        if(ch!=" ") width=std::max(width,pen);
        pen+=spacing<0?selected.spacing:spacing;
    }
    return width*scale;
}
}
void drawCaptionFont(lua_State* L,const char* utf8,int x,int y,int size,const char* fontName,Color tint,float spacing) {
    if(IsWindowReady()) caption(L,utf8,x,y,size,fontName,tint,true,spacing);
}
int measureCaptionFont(lua_State* L,const char* utf8,int size,const char* fontName,float spacing) {
    return static_cast<int>(std::ceil(caption(L,utf8,0,0,size,fontName,WHITE,false,spacing)));
}
float captionGlyphAdvance(lua_State* L,const std::string& glyph,const char* fontName,float spacing) {
    auto match=selectGlyph(L,font(L,fontName),glyph);
    return match.glyph?match.glyph->rect.width*match.scale+spacing:0;
}
float fontLineSpacing(lua_State* L,const char* name) { return font(L,name).lineHeight; }
int overworldSelectionY(lua_State* L,int textRef,int row) {
    lua_rawgeti(L,LUA_REGISTRYINDEX,textRef);
    auto& t=*static_cast<Text*>(luaL_checkudata(L,-1,textType));
    lua_pop(L,1);
    float y=480-t.y+1;
    if(!t.letters.empty()) {
        const auto& first=t.letters.front();
        y+=first.y+first.source.height*first.glyphScale/2;
    }
    return static_cast<int>(std::round(y+row*font(L,"uidialog").lineHeight));
}
float battleFontTopInset(lua_State* L,const char* name) {
    const auto& f=font(L,name);
    return f.lineHeight-f.baseline-2;
}
void drawCaption(lua_State* L,const char* utf8,int x,int y,int size) {
    drawCaptionFont(L,utf8,x,y,size,"uidialog",WHITE);
}

void clearSceneText(lua_State* L) {
    auto& texts=scene(L);
    while(!texts.refs.empty()) {
        lua_rawgeti(L,LUA_REGISTRYINDEX,texts.refs.back());
        auto* text=static_cast<Text*>(luaL_checkudata(L,-1,textType));
        deactivate(L,*text,true);
        lua_pop(L,1);
    }
}
