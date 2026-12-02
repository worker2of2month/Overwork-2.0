#pragma once
#include <raylib.h>
#include <filesystem>
struct lua_State;
struct ShaderHandle;
void registerShaders(lua_State*);
void changeShaderMod(lua_State*,const std::filesystem::path&);
ShaderHandle* pushNewShader(lua_State*);
void pushScreenShader(lua_State*);
bool beginObjectShader(ShaderHandle*,Texture2D);
void endObjectShader();
bool beginScreenShader(lua_State*);
void endScreenShader(lua_State*);
