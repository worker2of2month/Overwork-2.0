#include "profile.hpp"
#include "asgore_checkpoint.hpp"
#include "settings.hpp"
#include <lua.hpp>
#include <atomic>
#include <chrono>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <map>
#include <variant>
#include <stdexcept>
#include <string>
#include "travel.hpp"
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>
#endif

namespace fs=std::filesystem;
namespace {
using Scalar=std::variant<bool,double,std::string>;
std::map<std::string,Scalar> sharedGlobals;
constexpr char difficultyKey[]="Overwork.Asgore.Difficulty";
int sharedSet(lua_State* L) {
    const char* key=luaL_checkstring(L,1);
    switch(lua_type(L,2)) {
    case LUA_TNUMBER: sharedGlobals[key]=lua_tonumber(L,2); break;
    case LUA_TBOOLEAN: sharedGlobals[key]=bool(lua_toboolean(L,2)); break;
    case LUA_TSTRING: {
        size_t len; const char* value=lua_tolstring(L,2,&len);
        sharedGlobals[key]=std::string(value,len); break;
    }
    case LUA_TNIL: case LUA_TNONE: sharedGlobals.erase(key); break;
    default: return luaL_error(L,"expected a scalar value");
    }
    return 0;
}
int sharedGet(lua_State* L) {
    auto entry=sharedGlobals.find(luaL_checkstring(L,1));
    if(entry==sharedGlobals.end()) lua_pushnil(L);
    else if(auto flag=std::get_if<bool>(&entry->second)) lua_pushboolean(L,*flag);
    else if(auto num=std::get_if<double>(&entry->second)) lua_pushnumber(L,*num);
    else { auto& s=std::get<std::string>(entry->second); lua_pushlstring(L,s.data(),s.size()); }
    return 1;
}
}
fs::path profileDirectory() {
#ifdef _WIN32
    const wchar_t* base = _wgetenv(L"UTPR_SAVE_DIR");
    if (base && *base) return fs::path(base);
    const wchar_t* local = _wgetenv(L"LOCALAPPDATA");
    if (!local || !*local) throw std::runtime_error("missing LOCALAPPDATA");
    return fs::path(local)/"UTPRmaster";
#else
    const char* base = std::getenv("UTPR_SAVE_DIR");
    if (base && *base) return fs::u8path(base);
    const char* state = std::getenv("XDG_STATE_HOME");
    if (state && *state) return fs::u8path(state)/"UTPRmaster";
    const char* home = std::getenv("HOME");
    if (!home || !*home) throw std::runtime_error("missing HOME");
    return fs::u8path(home)/".local/state/UTPRmaster";
#endif
}

