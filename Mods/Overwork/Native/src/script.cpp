#include <lua.hpp>
#include <raylib.h>
#include "script.hpp"
#include <algorithm>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <limits>
#include <locale>
#include <mutex>
#include <random>
#include <stdexcept>
#include <string>

namespace fs=std::filesystem;
std::string uppercase(const std::string& value) {
    static const std::locale locale("");
    const auto& casing=std::use_facet<std::ctype<wchar_t>>(locale);
    std::string result;
    for(const char* c=value.c_str();*c;) {
        int bytes=0;
        int ch=GetCodepointNext(c,&bytes);
        c+=bytes;
        if(ch<=std::numeric_limits<wchar_t>::max()) ch=casing.toupper(static_cast<wchar_t>(ch));
        auto encoded=CodepointToUTF8(ch,&bytes);
        result.append(encoded,bytes);
    }
    return result;
}

void normalizeNotEqual(std::string &s) {
    auto longEnd = [&](size_t pos) {
        if (s[pos] != '[') return pos;
        size_t i=pos+1;
        while (i<s.size() && s[i]=='=') ++i;
        if (i>=s.size() || s[i]!='[') return pos;
        std::string end="]"+s.substr(pos+1,i-pos-1)+"]";
        size_t close=s.find(end,i+1);
        return close==std::string::npos?s.size():close+end.size();
    };
    size_t i=0;
    while (i<s.size()) {
        if (s[i]=='"' || s[i]=='\'') {
            char quote=s[i++];
            while(i<s.size()) {
                if(s[i]=='\\') i+=std::min<size_t>(2,s.size()-i);
                else if(s[i++]==quote) break;
            }
        } else if (s.compare(i,2,"--")==0) {
            i+=2;
            size_t next=i<s.size()?longEnd(i):i;
            if(next!=i) {i=next; continue;}
            size_t line=s.find_first_of("\r\n",i);
            i=line==std::string::npos?s.size():line;
        } else if (s[i]=='[' && longEnd(i)!=i) i=longEnd(i);
        else {
            if (s.compare(i,2,"!=")==0) s[i]='~';
            ++i;
        }
    }
}

namespace {
char rootsKey;
char fileLoadersKey;

bool inScriptRoot(lua_State* L,const fs::path& path) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&rootsKey);
    bool allowed=false;
    for(int i=1;i<=2;++i) {
        lua_geti(L,-1,i);
        auto root=fs::u8path(lua_tostring(L,-1));
        lua_pop(L,1);
        auto relative=path.lexically_relative(root);
        if(!relative.empty() && *relative.begin()!=".." && !relative.has_root_path()) allowed=true;
    }
    lua_pop(L,1);
    return allowed;
}

int loadFile(lua_State* L) {
    auto filename=luaL_checkstring(L,1);
    try {
        auto path=fs::weakly_canonical(fs::u8path(filename));
        if(path.extension()!=".lua" || !inScriptRoot(L,path))
            throw std::runtime_error("expected a Lua file under the mod or default script directory");
        std::ifstream file(path,std::ios::binary);
        if(!file) throw std::runtime_error("cannot open "+path.u8string());
        std::string source{std::istreambuf_iterator<char>(file),{}};
        if(source.compare(0,3,"\xef\xbb\xbf")==0) source.erase(0,3);
        normalizeNotEqual(source);
        int nargs=lua_gettop(L);
        if(luaL_loadbufferx(L,source.data(),source.size(),("@"+path.u8string()).c_str(),"t")!=LUA_OK) {
            lua_pushnil(L); lua_insert(L,-2); return 2;
        }
        if(nargs>=3) { lua_pushvalue(L,3); lua_setupvalue(L,-2,1); }
        return 1;
    } catch(const std::exception& e) {
        lua_pushnil(L); lua_pushstring(L,e.what()); return 2;
    }
}

