#pragma once
#include <string>
#include <string_view>

namespace utpr {
inline std::string unescapeMessage(std::string_view raw) {
    std::string input;
    for(size_t i=0;i<raw.size();++i) {
        if(raw[i]=='\\' && i+1<raw.size()) {
            char next=raw[i+1];
            if(next=='n' || next=='r' || next=='t') {
                input+=next=='n'?'\n':next=='r'?'\r':'\t';++i;continue;
            }
        }
        input+=raw[i];
    }
    return input;
}
inline std::string regularMessage(std::string_view raw) {
    auto input=unescapeMessage(raw);
    std::string result;
    size_t i=0;
    for(;;) {
        while(i<input.size() && input[i]=='[') {
            size_t end=input.find(']',i+1),nl=input.find_first_of("\n\r",i+1);
            if(end==std::string::npos || end>nl) break;
            result.append(input,i,end+1-i);i=end+1;
        }
        if(i<input.size() && input[i]==' ') ++i;
        result+="* ";
        while(i<input.size() && input[i]!='\n') {
            if(input[i]=='\r') result+="\n  ";
            else result+=input[i];
            ++i;
        }
        if(i==input.size()) return result;
        result+='\n';++i;
    }
}
}
