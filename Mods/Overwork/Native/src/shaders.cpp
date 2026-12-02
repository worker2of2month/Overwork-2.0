#include "shaders.hpp"
#include "png_image.hpp"
#include "platform.hpp"
#include <lua.hpp>
#include <rlgl.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <cctype>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <iterator>
#include <map>
#include <new>
#include <regex>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace fs = std::filesystem;
namespace {
using Keys=std::set<std::string>;
struct Stages { fs::path vertex, fragment; };
struct Property {
    std::string kind;
    std::vector<float> values;
    fs::path texture;
    std::string defaultTexture;
};
struct Resources {
    std::array<fs::path,2> roots;
    fs::path cache;
    std::map<fs::path,std::string> fingerprints;
    std::map<fs::path,Texture2D> textures;
    RenderTexture2D target{};
    int screen=LUA_NOREF;
    ~Resources() {
        if (!IsWindowReady()) return;
        for(auto& pair:textures) if(pair.second.id) UnloadTexture(pair.second);
        if(target.id) UnloadRenderTexture(target);
    }
};
char resourcesKey;
constexpr auto typeName="utpr.shader";
Resources& resources(lua_State* L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&resourcesKey);
    auto* s=static_cast<Resources*>(lua_touserdata(L,-1)); lua_pop(L,1);
    return *s;
}
std::string lower(std::string name) {
    for(auto& c:name) c=static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return name;
}
fs::path relative(const char* name) {
    fs::path path=fs::u8path(name);
    if(path.empty() || path.has_root_path() || std::find(path.begin(),path.end(),fs::path(".."))!=path.end())
        throw std::runtime_error("invalid asset name: "+std::string(name));
    return path;
}
std::string read(const fs::path& path) {
    std::ifstream f(path,std::ios::binary);
    if(!f) throw std::runtime_error("missing shader source: "+path.u8string());
    return {std::istreambuf_iterator<char>(f),{}};
}
std::string fingerprint(Resources& r,const fs::path& path) {
    if(auto it=r.fingerprints.find(path);it!=r.fingerprints.end()) return it->second;
    std::uint64_t hash=14695981039346656037ULL;
    for(unsigned char c:read(path)) { hash^=c; hash*=1099511628211ULL; }
    std::ostringstream out; out<<std::setfill('0')<<std::setw(16)<<std::hex<<hash;
    return r.fingerprints.emplace(path,out.str()).first->second;
}
std::string addDefines(std::string source,const Keys& keys) {
    if(source.empty() || keys.empty()) return source;
    std::string defines;
    for(const auto& key:keys) defines+="#define "+key+" 1\n";
    auto start=source.find("#version");
    auto offset=start==std::string::npos ? 0 : source.find('\n',start)+1;
    source.insert(offset,defines); return source;
}
}

