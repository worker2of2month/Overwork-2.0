#pragma once
#include <string>
#include <string_view>
void normalizeNotEqual(std::string& source);
std::string uppercase(const std::string& value);
struct lua_State;
void bindScriptFileLoaders(lua_State*,int environment);

// Script bindings also accept lower-initial and underscore spellings of a method.
template<class Lookup>
std::string_view resolveLuaMethod(std::string_view key,char (&spelling)[64],Lookup exists) {
    if(exists(key)) return key;
    if(key.empty() || key.size()>=sizeof(spelling)) return {};
    size_t n=0;
    bool capitalize=false;
    for(char c:key) {
        if(c=='_') {capitalize=true;continue;}
        spelling[n++]=capitalize && c>='a' && c<='z'?char(c-'a'+'A'):c;
        capitalize=false;
    }
    std::string_view candidate(spelling,n);
    if(n!=key.size() && exists(candidate)) return candidate;
    if(n && spelling[0]>='a' && spelling[0]<='z') {
        spelling[0]=char(spelling[0]-'a'+'A');
        if(exists(candidate)) return candidate;
    }
    return {};
}
