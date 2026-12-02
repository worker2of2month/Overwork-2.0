#pragma once
#include <raylib.h>
#include <filesystem>
#include <optional>
#include <string>
#include <vector>
struct lua_State;
void loadFontTexture(Texture2D&,const std::filesystem::path&);

// (x, y) is the top-left of the first line. A zero size uses native atlas pixels.
void drawCaptionFont(lua_State*, const char* utf8, int x, int y, int size, const char* fontName, Color tint,float spacing=-1);
int measureCaptionFont(lua_State*, const char* utf8, int size, const char* fontName,float spacing=-1);
float captionGlyphAdvance(lua_State*,const std::string& glyph,const char* fontName,float spacing);
float fontLineSpacing(lua_State*, const char* fontName);
float battleFontTopInset(lua_State*, const char* fontName);
int overworldSelectionY(lua_State*,int textRef,int row);
void markEncounterCaption(lua_State*,int textIndex);
void useCaptionOrigin(lua_State*,int textIndex);
int alignHudText(lua_State*);
void freezeEncounterText(lua_State*,bool frozen);
void drawCaption(lua_State*, const char* utf8, int x, int y, int size);
void drawOnlyText(lua_State*,int registryRef);
void clearSceneText(lua_State*);
void pushShopTextConstructor(lua_State*,bool decorated);
void pushGameOverTextConstructor(lua_State*);
std::vector<std::string> itemDescriptionPages(lua_State*,const std::string& title,const char* description);
std::optional<Vector2> textChoiceCursor(lua_State*,int registryRef,int segment);