constexpr char loaders[]=R"LUA(
local loadText, getMeta, searchpath = load, getmetatable, package.searchpath
local assetLoad,basePackage = loadfile,package
local nativePairs, nativeNext = pairs, next
function pairs(value)
    local iterator,state,first = nativePairs(value)
    if iterator ~= nativeNext or state ~= value or first ~= nil then return iterator,state,first end
    -- Animation libraries add generated variants while walking their originals.
    -- Lua's hash table may rehash during that walk and visit the same key twice.
    local keys={}
    for key in nativeNext,value do keys[#keys+1]=key end
    local i=0
    return function()
        while i<#keys do
            i=i+1
            local key=keys[i]
            local item=rawget(value,key)
            if item~=nil then return key,item end
        end
    end,value,nil
end
function load(source, name, mode, ...)
    return loadText(source, name, "t", ...)
end
function getmetatable(value)
    if type(value) == "userdata" then return "protected object" end
    return getMeta(value)
end
function dofile(name)
    local chunk, reason = assetLoad(name)
    if not chunk then error(reason,2) end
    return chunk()
end
package.searchers[2]=function(name)
    local filename, reason = searchpath(name,package.path)
    if not filename then return reason end
    local chunk, err = assetLoad(filename)
    if not chunk then error(err,2) end
    return chunk, filename
end
package.searchers[3],package.searchers[4],package.cpath,package.loadlib=nil,nil,nil,nil
local function makeRequire(environment, path)
    local pkg,busy = {loaded={},preload={},path=path},{}
    for key,value in pairs(basePackage) do
        if pkg[key]==nil then pkg[key]=value end
    end
    for key,value in pairs(basePackage.preload) do pkg.preload[key]=value end
    local function requireModule(name)
        local loaded=pkg.loaded
        if loaded[name] then return loaded[name] end
        if busy[name] then error("circular require: "..name,2) end
        local chunk=pkg.preload[name]
        if not chunk then
            local filename, err = pkg.searchpath(name,pkg.path)
            if not filename then error(err,2) end
            local reason
            chunk, reason = assetLoad(filename,"t",environment)
            if not chunk then error(reason,2) end
        end
        busy[name] = true
        local ok,value=pcall(chunk,name)
        busy[name]=nil
        if not ok then error(value,2) end
        if value~=nil then loaded[name]=value
        elseif loaded[name]==nil then loaded[name]=true end
        return loaded[name]
    end
    return requireModule,pkg
end
return function(env)
    env.require,env.package = makeRequire(env,basePackage.path)
    env.load = function(source, name, mode, ...)
        if select("#", ...) > 0 then return loadText(source,name,"t",...) end
        return loadText(source,name,"t",env)
    end
    local function loadLocal(path, mode, ...)
        if select("#", ...) > 0 then return assetLoad(path, mode, ...) end
        return assetLoad(path, mode, env)
    end
    env.loadfile = loadLocal
    env.dofile = function(path)
        local chunk, reason = loadLocal(path)
        if not chunk then error(reason, 2) end
        return chunk()
    end
end
)LUA";
}
void bindScriptFileLoaders(lua_State* L,int environment) {
    environment=lua_absindex(L,environment);
    lua_rawgetp(L,LUA_REGISTRYINDEX,&fileLoadersKey);
    lua_pushvalue(L,environment);
    if(lua_pcall(L,1,0,0)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
}
void setScriptRoots(lua_State* L,const fs::path& mod,const fs::path& defaults) {
    lua_newtable(L);
    int i=0;
    std::string paths;
    for(const auto* dir:{&mod,&defaults}) {
        auto root=fs::weakly_canonical(*dir/"Lua");
        lua_pushstring(L,root.u8string().c_str());lua_seti(L,-2,++i);
        if(!paths.empty()) paths+=";";
        paths+=(root/"?.lua").generic_u8string()+";"+(root/"Libraries/?.lua").generic_u8string();
    }
    lua_rawsetp(L,LUA_REGISTRYINDEX,&rootsKey);
    lua_getglobal(L,"package"); lua_pushstring(L,paths.c_str()); lua_setfield(L,-2,"path"); lua_pop(L,1);
}
void openModLibraries(lua_State* L,const fs::path& mod,const fs::path& defaults) {
    const luaL_Reg libs[]={{"_G",luaopen_base},{"coroutine",luaopen_coroutine},{"math",luaopen_math},
        {"table",luaopen_table},{"string",luaopen_string},{"utf8",luaopen_utf8},{"os",luaopen_os},{"package",luaopen_package}};
    for(auto& lib:libs) { luaL_requiref(L,lib.name,lib.func,1); lua_pop(L,1); }
    luaopen_debug(L);
    lua_newtable(L);
    lua_getfield(L,-2,"traceback"); lua_setfield(L,-2,"traceback");
    lua_setglobal(L,"debug"); lua_pop(L,1);
    // Lua 5.3 uses a process-wide generator. A nested shop or battle must
    // continue that stream, including a seed explicitly selected by the mod.
    static std::once_flag seed;
    std::call_once(seed,[L] {
        lua_getglobal(L,"math");lua_getfield(L,-1,"randomseed");
        lua_pushinteger(L,std::random_device{}() & 0x7fffffffu);
        if(lua_pcall(L,1,0,0)!=LUA_OK)throw std::runtime_error(lua_tostring(L,-1));
        lua_pop(L,1);
    });
    lua_getglobal(L,"os");
    for(auto name:{"execute","exit","getenv","remove","rename","setlocale","tmpname"}) {
        lua_pushnil(L); lua_setfield(L,-2,name);
    }
    lua_pop(L,1);
    setScriptRoots(L,mod,defaults);
    lua_register(L,"loadfile",loadFile);
    if(luaL_dostring(L,loaders)!=LUA_OK) throw std::runtime_error(lua_tostring(L,-1));
    lua_rawsetp(L,LUA_REGISTRYINDEX,&fileLoadersKey);
}
