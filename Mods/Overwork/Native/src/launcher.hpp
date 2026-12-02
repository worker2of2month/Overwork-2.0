#pragma once
#include <filesystem>
#include <string>

enum class LaunchAction { battle, world, resume, title, quit };
struct LaunchChoice {
    LaunchAction action=LaunchAction::quit;
    std::filesystem::path encounter;
    std::string wave;
    std::string playerName;
};

LaunchChoice showLauncher(const std::filesystem::path& mod,const std::filesystem::path& defaults,
                          const std::string& error={});
enum class PauseChoice { resume, title, quit };
PauseChoice showPause(const std::filesystem::path& mod,const std::filesystem::path& defaults);
