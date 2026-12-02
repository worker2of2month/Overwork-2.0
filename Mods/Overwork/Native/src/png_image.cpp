#include "png_image.hpp"
#include <png.h>
#include <zlib.h>
#include <cstdint>
#include <fstream>
#include <limits>
#include <vector>

namespace {
void readBytes(png_structp png,png_bytep bytes,png_size_t size) {
    auto& input=*static_cast<std::ifstream*>(png_get_io_ptr(png));
    if(!input.read(reinterpret_cast<char*>(bytes),size)) png_error(png,"truncated PNG");
}

bool standardRgbProfile(png_structp png,png_infop info) {
    png_charp name;
    png_bytep profile;
    png_uint_32 size;
    int compression;
    if(!png_get_iCCP(png,info,&name,&compression,&profile,&size)) return false;
    // The original decoder recognizes these standard sRGB profiles, including
    // the 1998 HP/Microsoft profile embedded in the default button artwork.
    static constexpr struct {unsigned size,crc;} profiles[]={
        {3048,0x3b8772b9},{3052,0x427ebb21},{60988,0x306fd8ae},{60960,0xbbef7812},
        {3024,0x5d5129ce},{3144,0x182ea552},{3144,0xf29e526d}
    };
    for(auto known:profiles)
        if(size==known.size && crc32(0,profile,size)==known.crc) return true;
    return false;
}

bool readPixels(png_structp png,png_infop info,std::ifstream& input,Image& image) {
    if(setjmp(png_jmpbuf(png))) return false;
    png_set_read_fn(png,&input,readBytes);
    png_set_sig_bytes(png,8);
    png_read_info(png,info);
    const auto width=png_get_image_width(png,info),height=png_get_image_height(png,info);
    const auto bytes=std::uint64_t(width)*height*4;
    if(!bytes || bytes>std::numeric_limits<unsigned>::max()) return false;
    int intent;
    png_fixed_point gamma=50000;
    if(png_get_sRGB(png,info,&intent) || standardRgbProfile(png,info)) gamma=45455;
    else png_get_gAMA_fixed(png,info,&gamma);
    png_set_gamma_fixed(png,200000,gamma);
    png_set_expand(png);
    png_set_gray_to_rgb(png);
    const int depth=png_get_bit_depth(png,info);
    if(depth==16) png_set_strip_16(png);
    if(!(png_get_color_type(png,info)&PNG_COLOR_MASK_ALPHA) && !png_get_valid(png,info,PNG_INFO_tRNS))
        png_set_add_alpha(png,depth==16?65535:255,PNG_FILLER_AFTER);
    const int passes=png_set_interlace_handling(png);
    png_read_update_info(png,info);
    const size_t stride=png_get_rowbytes(png,info);
    if(stride!=size_t(width)*4) return false;
    image={MemAlloc(static_cast<unsigned>(bytes)),static_cast<int>(width),static_cast<int>(height),1,
           PIXELFORMAT_UNCOMPRESSED_R8G8B8A8};
    if(!image.data) return false;
    for(int pass=0;pass<passes;++pass)
        for(unsigned y=0;y<height;++y)
            png_read_row(png,static_cast<png_bytep>(image.data)+stride*y,nullptr);
    png_read_end(png,nullptr);
    return true;
}
}

Image loadSpriteImage(const std::filesystem::path& path) {
    std::ifstream input(path,std::ios::binary);
    if(!input) return {};
    png_byte signature[8];
    if(!input.read(reinterpret_cast<char*>(signature),sizeof(signature))) return {};
    if(png_sig_cmp(signature,0,sizeof(signature))) {
        input.seekg(0,std::ios::end);
        const auto size=input.tellg();
        if(size<=0 || size>std::numeric_limits<int>::max()) return {};
        std::vector<unsigned char> encoded(static_cast<size_t>(size));
        input.seekg(0);
        if(!input.read(reinterpret_cast<char*>(encoded.data()),size)) return {};
        return LoadImageFromMemory(path.extension().u8string().c_str(),encoded.data(),static_cast<int>(size));
    }
    auto png=png_create_read_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
    if(!png) return {};
    auto info=png_create_info_struct(png);
    Image image{};
    const bool ok=info && readPixels(png,info,input,image);
    png_destroy_read_struct(&png,&info,nullptr);
    if(ok) return image;
    UnloadImage(image);
    return {};
}

Texture2D loadSpriteTexture(const std::filesystem::path& path) {
    Image image=loadSpriteImage(path);
    if(!image.data) return {};
    Texture2D texture=LoadTextureFromImage(image);
    UnloadImage(image);
    if(texture.id) SetTextureWrap(texture,TEXTURE_WRAP_CLAMP);
    return texture;
}
