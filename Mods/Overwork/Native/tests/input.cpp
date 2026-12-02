#include "../src/input.hpp"
#include <array>
#include <iostream>
#include <stdexcept>

using namespace utpr::input;
namespace {
void check(bool result,const char* message) {
    if(!result) throw std::runtime_error(message);
}
}
int main() {
    try {
        Frame frame;
        Buttons down;
        down.set(*keyCode("Return"));
        frame.sample(down);
        check(frame.action("Confirm",true)==1,"return pressed");
        down.set(*keyCode("Z"));
        frame.sample(down);
        check(frame.action("Confirm",true)==1,"Z pressed over held Return");
        frame.sample(down);
        check(frame.action("Confirm",true)==2,"confirm held");
        down.reset(*keyCode("Z"));
        frame.sample(down);
        check(frame.action("Confirm",true)==-1,"release of primary takes priority");
        frame.sample(down);
        check(frame.action("Confirm",true)==2,"secondary still held");
        down.set(*keyCode("RightShift"));
        down.set(*keyCode("W"));
        frame.sample(down);
        check(frame.action("Cancel",true)==1 && frame.action("Up",false)==0,"shift and WASD setting");
        down.set(*keyCode("UpArrow"));
        frame.sample(down);
        check(frame.action("Up",true)==2 && frame.action("Up",false)==1,"direction priority");
        frame.sample(down,true);
        check(frame.action("Confirm",true)==2 && frame.action("Up",false)==2,"scene handoff");
        std::array<unsigned char,22> raw{};
        raw[0]=raw[19]=raw[21]=1;
        down.reset();
        setJoystickButtons(down,0,raw.data(),int(raw.size()));
        setJoystickButtons(down,7,raw.data(),20);
        frame.sample(down);
        check(frame.key(*keyCode("JoystickButton19"))==1 && frame.key(*keyCode("Joystick8Button19"))==1,
              "first and eighth devices");
        check(frame.key(*keyCode("Joystick2Button1"))==0 && frame.key(*keyCode("509"))==1,"raw button bounds");
        down.reset();setJoystickButtons(down,7,raw.data(),20);frame.sample(down);
        check(frame.key(*keyCode("Joystick1Button0"))==-1 && frame.key(*keyCode("JoystickButton0"))==2,
              "one pad disconnected while the other holds");
        frame.sample({});
        check(frame.key(*keyCode("JoystickButton0"))==-1,"last device released");
        frame.sample({});
        check(frame.key(*keyCode("Joystick8Button0"))==0 && !keyCode("Joystick9Button0"),"neutral");
    } catch(const std::exception& error) {
        std::cerr<<error.what()<<'\n';
        return 1;
    }
}