void writeProfileFile(const fs::path& path, std::string_view data) {
    fs::create_directories(path.parent_path());
    static std::atomic<unsigned> serial{0};
#ifdef _WIN32
    auto pid=GetCurrentProcessId();
#else
    auto pid=getpid();
#endif
    auto temp=path;
    temp += "."+std::to_string(pid)+"."+std::to_string(++serial)+".tmp";
    try {
        std::ofstream file(temp,std::ios::binary);
        file.exceptions(std::ios::badbit|std::ios::failbit);
        file.write(data.data(),static_cast<std::streamsize>(data.size()));
        file.close();
#ifdef _WIN32
        if(!MoveFileExW(temp.c_str(),path.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH))
            throw std::system_error(GetLastError(),std::system_category(),"writing "+path.u8string());
#else
        fs::rename(temp,path);
#endif
    } catch(...) {
        std::error_code ignored; fs::remove(temp,ignored); throw;
    }
}
namespace {
constexpr char spellingKey[]="CrateYourFrisk";
char sceneSpellingKey;
fs::path globalsDirectory() {
    auto root=profileDirectory()/"globals";
#ifdef _WIN32
    // A Lua key can span several directories and exceed the Win32 MAX_PATH limit.
    auto path=fs::absolute(root).lexically_normal().make_preferred().native();
    if(path.rfind(LR"(\\?\)",0)==0) return path;
    if(path.rfind(LR"(\\)",0)==0) return LR"(\\?\UNC\)"+path.substr(2);
    return LR"(\\?\)"+path;
#else
    return root;
#endif
}
fs::path globalPath(std::string_view key) {
    constexpr char digits[]="0123456789abcdef";
    fs::path dir=globalsDirectory();
    std::string part="k";
    for(unsigned char b:key) {
        part+=digits[b>>4]; part+=digits[b&15];
        if(part.size()>80) { dir/=part; part="k"; }
    }
    return dir/(part+".value");
}
fs::path location(lua_State* L) {
    size_t length=0;
    if(lua_type(L,1)!=LUA_TSTRING) throw std::runtime_error("global name must be a string");
    const char* bytes=lua_tolstring(L,1,&length);
    return globalPath(std::string_view(bytes,length));
}
// Serialize resets with Lua writes and checkpoint edits across game instances.
class GlobalsLock {
#ifdef _WIN32
    HANDLE file=INVALID_HANDLE_VALUE;
#else
    int file=-1;
#endif
public:
    GlobalsLock() {
        auto path=globalPath(overworldSaveKey);
        fs::create_directories(path.parent_path());
        path+=".lock";
#ifdef _WIN32
        file=CreateFileW(path.c_str(),GENERIC_READ|GENERIC_WRITE,FILE_SHARE_READ|FILE_SHARE_WRITE,
                         nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
        OVERLAPPED offset{};
        if(file!=INVALID_HANDLE_VALUE && LockFileEx(file,LOCKFILE_EXCLUSIVE_LOCK,0,1,0,&offset)) return;
        auto error=GetLastError();
        if(file!=INVALID_HANDLE_VALUE) CloseHandle(file);
        throw std::system_error(error,std::system_category(),"locking checkpoint");
#else
        file=open(path.c_str(),O_CREAT|O_RDWR,0600);
        if(file>=0 && flock(file,LOCK_EX)==0) return;
        int error=errno;
        if(file>=0) close(file);
        throw std::system_error(error,std::generic_category(),"locking checkpoint");
#endif
    }
    ~GlobalsLock() {
#ifdef _WIN32
        if(file!=INVALID_HANDLE_VALUE) CloseHandle(file);
#else
        if(file>=0) close(file);
#endif
    }
    GlobalsLock(const GlobalsLock&)=delete;
    GlobalsLock& operator=(const GlobalsLock&)=delete;
};
std::string storedNumber(double number) {
    std::string data="N";
    data.append(reinterpret_cast<const char*>(&number),sizeof(number));
    return data;
}
int store(lua_State* L) {
    auto path=location(L);
    GlobalsLock lock;
    int type=lua_type(L,2);
    if(type==LUA_TNIL || type==LUA_TNONE) { fs::remove(path); return 0; }
    std::string data;
    if(type==LUA_TBOOLEAN) data=lua_toboolean(L,2)?"T":"F";
    else if(type==LUA_TNUMBER) data=storedNumber(lua_tonumber(L,2));
    else if(type==LUA_TSTRING) {
        size_t size; const char* value=lua_tolstring(L,2,&size);
        data="S"; data.append(value,size);
    } else throw std::runtime_error("persistent global must be a string, number, boolean or nil");
    writeProfileFile(path,data);
    return 0;
}
int get(lua_State* L) {
    auto path=location(L);
    std::ifstream file(path,std::ios::binary);
    if(!file) {
        if(!fs::exists(path)) { lua_pushnil(L); return 1; }
        throw std::runtime_error("cannot read persistent global at "+path.u8string());
    }
    std::string bytes{std::istreambuf_iterator<char>(file),{}};
    if(bytes=="T" || bytes=="F") lua_pushboolean(L,bytes=="T");
    else if(!bytes.empty() && bytes[0]=='S') lua_pushlstring(L,bytes.data()+1,bytes.size()-1);
    else if(bytes.size()==1+sizeof(double) && bytes[0]=='N') {
        double value; std::memcpy(&value,bytes.data()+1,sizeof(value)); lua_pushnumber(L,value);
    } else throw std::runtime_error("invalid persistent global at "+path.u8string());
    return 1;
}
template<int (*fn)(lua_State*)>
int safe(lua_State* L) {
    try { return fn(L); }
    catch(const std::exception& ex) { lua_pushstring(L,ex.what()); }
    return lua_error(L);
}
}
std::string readOverworldPayload() {
    std::ifstream file(globalPath(overworldSaveKey),std::ios::binary);
    if(file.get()!='S') throw std::runtime_error("Cannot read saved game");
    std::string bytes{std::istreambuf_iterator<char>(file),{}};
    if(file.bad()) throw std::runtime_error("Incomplete saved game");
    return bytes;
}
void editOverworldPayload(const std::function<void(std::string&)>& edit) {
    GlobalsLock lock;
    auto payload=readOverworldPayload();
    edit(payload);
    writeProfileFile(globalPath(overworldSaveKey),"S"+payload);
}
std::optional<bool> readSpellingOption() {
    std::ifstream file(globalPath(spellingKey),std::ios::binary);
    if(!file) return std::nullopt;
    // The original option is unlocked by any stored value and enabled only by true.
    return file.get()=='T';
}
std::optional<double> readPersistentNumber(const char* key) {
    std::ifstream file(globalPath(key),std::ios::binary);
    double value;
    if(file.get()=='N' && file.read(reinterpret_cast<char*>(&value),sizeof(value)) && file.peek()==EOF)
        return value;
    return {};
}
void writeSpellingOption(bool enabled) {
    GlobalsLock lock;
    writeProfileFile(globalPath(spellingKey),enabled?"T":"F");
}
void eraseOverworldSave() {
    GlobalsLock lock;
    fs::remove(globalPath(overworldSaveKey));
}
void clearAlMightyGlobals(const Settings& settings) {
    GlobalsLock lock;
    const auto root=globalsDirectory();
    const auto save=globalPath(overworldSaveKey),epilogue=globalPath(asgoreEpilogueSaveKey),spelling=globalPath(spellingKey);
    const auto practice=globalPath(practiceEpilogueSaveKey);
    for(fs::recursive_directory_iterator it(root),end;it!=end;++it) {
        const auto& path=it->path();
        const auto status=it->symlink_status();
        const bool directory=fs::is_directory(status);
        const auto key=(directory?path.filename():path.stem()).u8string();
        const bool encoded=!key.empty() && key[0]=='k' && key.size()%2==1 &&
            key.find_first_not_of("0123456789abcdef",1)==std::string::npos;
        if(directory && (!encoded || key.size()!=81)) it.disable_recursion_pending();
        if(!fs::is_regular_file(status) || !encoded || key.size()>81 || path.extension()!=".value") continue;
        if(path!=save && path!=epilogue && path!=practice && path!=spelling) fs::remove(path);
    }
    writeProfileFile(globalPath("CYFSafeMode"),settings.safeMode?"T":"F");
    writeProfileFile(globalPath("CYFRetroMode"),"F");
    writeProfileFile(globalPath("CYFWindowScale"),storedNumber(settings.scale));
}
bool sceneSpellingMode(lua_State* L) {
    lua_rawgetp(L,LUA_REGISTRYINDEX,&sceneSpellingKey);
    bool enabled=lua_toboolean(L,-1)!=0;
    lua_pop(L,1);return enabled;
}
bool refreshSpellingMode(lua_State* L) {
    bool enabled=readSpellingOption().value_or(false);
    bool changed=enabled!=sceneSpellingMode(L);
    lua_pushboolean(L,enabled);lua_rawsetp(L,LUA_REGISTRYINDEX,&sceneSpellingKey);
    return changed;
}
std::optional<fs::file_time_type> savedWorldTime(const char* key) {
    // Persistent string values have a one-byte type tag. Check the envelope
    // before enabling Continue; the loader validates map, items and all records.
    const auto path=globalPath(key);
    std::ifstream file(path, std::ios::binary);
    constexpr std::string_view header = "SUTPR1\n", ending = "\nend\n";
    char first[header.size()] = {}, last[ending.size()] = {};
    if (!file.read(first, sizeof(first)) || std::string_view(first, sizeof(first)) != header) return {};
    file.seekg(-static_cast<std::streamoff>(sizeof(last)), std::ios::end);
    if (!file.read(last, sizeof(last)) || std::string_view(last, sizeof(last)) != ending) return {};
    std::error_code ec;
    auto modified=fs::last_write_time(path,ec);
    if(ec) return {};
    return modified;
}
bool hasOverworldSave() { return savedWorldTime(overworldSaveKey).has_value(); }

void registerPersistentGlobals(lua_State* L) {
    refreshSpellingMode(L);
    lua_register(L,"GetRealGlobal",safe<sharedGet>);
    lua_register(L,"SetRealGlobal",safe<sharedSet>);
    lua_register(L,"GetAlMightyGlobal",safe<get>);
    lua_register(L,"SetAlMightyGlobal",safe<store>);
}
void clearRealGlobals() { sharedGlobals.clear(); }
CampaignDifficulty currentCampaignDifficulty() {
    const auto it=sharedGlobals.find(difficultyKey);
    if(it!=sharedGlobals.end()) {
        if(const auto level=std::get_if<double>(&it->second)) {
            if(*level==1) return CampaignDifficulty::easy;
            if(*level==2) return CampaignDifficulty::normal;
            if(*level==4) return CampaignDifficulty::nightmare;
        }
    }
    return CampaignDifficulty::hard;
}
void setCampaignDifficulty(CampaignDifficulty difficulty) {
    setRealGlobal(difficultyKey,static_cast<double>(difficulty));
}
std::function<void()> suspendRealGlobals() {
    decltype(sharedGlobals) previous;
    previous.swap(sharedGlobals);
    return [previous=std::move(previous)]() mutable { previous.swap(sharedGlobals); };
}
bool consumeRealGlobal(const char* key) { return sharedGlobals.erase(key)!=0; }
void setRealGlobal(const char* key,bool value) { sharedGlobals[key]=value; }
void setRealGlobal(const char* key,double value) { sharedGlobals[key]=value; }
void setRealGlobal(const char* key,const std::string& value) { sharedGlobals[key]=value; }
void pushRealGlobals(lua_State* L) {
    lua_newtable(L);
    for(const auto& [name,value]:sharedGlobals) {
        if(auto b=std::get_if<bool>(&value)) lua_pushboolean(L,*b);
        else if(auto n=std::get_if<double>(&value)) lua_pushnumber(L,*n);
        else { auto& s=std::get<std::string>(value); lua_pushlstring(L,s.data(),s.size()); }
        lua_setfield(L,-2,name.c_str());
    }
}
void restoreRealGlobals(lua_State* L,int index) {
    index=lua_absindex(L,index);
    if(!lua_istable(L,index)) throw std::runtime_error("expected saved globals table");
    std::map<std::string,Scalar> decoded;
    lua_pushnil(L);
    while(lua_next(L,index)) {
        if(lua_type(L,-2)!=LUA_TSTRING) throw std::runtime_error("invalid saved global name");
        std::string name=lua_tostring(L,-2);
        switch(lua_type(L,-1)) {
        case LUA_TBOOLEAN: decoded[name]=bool(lua_toboolean(L,-1)); break;
        case LUA_TNUMBER: decoded[name]=lua_tonumber(L,-1); break;
        case LUA_TSTRING: {
            size_t len; const char* s=lua_tolstring(L,-1,&len); decoded[name]=std::string(s,len); break;
        }
        default: throw std::runtime_error("invalid saved global value");
        }
        lua_pop(L,1);
    }
    sharedGlobals.swap(decoded);
}
