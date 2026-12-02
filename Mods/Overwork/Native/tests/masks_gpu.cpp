#include "../src/masks.hpp"
#include <raylib.h>
#include <rlgl.h>
#include <cstdio>

namespace {
Texture2D trident{};
void shape(const BattleSpriteView& sprite) {
    Rectangle dest{float(sprite.x),float(sprite.y),float(sprite.width),float(sprite.height)};
    DrawTexturePro(trident,{0,0,float(trident.width),float(trident.height)},dest,{0,0},0,WHITE);
}
bool verify(Image source,bool offscreen,SpriteMask mode) {
    int w=source.width,h=source.height;
    BattleSpriteView outer{},inner{};
    inner.image=outer.image="asgore_phase1/attack/tridentswing";
    inner.width=w; inner.height=h; inner.alpha=outer.alpha=1;
    outer.width=w/2; outer.height=h;
    RenderTexture2D target{};
    if(offscreen) { target=LoadRenderTexture(w,h); BeginTextureMode(target); }
    else BeginDrawing();
    ClearBackground(BLACK);
    updateSpriteMask(outer,SpriteMask::Box,true,shape);
    updateSpriteMask(inner,mode,true,shape);
    DrawRectangle(0,0,w,h,GREEN);
    updateSpriteMask(inner,mode,false,shape);
    DrawRectangle(0,0,4,4,BLUE);
    updateSpriteMask(outer,SpriteMask::Box,false,shape);
    DrawRectangle(w-4,h-4,4,4,RED);
    rlDrawRenderBatchActive();
    Image output{};
    if(offscreen) {
        EndTextureMode(); output=LoadImageFromTexture(target.texture); ImageFlipVertical(&output);
    } else { output=LoadImageFromScreen(); EndDrawing(); }
    bool ok=true;
    for(int y=0;y<h && ok;++y) for(int x=0;x<w;++x) {
        bool mask=GetImageColor(source,x,y).a!=0;
        if(mode==SpriteMask::InvertedStencil) mask=!mask;
        Color expected=x<w/2 && mask?GREEN:BLACK;
        if(x<4 && y<4) expected=BLUE;
        if(x>=w-4 && y>=h-4) expected=RED;
        auto actual=GetImageColor(output,x,y);
        if(ColorToInt(actual)!=ColorToInt(expected)) {
            std::fprintf(stderr,"mask mismatch at %d,%d expected %x got %x\n",x,y,ColorToInt(expected),ColorToInt(actual));
            ok=false; break;
        }
    }
    UnloadImage(output);
    if(offscreen) UnloadRenderTexture(target);
    return ok;
}
}
int main(int argc,char** argv) {
    if(argc!=2) return 2;
    Image image=LoadImage(argv[1]);
    if(!IsImageValid(image)) return 2;
    SetConfigFlags(FLAG_WINDOW_HIDDEN);
    InitWindow(image.width,image.height,"UTPRmaster");
    if(!IsWindowReady()) return 2;
    trident=LoadTextureFromImage(image);
    bool ok=true;
    for(bool offscreen:{false,true}) for(auto mode:{SpriteMask::Stencil,SpriteMask::InvertedStencil})
        ok=verify(image,offscreen,mode) && ok;
    releaseSpriteMasks(); UnloadTexture(trident); UnloadImage(image); CloseWindow();
    return ok?0:1;
}
