#pragma once
#include "travel.hpp"
#include <optional>

enum class CampaignDifficulty { easy=1, normal, hard, nightmare };
CampaignDifficulty currentCampaignDifficulty();
void setCampaignDifficulty(CampaignDifficulty difficulty);

struct AsgorePhaseTwoProgress {
    // Phase two saves from the SOUL midpoint (6th strike) up to the last strike before the finale (18th of 19).
    static constexpr int firstSavedHit=6, lastSavedHit=22;
    int hits=0, round=1, mendCooldown=0, pendingBurn=0, burnTicks=0;
    double nextBurnTickIn=0;
};

struct AsgoreCheckpoint {
    Traveler player;
    int attack=0, attempt=0, burning=0, charge=0;
    bool hate=false, opening=false, counterTurn=false, phaseTwo=false;
    int armorPhases=0, healCooldown=0;
    bool counter=false, endure=false, tauntPending=false;
    double speed=120, burnElapsed=0;
    std::optional<AsgorePhaseTwoProgress> progress;
    CampaignDifficulty difficulty=CampaignDifficulty::hard;
};
std::optional<AsgoreCheckpoint> readAsgoreCheckpoint();
enum class AsgoreContinuation { none, battle, epilogue };
AsgoreContinuation asgoreContinuation(const std::optional<AsgoreCheckpoint>& checkpoint=readAsgoreCheckpoint());
void writeAsgoreCheckpoint(const AsgoreCheckpoint&);
