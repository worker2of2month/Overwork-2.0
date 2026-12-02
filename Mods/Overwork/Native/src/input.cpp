#include "input.hpp"
#include <raylib.h>
#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>
#include <algorithm>
#include <charconv>
#include <map>
#include <string>

namespace utpr::input {
namespace {
struct Key { const char* name; int code,physical; bool shift=false; };
constexpr Key keyboard[]={
    {"None",0,0},{"Backspace",8,KEY_BACKSPACE},{"Tab",9,KEY_TAB},{"Clear",12,0},{"Return",13,KEY_ENTER},
    {"Pause",19,KEY_PAUSE},{"Escape",27,KEY_ESCAPE},{"Space",32,KEY_SPACE},{"Exclaim",33,KEY_ONE,true},
    {"DoubleQuote",34,KEY_APOSTROPHE,true},{"Hash",35,KEY_THREE,true},{"Dollar",36,KEY_FOUR,true},
    {"Percent",37,KEY_FIVE,true},{"Ampersand",38,KEY_SEVEN,true},{"Quote",39,KEY_APOSTROPHE},
    {"LeftParen",40,KEY_NINE,true},{"RightParen",41,KEY_ZERO,true},{"Asterisk",42,KEY_EIGHT,true},
    {"Plus",43,KEY_EQUAL,true},{"Comma",44,KEY_COMMA},{"Minus",45,KEY_MINUS},{"Period",46,KEY_PERIOD},
    {"Slash",47,KEY_SLASH},{"Colon",58,KEY_SEMICOLON,true},{"Semicolon",59,KEY_SEMICOLON},
    {"Less",60,KEY_COMMA,true},{"Equals",61,KEY_EQUAL},{"Greater",62,KEY_PERIOD,true},
    {"Question",63,KEY_SLASH,true},{"At",64,KEY_TWO,true},{"LeftBracket",91,KEY_LEFT_BRACKET},
    {"Backslash",92,KEY_BACKSLASH},{"RightBracket",93,KEY_RIGHT_BRACKET},{"Caret",94,KEY_SIX,true},
    {"Underscore",95,KEY_MINUS,true},{"BackQuote",96,KEY_GRAVE},{"LeftCurlyBracket",123,KEY_LEFT_BRACKET,true},
    {"Pipe",124,KEY_BACKSLASH,true},{"RightCurlyBracket",125,KEY_RIGHT_BRACKET,true},{"Tilde",126,KEY_GRAVE,true},
    {"Delete",127,KEY_DELETE},{"KeypadPeriod",266,KEY_KP_DECIMAL},{"KeypadDivide",267,KEY_KP_DIVIDE},
    {"KeypadMultiply",268,KEY_KP_MULTIPLY},{"KeypadMinus",269,KEY_KP_SUBTRACT},{"KeypadPlus",270,KEY_KP_ADD},
    {"KeypadEnter",271,KEY_KP_ENTER},{"KeypadEquals",272,KEY_KP_EQUAL},{"UpArrow",273,KEY_UP},
    {"DownArrow",274,KEY_DOWN},{"RightArrow",275,KEY_RIGHT},{"LeftArrow",276,KEY_LEFT},{"Insert",277,KEY_INSERT},
    {"Home",278,KEY_HOME},{"End",279,KEY_END},{"PageUp",280,KEY_PAGE_UP},{"PageDown",281,KEY_PAGE_DOWN},
    {"Numlock",300,KEY_NUM_LOCK},{"CapsLock",301,KEY_CAPS_LOCK},{"ScrollLock",302,KEY_SCROLL_LOCK},
    {"RightShift",303,KEY_RIGHT_SHIFT},{"LeftShift",304,KEY_LEFT_SHIFT},{"RightControl",305,KEY_RIGHT_CONTROL},
    {"LeftControl",306,KEY_LEFT_CONTROL},{"RightAlt",307,KEY_RIGHT_ALT},{"LeftAlt",308,KEY_LEFT_ALT},
    {"RightCommand",309,KEY_RIGHT_SUPER},{"RightApple",309,KEY_RIGHT_SUPER},{"LeftCommand",310,KEY_LEFT_SUPER},
    {"LeftApple",310,KEY_LEFT_SUPER},{"LeftWindows",311,KEY_LEFT_SUPER},{"RightWindows",312,KEY_RIGHT_SUPER},
    {"AltGr",313,KEY_RIGHT_ALT},{"Help",315,0},{"Print",316,KEY_PRINT_SCREEN},{"SysReq",317,KEY_PRINT_SCREEN},
    {"Break",318,KEY_PAUSE},{"Menu",319,KEY_KB_MENU}
};
const auto& namedKeys() {
    static const auto names=[] {
        std::map<std::string,int,std::less<>> result;
        for(const auto& entry:keyboard) result.emplace(entry.name,entry.code);
        for(int i=0;i<26;++i) result.emplace(std::string(1,char('A'+i)),'a'+i);
        for(int i=0;i<10;++i) {
            result.emplace("Alpha"+std::to_string(i),'0'+i);
            result.emplace("Keypad"+std::to_string(i),256+i);
        }
        for(int i=1;i<=15;++i) result.emplace("F"+std::to_string(i),281+i);
        for(int i=0;i<7;++i) result.emplace("Mouse"+std::to_string(i),firstMouse+i);
        for(int device=0;device<=joystickCount;++device) {
            std::string prefix=device?"Joystick"+std::to_string(device)+"Button":"JoystickButton";
            for(int b=0;b<buttonsPerJoystick;++b)
                result.emplace(prefix+std::to_string(b),firstJoystick+device*buttonsPerJoystick+b);
        }
        return result;
    }();
    return names;
}
}
std::optional<int> keyCode(std::string_view name) {
    const auto start=name.find_first_not_of(" \t\r\n");
    if(start==name.npos) return {};
    name=name.substr(start,name.find_last_not_of(" \t\r\n")-start+1);
    const auto& names=namedKeys();
    if(auto it=names.find(name);it!=names.end()) return it->second;
    if(name.front()=='+') {
        name.remove_prefix(1);
        if(name.empty() || name.front()=='-') return {};
    }
    int numeric;
    const char* end=name.data()+name.size();
    const auto parsed=std::from_chars(name.data(),end,numeric);
    if(parsed.ec==std::errc{} && parsed.ptr==end) return numeric;
    return {};
}
void configureJoysticks() {
    // The direction pad is a hat on these devices, separate from the numbered buttons.
    glfwInitHint(GLFW_JOYSTICK_HAT_BUTTONS,GLFW_FALSE);
}
void setJoystickButtons(Buttons& buttons,int device,const unsigned char* down,int count) {
    if(!down || device<0 || device>=joystickCount) return;
    for(int b=0;b<std::min(count,buttonsPerJoystick);++b) if(down[b]) {
        buttons.set(firstJoystick+(device+1)*buttonsPerJoystick+b);
        buttons.set(firstJoystick+b);
    }
}
#ifdef _WIN32
void pollWindowsKeys(Buttons& buttons);
#endif
Buttons pollButtons(bool window) {
    Buttons down;
    if(!window) return down;
    bool shift=IsKeyDown(KEY_LEFT_SHIFT)||IsKeyDown(KEY_RIGHT_SHIFT);
    for(const auto& entry:keyboard)
        if(entry.physical && (!entry.shift || shift) && IsKeyDown(entry.physical)) down.set(entry.code);
    for(int i=0;i<26;++i) down.set('a'+i,IsKeyDown(KEY_A+i));
    for(int i=0;i<10;++i) {
        down.set('0'+i,IsKeyDown(KEY_ZERO+i));
        down.set(256+i,IsKeyDown(KEY_KP_0+i));
    }
    for(int i=0;i<15;++i) down.set(282+i,IsKeyDown(KEY_F1+i));
    for(int i=0;i<7;++i) down.set(firstMouse+i,IsMouseButtonDown(i));
    for(int device=0;device<joystickCount;++device) {
        int count=0;
        auto* raw=glfwGetJoystickButtons(GLFW_JOYSTICK_1+device,&count);
        setJoystickButtons(down,device,raw,count);
    }
#ifdef _WIN32
    if(IsWindowFocused()) pollWindowsKeys(down);
#endif
    return down;
}
void Frame::sample(Buttons down,bool entering) {
    previous=entering?down:current;
    current=down;
}
int Frame::key(int code) const {
    if(code<0 || static_cast<size_t>(code)>=current.size()) return 0;
    if(current[code]) return previous[code]?2:1;
    return previous[code]?-1:0;
}
std::optional<int> Frame::action(std::string_view name,bool wasd) const {
    struct Action { std::string_view name; int first,second,third; bool movement; };
    static constexpr Action actions[]={
        {"Confirm",'z',13,0,false},{"Cancel",'x',304,303,false},{"Menu",'c',306,0,false},
        {"Up",'w',273,0,true},{"Down",'s',274,0,true},{"Left",'a',276,0,true},{"Right",'d',275,0,true}
    };
    for(const auto& a:actions) if(a.name==name) {
        if(!a.movement || wasd) if(int state=key(a.first)) return state;
        if(int state=key(a.second)) return state;
        return key(a.third);
    }
    return {};
}
}
