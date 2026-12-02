#pragma once
#include "launcher.hpp"
#include <raylib.h>

LaunchChoice showNewGame(const std::filesystem::path& titleMod,const std::filesystem::path& defaults,
                         Music menuMusic,bool alternate);
