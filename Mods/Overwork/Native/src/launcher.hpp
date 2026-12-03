#pragma once
#include <filesystem>
#include <string>

enum class LaunchAction { castle, battle, resumeBattle, debugBattle, world, resume, title, quit };
struct LaunchChoice {
    LaunchAction action=LaunchAction::quit;
    std::filesystem::path encounter;
    std::string wave;
    std::string playerName;
    int practiceTier = 5;
    std::string phase;
    bool invincible = false;
};

LaunchChoice showLauncher(const std::filesystem::path& mod,const std::filesystem::path& defaults,
                          const std::string& error={});
enum class PauseChoice { resume, title, quit };
PauseChoice showPause(const std::filesystem::path& mod,const std::filesystem::path& defaults);
