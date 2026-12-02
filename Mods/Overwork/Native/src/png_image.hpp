#pragma once
#include <filesystem>
#include <raylib.h>

Image loadSpriteImage(const std::filesystem::path& path);
Texture2D loadSpriteTexture(const std::filesystem::path& path);
