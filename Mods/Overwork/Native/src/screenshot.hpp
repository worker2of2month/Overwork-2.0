#pragma once
#include <filesystem>
#include <string>

struct lua_State;

// F12 and Print Screen save the game picture (without the black bars of fullscreen)
// to the Screenshots folder next to the game and copy it to the clipboard. The game
// takes the picture itself, so it works even when Windows tools can't capture the window.
// Call once after the window is created: it hides F12 from raylib's own silent capture.
void installScreenshotKeys();
// Call once per frame inside BeginDrawing/EndDrawing, after the scene and before any
// overlay that should stay out of the picture. Draws a short notice after a capture.
// L supplies the game font; without it the notice uses raylib's built-in font.
void screenshotOverlay(lua_State* L);

// Where screenshots go: Screenshots beside the game, or in the profile if that can't be written.
std::filesystem::path screenshotFolder();
// A file name in the folder that doesn't exist yet, e.g. "Overwork 2026-12-08 14-03-22.png".
std::filesystem::path freeScreenshotPath(const std::filesystem::path& folder, const std::string& stamp);