struct ShaderHandle {
    Resources* resources=nullptr;
    bool active=false, imported=false, screen=false;
    Shader program{};
    int wrapX=RL_TEXTURE_WRAP_CLAMP,wrapY=RL_TEXTURE_WRAP_CLAMP;
    std::map<Keys,Stages> variants;
    Keys keywords,available;
    std::map<std::string,Property> properties;
    std::map<std::string,std::string> gpuTypes;
    std::map<std::string,int> locations;
    void unload() {
        if(program.id && IsWindowReady()) UnloadShader(program);
        program={}; locations.clear();
    }
    void clear() {
        unload(); active=false; imported=false;
        variants.clear(); keywords.clear(); available.clear(); properties.clear(); gpuTypes.clear();
        wrapX=wrapY=RL_TEXTURE_WRAP_CLAMP;
    }
    ~ShaderHandle(){unload();}
};
namespace {
void manifest(ShaderHandle& h,const fs::path& path) {
    std::istringstream input(read(path)); std::string line;
    while(std::getline(input,line)) {
        std::istringstream row(line); std::string type;
        row>>type;
        if(type=="property") {
            std::string name; Property p; row>>p.kind>>name;
            if(p.kind=="texture") row>>p.defaultTexture;
            else {float v; while(row>>v) p.values.push_back(v);}
            h.properties.emplace(name,std::move(p));
        } else if(type=="variant") {
            std::string vert,frag,k; row>>vert>>frag;
            Keys keys;
            while(row>>k) {keys.insert(k);h.available.insert(k);}
            h.variants.emplace(std::move(keys),Stages{path.parent_path()/relative(vert.c_str()),path.parent_path()/relative(frag.c_str())});
        }
    }
    h.imported=true;
}
void selectVariant(ShaderHandle& h) {
    Keys chosen;
    if(h.imported) std::set_intersection(h.keywords.begin(),h.keywords.end(),h.available.begin(),h.available.end(),std::inserter(chosen,chosen.end()));
    auto it=h.variants.find(chosen);
    if(it==h.variants.end()) throw std::runtime_error("unsupported shader keyword combination");
    std::string vs=it->second.vertex.empty() ? "" : read(it->second.vertex);
    std::string fs=read(it->second.fragment);
    if(!h.imported) {vs=addDefines(std::move(vs),h.keywords);fs=addDefines(std::move(fs),h.keywords);}
    if(fs.find("void main")==std::string::npos) throw std::runtime_error("fragment shader has no main()");
    auto uniforms=vs+"\n"+fs;
    static const std::regex uniform(R"(\buniform\s+(?:lowp\s+|highp\s+|mediump\s+)?(float|int|vec[234]|mat4|sampler2D)\s+(\w+)\s*(\[\s*(\d+)\s*\])?\s*;)");
    std::map<std::string,std::string> gpuTypes;
    for(std::sregex_iterator i(uniforms.begin(),uniforms.end(),uniform),e;i!=e;++i) {
        std::string kind=(*i)[1],name=(*i)[2]; gpuTypes[name]=kind;
        if(!h.imported && !h.properties.count(name)) {
            Property p;
            if(kind=="sampler2D") { p.kind="texture";p.defaultTexture="white"; }
            else {
                p.kind=kind=="vec4" ? "vector" : kind=="mat4" ? "matrix" : kind;
                size_t width=(kind=="mat4" ? 16 : kind.rfind("vec",0)==0 ? size_t(kind.back()-'0') : 1);
                size_t n=(*i)[4].matched ? std::stoul((*i)[4]) : 1;
                if(n>65536) throw std::runtime_error("shader array is too large");
                if((*i)[4].matched) p.kind+="array";
                p.values.resize(n*width);
            }
            h.properties.emplace(name,std::move(p));
        }
    }
    Shader candidate{};
    if(IsWindowReady()) {
        candidate=LoadShaderFromMemory(vs.empty()?nullptr:vs.c_str(),fs.c_str());
        if(!candidate.id || candidate.id==rlGetShaderIdDefault()) throw std::runtime_error("GPU rejected shader: "+it->second.fragment.u8string());
    }
    h.unload(); h.program=candidate; h.gpuTypes=std::move(gpuTypes); h.active=true;
}
void load(ShaderHandle& h,const char* bundle,const char* name) {
    auto bundlePath=relative(bundle),leaf=relative(name);
    h.clear();
    try {
        for(const auto& root:h.resources->roots) {
            auto directory=root/"Shaders"/bundlePath;
            auto native=directory/leaf; native+=".frag";
            if(fs::is_regular_file(native)) {
                auto vert=directory/leaf; vert+=".vert";
                h.variants[{}]={fs::is_regular_file(vert)?vert:fs::path{},native};
                selectVariant(h); return;
            }
            auto original=directory/"linux";
            if(!fs::is_regular_file(original)) continue;
            auto metadata=h.resources->cache/fingerprint(*h.resources,original)/fs::u8path(lower(leaf.u8string()))/"shader.meta";
            if(!fs::is_regular_file(metadata))
                throw std::runtime_error("shader missing from imported bundle; run import_shaders.py: "+metadata.u8string());
            manifest(h,metadata); selectVariant(h); return;
        }
        throw std::runtime_error("shader not found: "+std::string(bundle)+"/"+name);
    } catch(...) {h.clear();throw;}
}
int location(ShaderHandle& h,const std::string& name) {
    auto it=h.locations.find(name);
    if(it!=h.locations.end()) return it->second;
    return h.locations[name]=GetShaderLocation(h.program,name.c_str());
}
void scalars(lua_State* L,int index,std::vector<float>& dest,int min,int max) {
    luaL_checktype(L,index,LUA_TTABLE); index=lua_absindex(L,index);
    int n=static_cast<int>(lua_rawlen(L,index));
    if(n<min || n>max) throw std::runtime_error("incorrect shader component count");
    for(int j=1;j<=n;++j) {
        lua_rawgeti(L,index,j);
        double v=luaL_checknumber(L,-1);
        if(!std::isfinite(v)) throw std::runtime_error("expected finite shader component");
        dest.push_back(static_cast<float>(v)); lua_pop(L,1);
    }
}
void decode(lua_State* L,int index,const std::string& kind,std::vector<float>& dest) {
    if(kind=="float" || kind=="int") {
        double v=luaL_checknumber(L,index);
        if(!std::isfinite(v)) throw std::runtime_error("expected finite shader value");
        dest.push_back(static_cast<float>(kind=="int"?std::trunc(v):v));
    } else if(kind=="matrix") {
        index=lua_absindex(L,index); luaL_checktype(L,index,LUA_TTABLE);
        if(lua_rawlen(L,index)!=4) throw std::runtime_error("expected four matrix rows");
        for(int j=1;j<=4;++j) {lua_rawgeti(L,index,j);scalars(L,-1,dest,4,4);lua_pop(L,1);}
    } else if(kind=="color" || kind=="vector") {
        size_t start=dest.size();
        scalars(L,index,dest,kind=="color"?3:4,4);
        if(dest.size()-start==3) dest.push_back(1);
    } else throw std::runtime_error("unknown shader property type");
}
int stride(const std::string& type) { return type=="matrix"?16:type=="color"||type=="vector"?4:1; }
void encode(lua_State* L,const std::string& type,const float* values) {
    if(type=="float" || type=="int") {lua_pushnumber(L,values[0]);return;}
    lua_createtable(L,4,0);
    for(int i=0;i<4;++i) {
        if(type=="matrix") {
            lua_createtable(L,4,0);
            for(int j=0;j<4;++j) {lua_pushnumber(L,values[4*i+j]);lua_rawseti(L,-2,j+1);}
        } else lua_pushnumber(L,values[type=="vector"?(i+3)%4:i]);
        lua_rawseti(L,-2,i+1);
    }
}
bool isArray(const std::string& kind) {return kind.size()>5 && kind.compare(kind.size()-5,5,"array")==0;}
void setProperty(lua_State* L,ShaderHandle& h,const std::string& name,const std::string& kind) {
    Property p; p.kind=kind;
    if(kind=="texture") {
        auto requested=relative(luaL_checkstring(L,2)); requested+=".png";
        for(auto& root:h.resources->roots) {
            auto path=root/"Sprites"/requested;
            if(fs::is_regular_file(path)) {p.texture=path;break;}
        }
        if(p.texture.empty()) throw std::runtime_error("shader texture not found: "+requested.u8string());
    } else if(isArray(kind)) {
        luaL_checktype(L,2,LUA_TTABLE);
        std::string element=kind.substr(0,kind.size()-5);
        for(size_t j=1;j<=lua_rawlen(L,2);++j) {
            lua_rawgeti(L,2,j); decode(L,-1,element,p.values); lua_pop(L,1);
        }
    } else decode(L,2,kind,p.values);
    h.properties[name]=std::move(p);
}
void getProperty(lua_State* L,const Property& p,const std::string& kind) {
    std::string elem=isArray(kind)?kind.substr(0,kind.size()-5):kind;
    if(kind!=p.kind && !(kind=="float" && p.kind=="int") && !(kind=="int" && p.kind=="float") &&
       !(kind=="color" && p.kind=="vector") && !(kind=="vector" && p.kind=="color"))
        throw std::runtime_error("shader property has a different type");
    auto size=stride(elem);
    if(isArray(kind)) {
        lua_createtable(L,static_cast<int>(p.values.size()/size),0);
        for(size_t j=0;j+size<=p.values.size();j+=size) {encode(L,elem,&p.values[j]);lua_rawseti(L,-2,j/size+1);}
    } else {
        if(p.values.size()<size_t(size)) throw std::runtime_error("invalid shader property");
        encode(L,elem,p.values.data());
    }
}
int invoke(lua_State* L) {
    auto& h=*static_cast<ShaderHandle*>(lua_touserdata(L,lua_upvalueindex(1)));
    std::string op=lua_tostring(L,lua_upvalueindex(2));
    if(op=="Set") {load(h,luaL_checkstring(L,1),luaL_checkstring(L,2));return 0;}
    if(op=="Revert") {h.clear();return 0;}
    if(op=="Test") {
        std::string name=luaL_checkstring(L,1);
        auto slash=name.rfind('/');
        if(slash==std::string::npos) throw std::runtime_error("native Test expects bundle/shader");
        load(h,name.substr(0,slash).c_str(),name.substr(slash+1).c_str());return 0;
    }
    if(op=="Matrix") {
        std::vector<float> data;
        for(int i=1;i<=4;++i) scalars(L,i,data,4,4);
        encode(L,"matrix",data.data());return 1;
    }
    if(!h.active) throw std::runtime_error("shader is inactive");
    std::string name=luaL_checkstring(L,1);
    if(op=="HasProperty") {lua_pushboolean(L,h.properties.count(name)!=0);return 1;}
    if(op=="SetWrapMode") {
        static const std::map<std::string,int> modes={{"clamp",RL_TEXTURE_WRAP_CLAMP},{"repeat",RL_TEXTURE_WRAP_REPEAT},
            {"mirror",RL_TEXTURE_WRAP_MIRROR_REPEAT},{"mirroronce",RL_TEXTURE_WRAP_MIRROR_CLAMP}};
        int side=static_cast<int>(luaL_optinteger(L,2,0));
        if(!modes.count(lower(name)) || side<0 || side>2) throw std::runtime_error("invalid texture wrap mode or axis");
        if(side!=2) h.wrapX=modes.at(lower(name));
        if(side!=1) h.wrapY=modes.at(lower(name));
    } else if(op=="EnableKeyword" || op=="DisableKeyword") {
        static const std::regex identifier("[A-Za-z_][A-Za-z0-9_]*");
        if(!std::regex_match(name,identifier)) throw std::runtime_error("invalid shader keyword");
        Keys previous=h.keywords;
        if(op=="EnableKeyword") h.keywords.insert(name); else h.keywords.erase(name);
        if(h.keywords!=previous) {
            try {selectVariant(h);} catch(...) {h.keywords=std::move(previous);throw;}
        }
    } else if(op.compare(0,3,"Set")==0) setProperty(L,h,name,lower(op.substr(3)));
    else {
        auto it=h.properties.find(name);
        if(it==h.properties.end()) throw std::runtime_error("shader property not found: "+name);
        getProperty(L,it->second,lower(op.substr(3)));return 1;
    }
    return 0;
}
int safeInvoke(lua_State* L) {
    try{return invoke(L);} catch(const std::exception& e){lua_pushstring(L,e.what());}
    return lua_error(L);
}
int index(lua_State* L) {
    auto& h=*static_cast<ShaderHandle*>(luaL_checkudata(L,1,typeName));
    std::string key=luaL_checkstring(L,2);
    if(key=="isactive") {lua_pushboolean(L,h.active);return 1;}
    static const Keys methods={"Set","Test","Revert","SetWrapMode","HasProperty","EnableKeyword","DisableKeyword","SetColor","GetColor",
        "SetInt","GetInt","SetFloat","GetFloat","SetVector","GetVector","SetTexture","SetColorArray","GetColorArray",
        "SetFloatArray","GetFloatArray","SetVectorArray","GetVectorArray","Matrix","SetMatrix","GetMatrix","SetMatrixArray","GetMatrixArray"};
    if(!methods.count(key)) {lua_pushnil(L);return 1;}
    lua_pushvalue(L,1);lua_pushvalue(L,2);lua_pushcclosure(L,safeInvoke,2);return 1;
}
Texture2D lookupTexture(ShaderHandle& h,const Property& p) {
    auto& textures=h.resources->textures;
    fs::path key=p.texture.empty()?fs::path(":"+p.defaultTexture):p.texture;
    if(auto it=textures.find(key);it!=textures.end()) return it->second;
    Texture2D t{};
    if(!p.texture.empty()) t=loadSpriteTexture(p.texture);
    else {
        Color color=p.defaultTexture=="black"?BLACK:p.defaultTexture=="gray"?GRAY:WHITE;
        Image image=GenImageColor(1,1,color); t=LoadTextureFromImage(image); UnloadImage(image);
    }
    if(!t.id) throw std::runtime_error("could not load shader texture: "+key.u8string());
    return textures.emplace(key,t).first->second;
}
void upload(ShaderHandle& h,const std::string& name,const Property& p) {
    auto gpu=h.gpuTypes.find(name);
    if(gpu==h.gpuTypes.end()) return;
    int loc=location(h,name);
    if(loc<0) return;
    if(p.kind=="texture") {SetShaderValueTexture(h.program,loc,lookupTexture(h,p));return;}
    if(p.values.empty()) return;
    auto& type=gpu->second;
    if(type=="mat4" && p.values.size()%16==0) {
        std::vector<Matrix> matrices(p.values.size()/16);
        static_assert(sizeof(Matrix)==16*sizeof(float));
        std::memcpy(matrices.data(),p.values.data(),matrices.size()*sizeof(Matrix));
        rlEnableShader(h.program.id);rlSetUniformMatrices(loc,matrices.data(),static_cast<int>(matrices.size()));
    } else if(type=="int") {
        std::vector<int> integers(p.values.begin(),p.values.end());
        SetShaderValueV(h.program,loc,integers.data(),SHADER_UNIFORM_INT,static_cast<int>(integers.size()));
    } else {
        int count=type=="vec4"?4:type=="vec3"?3:type=="vec2"?2:1;
        if(p.values.size()%count==0)
            SetShaderValueV(h.program,loc,p.values.data(),SHADER_UNIFORM_FLOAT+count-1,static_cast<int>(p.values.size()/count));
    }
}
void fixed(ShaderHandle& h,Texture2D tex) {
    float size[4]={1.f/std::max(1,tex.width),1.f/std::max(1,tex.height),float(tex.width),float(tex.height)};
    float t=static_cast<float>(GetTime()); float time[4]={t/20,t,2*t,3*t};
    const float st[4]={1,1,0,0},clip[4]={-1e9f,-1e9f,1e9f,1e9f};
    float flip=h.screen?0.f:1.f;
    SetShaderValue(h.program,location(h,"_MainTex_TexelSize"),size,SHADER_UNIFORM_VEC4);
    SetShaderValue(h.program,location(h,"_MainTex_ST"),st,SHADER_UNIFORM_VEC4);
    SetShaderValue(h.program,location(h,"_ClipRect"),clip,SHADER_UNIFORM_VEC4);
    SetShaderValue(h.program,location(h,"_Time"),time,SHADER_UNIFORM_VEC4);
    SetShaderValue(h.program,location(h,"nativeFlipY"),&flip,SHADER_UNIFORM_FLOAT);
}
Texture2D wrapped{};
} // namespace

