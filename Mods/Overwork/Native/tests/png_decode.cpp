#include "../src/png_image.hpp"
#include <cmath>
#include <iostream>

int main(int argc,char** argv) {
    if(argc!=2) return 2;
    const auto dir=std::filesystem::u8path(argv[1]);
    // All five images encode the same horizontal grayscale ramp.
    for(const auto& sample:{"alpha","alphagamma","indexedg","icc","gray16g"}) {
        const std::string name=sample;
        Image image=loadSpriteImage(dir/(name+".png"));
        if(image.width!=256 || image.height!=8 || !image.data) return 1;
        const auto* pixels=static_cast<const Color*>(image.data);
        const unsigned alpha=name=="alpha" || name=="alphagamma"?128:255;
        for(int x=0;x<256;++x) {
            int expected=name=="alpha"?x:int(std::lround(255*std::pow(x/255.,1.1)));
            if(name=="gray16g") {
                // The reference uses a 16-bit gamma table before reducing to RGBA8.
                switch(x) {
                case 39: expected=33; break;
                case 96: expected=87; break;
                case 192: expected=186; break;
                case 254: expected=253; break;
                default: continue;
                }
            }
            const auto c=pixels[x];
            if(c.r!=expected || c.g!=expected || c.b!=expected || c.a!=alpha) {
                std::cerr<<name<<" at "<<x<<": expected "<<expected<<", got "<<int(c.r)<<" (alpha "<<int(c.a)<<")\n";
                UnloadImage(image);
                return 1;
            }
        }
        UnloadImage(image);
    }
}
