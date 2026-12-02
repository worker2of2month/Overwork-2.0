#pragma once
#include <bitset>
#include <optional>
#include <string_view>

namespace utpr::input {
constexpr int firstMouse=323,firstJoystick=330,buttonsPerJoystick=20,joystickCount=8;
using Buttons=std::bitset<firstJoystick+(joystickCount+1)*buttonsPerJoystick>;
std::optional<int> keyCode(std::string_view name);
void configureJoysticks();
Buttons pollButtons(bool window);
void setJoystickButtons(Buttons&,int device,const unsigned char* down,int count);

struct Frame {
    Buttons previous,current;
    void sample(Buttons down,bool entering=false);
    int key(int code) const;
    std::optional<int> action(std::string_view name,bool wasd) const;
};
}