ShaderHandle* pushNewShader(lua_State* L) {
    auto* h=new(lua_newuserdata(L,sizeof(ShaderHandle))) ShaderHandle;
    h->resources=&resources(L);luaL_setmetatable(L,typeName);
    return h;
}
void pushScreenShader(lua_State* L) {lua_rawgeti(L,LUA_REGISTRYINDEX,resources(L).screen);}
void changeShaderMod(lua_State* L,const fs::path& root) {resources(L).roots[0]=root;}
void registerShaders(lua_State* L) {
    luaL_newmetatable(L,typeName);
    lua_pushcfunction(L,index);lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,[](lua_State* vm){static_cast<ShaderHandle*>(lua_touserdata(vm,1))->~ShaderHandle();return 0;});
    lua_setfield(L,-2,"__gc");lua_pop(L,1);
    auto* r=new(lua_newuserdata(L,sizeof(Resources))) Resources;
    luaL_newmetatable(L,"utpr.shader.resources");
    lua_pushcfunction(L,[](lua_State* vm){static_cast<Resources*>(lua_touserdata(vm,1))->~Resources();return 0;});
    lua_setfield(L,-2,"__gc");lua_setmetatable(L,-2);lua_rawsetp(L,LUA_REGISTRYINDEX,&resourcesKey);
    size_t i=0;
    for(auto key:{"UTPRModRoot","UTPRDefaultRoot"}) {
        lua_getglobal(L,key); if(lua_isstring(L,-1)) r->roots[i]=fs::u8path(lua_tostring(L,-1));lua_pop(L,1);++i;
    }
    const char* dir=std::getenv("UTPR_SHADER_ASSETS");
    r->cache=dir&&*dir ? fs::u8path(dir) : applicationDirectory()/"shader-assets";
    pushNewShader(L)->screen=true;r->screen=luaL_ref(L,LUA_REGISTRYINDEX);
}
bool beginObjectShader(ShaderHandle* h,Texture2D tex) {
    if(!h || !h->active || !IsWindowReady()) return false;
    if(!h->program.id) selectVariant(*h);
    BeginShaderMode(h->program);
    fixed(*h,tex);
    for(auto& pair:h->properties) upload(*h,pair.first,pair.second);
    auto main=h->properties.find("_MainTex");
    int use=main!=h->properties.end() && !main->second.texture.empty();
    int overrideLoc=location(*h,"nativePrimaryOverride");
    if(use && overrideLoc>=0) SetShaderValueTexture(h->program,overrideLoc,lookupTexture(*h,main->second));
    SetShaderValue(h->program,location(*h,"nativeUseOverride"),&use,SHADER_UNIFORM_INT);
    if(tex.id && (h->wrapX!=RL_TEXTURE_WRAP_CLAMP || h->wrapY!=RL_TEXTURE_WRAP_CLAMP)) {
        wrapped=tex;
        rlTextureParameters(tex.id,RL_TEXTURE_WRAP_S,h->wrapX);
        rlTextureParameters(tex.id,RL_TEXTURE_WRAP_T,h->wrapY);
    }
    return true;
}
void endObjectShader() {
    EndShaderMode();
    if(wrapped.id) {
        rlTextureParameters(wrapped.id,RL_TEXTURE_WRAP_S,RL_TEXTURE_WRAP_CLAMP);
        rlTextureParameters(wrapped.id,RL_TEXTURE_WRAP_T,RL_TEXTURE_WRAP_CLAMP);
        wrapped={};
    }
}
bool beginScreenShader(lua_State* L) {
    if(!IsWindowReady()) return false;
    auto& r=resources(L);
    pushScreenShader(L);auto* h=static_cast<ShaderHandle*>(lua_touserdata(L,-1));lua_pop(L,1);
    if(!h->active) return false;
    int w=GetScreenWidth(),height=GetScreenHeight();if(w<1 || height<1) return false;
    if(!r.target.id || r.target.texture.width!=w || r.target.texture.height!=height) {
        if(r.target.id) UnloadRenderTexture(r.target);
        r.target=LoadRenderTexture(w,height);
        if(!r.target.id) throw std::runtime_error("could not allocate screen shader framebuffer");
    }
    BeginTextureMode(r.target);
    return true;
}
void endScreenShader(lua_State* L) {
    auto& r=resources(L);EndTextureMode();
    pushScreenShader(L);
    auto* h=static_cast<ShaderHandle*>(lua_touserdata(L,-1));lua_pop(L,1);
    bool applied=beginObjectShader(h,r.target.texture);
    Rectangle src{0,0,float(r.target.texture.width),-float(r.target.texture.height)};
    DrawTextureRec(r.target.texture,src,{0,0},WHITE);
    if(applied) endObjectShader();
}
