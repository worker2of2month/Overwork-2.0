#pragma once
#include "asgore_checkpoint.hpp"
#include <filesystem>
#include <string>

inline constexpr int maxAudiencePreviewDeaths=999;
inline constexpr int directBattleAfterDeaths=5;
enum class LaunchAction { castle, battle, continueAsgore, debugAudience, debugBattle, debugEpilogue, resumeDebugEpilogue, world, resume, title, quit };
struct LaunchChoice {
    LaunchAction action=LaunchAction::quit;
    std::filesystem::path encounter;
    std::string wave;
    std::string playerName;
    int practiceTier = 5;
    std::string phase;
    bool invincible = false;
    int deaths = 0;
    CampaignDifficulty difficulty = CampaignDifficulty::hard;
};

LaunchChoice showLauncher(const std::filesystem::path& mod,const std::filesystem::path& defaults,
                          const std::string& error={},bool openDebug=false);
enum class PauseChoice { resume, title, quit };
PauseChoice showPause(const std::filesystem::path& mod,const std::filesystem::path& defaults);
