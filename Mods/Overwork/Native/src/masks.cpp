#include "masks.hpp"
#include <raylib.h>
#include <rlgl.h>
#include <external/glad.h>
#include <algorithm>
#include <cstring>

namespace {
Shader cutout{};
int solidLocation=-1;
unsigned depth=0, required=0;

void ensureStencil() {
    // raylib's off-screen targets start with a depth-only renderbuffer. Reuse its
    // owned GL object so resizing and UnloadRenderTexture keep normal ownership.
    if(!rlGetActiveFramebuffer()) return;
    int stencil=0,buffer=0;
    glGetFramebufferAttachmentParameteriv(GL_FRAMEBUFFER,GL_STENCIL_ATTACHMENT,
                                          GL_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE,&stencil);
    if(stencil!=GL_NONE) return;
    glGetFramebufferAttachmentParameteriv(GL_FRAMEBUFFER,GL_DEPTH_ATTACHMENT,
                                          GL_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME,&buffer);
    if(!buffer) return;
    int previous=0,w=0,h=0;
    glGetIntegerv(GL_RENDERBUFFER_BINDING,&previous);
    glBindRenderbuffer(GL_RENDERBUFFER,buffer);
    glGetRenderbufferParameteriv(GL_RENDERBUFFER,GL_RENDERBUFFER_WIDTH,&w);
    glGetRenderbufferParameteriv(GL_RENDERBUFFER,GL_RENDERBUFFER_HEIGHT,&h);
    glRenderbufferStorage(GL_RENDERBUFFER,GL_DEPTH24_STENCIL8,w,h);
    glFramebufferRenderbuffer(GL_FRAMEBUFFER,GL_DEPTH_STENCIL_ATTACHMENT,GL_RENDERBUFFER,buffer);
    glBindRenderbuffer(GL_RENDERBUFFER,previous);
}
void applyTest() {
    auto bits=(1u<<std::min(depth,8u))-1;
    glStencilMask(0);
    glStencilOp(GL_KEEP,GL_KEEP,GL_KEEP);
    if(depth) glStencilFunc(GL_EQUAL,required,bits);
    else glDisable(GL_STENCIL_TEST);
}
}
void updateSpriteMask(const BattleSpriteView& view,SpriteMask mode,bool entering,
                      void (*drawShape)(const BattleSpriteView&)) {
    rlDrawRenderBatchActive();
    if(!entering) {
        if(!depth) return;
        --depth;
        if(depth<8) required &= (1u<<depth)-1;
        applyTest();
        return;
    }
    if(depth>=8) { ++depth; return; }
    if(depth==0) { ensureStencil(); glEnable(GL_STENCIL_TEST); }
    if(!cutout.id) {
        const char* fragment=R"(#version 330
in vec2 fragTexCoord;
in vec4 fragColor;
uniform sampler2D texture0;
uniform int solidBox;
out vec4 finalColor;
void main() {
    if(solidBox==0 && texture(texture0,fragTexCoord).a*fragColor.a<0.001) discard;
    finalColor=vec4(1.0);
})";
        cutout=LoadShaderFromMemory(nullptr,fragment);
        solidLocation=GetShaderLocation(cutout,"solidBox");
    }
    unsigned bit=1u<<depth, ancestors=bit-1;
    glStencilMask(bit);
    glClearStencil(0);
    glClear(GL_STENCIL_BUFFER_BIT);
    glStencilFunc(GL_EQUAL,required|bit,ancestors);
    glStencilOp(GL_KEEP,GL_KEEP,GL_REPLACE);
    glColorMask(GL_FALSE,GL_FALSE,GL_FALSE,GL_FALSE);
    int solid=mode==SpriteMask::Box;
    BeginShaderMode(cutout);
    SetShaderValue(cutout,solidLocation,&solid,SHADER_UNIFORM_INT);
    auto shape=view;
    shape.shader=nullptr;
    if(!std::strcmp(shape.image,"empty")) shape.alpha=0;
    drawShape(shape);
    rlDrawRenderBatchActive();
    EndShaderMode();
    glColorMask(GL_TRUE,GL_TRUE,GL_TRUE,GL_TRUE);
    if(mode!=SpriteMask::InvertedSprite && mode!=SpriteMask::InvertedStencil) required|=bit;
    ++depth;
    applyTest();
}
void releaseSpriteMasks() {
    if(cutout.id && IsWindowReady()) UnloadShader(cutout);
    cutout={};
    depth=required=0;
}
