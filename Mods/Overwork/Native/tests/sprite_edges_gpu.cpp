#include "../src/png_image.hpp"
#include <cstdio>

int main(int argc,char** argv) {
    if(argc!=2) return 2;
    SetConfigFlags(FLAG_WINDOW_HIDDEN);
    InitWindow(48,48,"sprite edge test");
    if(!IsWindowReady()) return 2;
    auto heart=loadSpriteTexture(std::filesystem::u8path(argv[1]));
    if(heart.width!=16 || heart.height!=16) return 2;
    auto target=LoadRenderTexture(48,48);
    bool ok=true;
    for(auto filter:{TEXTURE_FILTER_POINT,TEXTURE_FILTER_BILINEAR}) {
        SetTextureFilter(heart,filter);
        BeginTextureMode(target);
        ClearBackground(BLACK);
        // A 16px cursor at 2.25x scale, with its bottom edge on a pixel center.
        DrawTexturePro(heart,{0,0,16,16},{4,4.5f,36,36},{},0,WHITE);
        EndTextureMode();
        auto frame=LoadImageFromTexture(target.texture);
        ImageFlipVertical(&frame);
        if(GetImageColor(frame,22,39).r!=255) {
            std::fprintf(stderr,"missing heart tip (filter %d)\n",int(filter));
            ok=false;
        }
        for(int y:{39,40}) {
            if(GetImageColor(frame,9,y).r || GetImageColor(frame,32,y).r) {
                std::fprintf(stderr,"stray pixels below the heart at y=%d (filter %d)\n",y,int(filter));
                ok=false;
            }
        }
        UnloadImage(frame);
    }
    UnloadRenderTexture(target);
    UnloadTexture(heart);
    CloseWindow();
    return ok?0:1;
}
