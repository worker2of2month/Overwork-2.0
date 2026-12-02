#include <lua.hpp>
#include <filesystem>
#include <fstream>
#include <algorithm>
#include <iterator>
#include <stdexcept>
#include <string>
#include <vector>

namespace fs=std::filesystem;
namespace {
fs::path root;
constexpr char fileType[]="UTPRmaster.File";
struct File { fs::path relative; std::string mode; };
std::string arg(lua_State* L,int i) {
    size_t size=0;
    if(lua_type(L,i)!=LUA_TSTRING) throw std::runtime_error("expected string");
    const char* value=lua_tolstring(L,i,&size);
    return {value,size};
}
fs::path pathInMod(const fs::path& relative,bool allowRoot=false) {
    if(relative.has_root_path() || std::find(relative.begin(),relative.end(),"..")!=relative.end())
        throw std::runtime_error("expected a path inside the mod");
    auto result=fs::weakly_canonical(root/relative);
    auto within=result.lexically_relative(root);
    if(within.empty() || *within.begin()==".." || (!allowRoot && within=="."))
        throw std::runtime_error("expected a path inside the mod");
    return result;
}
std::string contents(const fs::path& path) {
    std::ifstream stream(path,std::ios::binary);
    if(!stream) throw std::runtime_error("cannot read "+path.u8string());
    return {std::istreambuf_iterator<char>(stream),{}};
}
void write(const fs::path& path,const std::string& bytes,bool append=false) {
    std::ofstream stream(path,std::ios::binary|(append?std::ios::app:std::ios::trunc));
    stream.exceptions(std::ios::badbit|std::ios::failbit);
    stream.write(bytes.data(),static_cast<std::streamsize>(bytes.size()));
    stream.close();
}
std::vector<std::string> lines(const std::string& text) {
    std::vector<std::string> result;
    size_t start=0;
    for (;;) {
        size_t end=text.find('\n',start);
        result.push_back(text.substr(start,end-start));
        if(end==std::string::npos) return result;
        start=end+1;
    }
}
void push(lua_State* L,const std::string& v) { lua_pushlstring(L,v.data(),v.size()); }
int fileMethod(lua_State* L) {
    auto& f=*static_cast<File*>(lua_touserdata(L,lua_upvalueindex(1)));
    auto path=pathInMod(f.relative);
    const std::string method=lua_tostring(L,lua_upvalueindex(2));
    if(method=="Copy" || method=="Move") {
        auto dest=fs::u8path(arg(L,1));
        auto absolute=pathInMod(dest);
        if(method=="Copy") fs::copy_file(path,absolute,lua_toboolean(L,2)?fs::copy_options::overwrite_existing:fs::copy_options::none);
        else {
            if(fs::exists(absolute)) throw std::runtime_error("destination exists");
            fs::rename(path,absolute);
            f.relative=dest;
        }
        return 0;
    }
    bool reading=method.compare(0,4,"Read")==0;
    if(f.mode.find(reading?'r':'w')==std::string::npos) throw std::runtime_error("file mode does not permit "+method);
    if(method=="Delete") { if(fs::is_regular_file(path)) fs::remove(path); return 0; }
    if(method=="Write") {
        write(path,arg(L,1),lua_isnoneornil(L,2)||lua_toboolean(L,2));
        return 0;
    }
    if(method=="WriteBytes") {
        if(!lua_istable(L,1)) throw std::runtime_error("expected array of bytes");
        std::string data(lua_rawlen(L,1),'\0');
        for(size_t i=0;i<data.size();++i) {
            lua_geti(L,1,i+1);
            int ok; auto byte=lua_tointegerx(L,-1,&ok); lua_pop(L,1);
            if(!ok || byte<0 || byte>255) throw std::runtime_error("invalid byte");
            data[i]=static_cast<char>(byte);
        }
        write(path,data);
        return 0;
    }
    auto data=contents(path);
    if(method=="ReadBytes") {
        lua_newtable(L);
        for(size_t i=0;i<data.size();++i) { lua_pushinteger(L,static_cast<unsigned char>(data[i])); lua_seti(L,-2,i+1); }
        return 1;
    }
    auto list=lines(data);
    if(method=="ReadLines") {
        lua_newtable(L);
        for(size_t i=0;i<list.size();++i) { push(L,list[i]); lua_seti(L,-2,i+1); }
        return 1;
    }
    int ok; auto index=lua_tointegerx(L,1,&ok);
    if(!ok || index<1 || static_cast<size_t>(index)>list.size()) throw std::runtime_error("invalid line number");
    if(method=="ReadLine") { push(L,list[index-1]); return 1; }
    if(method=="ReplaceLine") list[index-1]=arg(L,2);
    else list.erase(list.begin()+index-1);
    data.clear();
    for(size_t i=0;i<list.size();++i) { if(i) data+='\n'; data+=list[i]; }
    write(path,data);
    return 0;
}
template<int (*fn)(lua_State*)>
int checked(lua_State* L) {
    try { return fn(L); }
    catch(const std::exception& e) { lua_pushstring(L,e.what()); }
    return lua_error(L);
}
int fileIndex(lua_State* L) {
    auto& f=*static_cast<File*>(lua_touserdata(L,1));
    auto key=arg(L,2);
    auto path=pathInMod(f.relative);
    if(key=="openMode") push(L,f.mode);
    else if(key=="filePath") push(L,path.u8string());
    else if(key=="lineCount") lua_pushinteger(L,fs::is_regular_file(path)?lines(contents(path)).size():0);
    else {
        for(auto name:{"Copy","Move","Delete","ReadLine","ReadLines","ReadBytes","Write","ReplaceLine","DeleteLine","WriteBytes"}) {
            if(key!=name) continue;
            lua_pushvalue(L,1); lua_pushstring(L,name); lua_pushcclosure(L,checked<fileMethod>,2);
            return 1;
        }
        lua_pushnil(L);
    }
    return 1;
}
int modMethod(lua_State* L) {
    std::string key=lua_tostring(L,lua_upvalueindex(1));
    auto relative=fs::u8path(arg(L,1));
    auto path=pathInMod(relative,key=="ListDir" || key=="DirExists");
    if(key=="OpenFile") {
        auto mode=lua_isnoneornil(L,2)?"rw":arg(L,2);
        if(mode!="r" && mode!="w" && mode!="rw" && mode!="wr") throw std::runtime_error("invalid open mode");
        if(!fs::is_directory(path.parent_path()) || fs::is_directory(path) || (mode=="r" && !fs::is_regular_file(path)))
            throw std::runtime_error("cannot open "+path.u8string());
        new(lua_newuserdata(L,sizeof(File))) File{relative,mode};
        luaL_setmetatable(L,fileType);
        return 1;
    }
    if(key=="ListDir") {
        bool folders=lua_toboolean(L,2);
        std::vector<std::string> names;
        for(auto& entry:fs::directory_iterator(path))
            if(folders?entry.is_directory():entry.is_regular_file()) names.push_back(entry.path().filename().u8string());
        std::sort(names.begin(),names.end());
        lua_newtable(L);
        for(size_t i=0;i<names.size();i++) { push(L,names[i]); lua_seti(L,-2,i+1); }
        return 1;
    }
    bool result=false;
    std::error_code error;
    if(key=="FileExists") result=fs::is_regular_file(path);
    else if(key=="DirExists") result=fs::is_directory(path);
    else if(key=="CreateDir") result=fs::create_directories(path,error);
    else if(key=="MoveDir" && fs::is_directory(path)) {
        auto dest=pathInMod(fs::u8path(arg(L,2)));
        if(!fs::exists(dest)) { fs::rename(path,dest,error); result=!error; }
    } else if(key=="RemoveDir" && fs::is_directory(path)) {
        result=lua_toboolean(L,2)?fs::remove_all(path,error)>0:fs::remove(path,error);
    }
    lua_pushboolean(L,result && !error);
    return 1;
}
}
void registerFiles(lua_State* L,const fs::path& mod) {
    root=fs::weakly_canonical(mod);
    luaL_newmetatable(L,fileType);
    lua_pushcfunction(L,checked<fileIndex>); lua_setfield(L,-2,"__index");
    lua_pushcfunction(L,[](lua_State* s){ static_cast<File*>(lua_touserdata(s,1))->~File(); return 0; });
    lua_setfield(L,-2,"__gc");
    lua_pop(L,1);
    lua_getglobal(L,"Misc");
    for(const char* name:{"FileExists","DirExists","CreateDir","MoveDir","RemoveDir","ListDir","OpenFile"}) {
        lua_pushstring(L,name); lua_pushstring(L,name); lua_pushcclosure(L,checked<modMethod>,1); lua_rawset(L,-3);
    }
    lua_pop(L,1);
}
